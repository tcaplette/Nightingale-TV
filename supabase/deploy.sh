#!/usr/bin/env bash
# Deploys the Nightingale TV backend to any Supabase project (see SELF_HOSTING.md):
#   migrations  the schema and row-level security (like `supabase db push --db-url`)
#   secrets     Edge Function secrets from supabase/functions/.env, and Account's
#               clean-up secrets in Vault
#   auth        Auth settings: auth-config.base.json with the private auth-config.json
#               merged over it (SMTP sender, site_url). Without auth-config.json (no
#               SMTP service): Account only, with confirming emails off and a minimum
#               password length of 8, so Account signs in with an email and password
#               and no email is sent (account D14)
#   functions   every Edge Function, or the ones named (like `supabase functions deploy`);
#               the functions retired by the rename (account D9) are deleted
#   files       moves Account's stored files from the household-files bucket to
#               account-files, then deletes the empty old bucket (account D9);
#               resumable, and nothing to do without the old bucket.
#               `files --reverse` moves them back (after the rollback SQL)
#   all         migrations, secrets, auth, functions, files, in that order (the default)
# These deploy Sharing and Account together (account-backend).
# Every project-specific value comes from the credentials file: supabase-credentials.txt
# at the repository root, or the file named with --creds <file>. Everything a step needs
# is checked before any request is made, so a missing or placeholder value changes nothing.
# --db-url <postgres url> runs `migrations` against that database instead, with no
# credentials file (a throwaway test database: tool/sync_backend_tests).
# PSQL names the psql to run (default: psql), e.g.
#   PSQL="docker run --rm -i --network host -e PGPASSWORD supabase/postgres:17.11.0.019 psql"
# verify_jwt is off everywhere: the user-facing functions check the caller with Auth themselves.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
usage="usage: $0 [--creds <file>] [--db-url <url>] [migrations|secrets|auth|functions [name…]|files [--reverse]|all]"

creds="$here/../supabase-credentials.txt"
db_url=""
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --creds) [ $# -ge 2 ] || { echo "$usage" >&2; exit 2; }; creds="$2"; shift 2 ;;
    --creds=*) creds="${1#--creds=}"; shift ;;
    --db-url) [ $# -ge 2 ] || { echo "$usage" >&2; exit 2; }; db_url="$2"; shift 2 ;;
    --db-url=*) db_url="${1#--db-url=}"; shift ;;
    -h|--help) echo "$usage"; exit 0 ;;
    *) args+=("$1"); shift ;;
  esac
done
set -- "${args[@]+"${args[@]}"}"
what="${1:-all}"; shift || true
case "$what" in
  migrations|secrets|auth|functions|files|all) ;;
  *) echo "$usage" >&2; exit 2 ;;
esac

die() { echo "$*" >&2; exit 1; }

read -ra PSQL_CMD <<< "${PSQL:-psql}"
check_psql() {
  command -v "${PSQL_CMD[0]}" >/dev/null || die "${PSQL_CMD[0]} not found: install the PostgreSQL client (psql), or set PSQL"
}
psql_() { PGPASSWORD="${SUPABASE_DB_PASSWORD:-}" "${PSQL_CMD[@]}" "$@"; }

if [ -n "$db_url" ]; then
  [ "$what" = migrations ] || die "--db-url is for the migrations step only"
fi

# KEY=VALUE lines; # comments and blank lines skipped. Read as data, never sourced.
if [ -z "$db_url" ]; then
[ -f "$creds" ] || die "credentials file not found: $creds (copy supabase-credentials.example.txt)"
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  case "$line" in ''|'#'*) continue ;; esac
  [[ "$line" == *=* ]] || continue
  k="${line%%=*}"; v="${line#*=}"
  k="${k//[[:space:]]/}"
  [[ "$k" =~ ^[A-Z_][A-Z0-9_]*$ ]] || continue
  export "$k=$v"
done < "$creds"
for k in SUPABASE_PROJECT_REF SUPABASE_ACCESS_TOKEN SUPABASE_DB_PASSWORD SUPABASE_DB_HOST; do
  v="${!k:-}"
  [ -n "$v" ] || die "$k is missing"
  [[ "$v" != \<* ]] || die "$k is not filled in"
done
# The ref alone, or any dashboard / project address that contains it.
REF=$(echo "$SUPABASE_PROJECT_REF" | grep -oE '\b[a-z]{20}\b' | head -1 || true)
[ -n "$REF" ] || die "SUPABASE_PROJECT_REF has no 20-letter project ref in it"
API="https://api.supabase.com/v1/projects/$REF"
AUTH=(-H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN")
DB="host=$SUPABASE_DB_HOST port=5432 user=postgres.$REF dbname=postgres sslmode=require"
else
  DB="$db_url"
fi

secrets_json="$here/.secrets.json"
auth_merged="$here/.auth-merged.json"
trap 'rm -f "$secrets_json" "$auth_merged"' EXIT

# ---- Checks (no network) ------------------------------------------------------------

# Sharing (auth-config.json present) needs its own secrets; Account alone
# needs only ACCT_CRON_SECRET.
sharing_mode() { [ -f "$here/auth-config.json" ]; }

check_secrets() {
  local required="ACCT_CRON_SECRET"
  if sharing_mode; then required="PREVIEW_SALT INVITE_ORIGIN ACCT_CRON_SECRET"; fi
  python3 - "$here/functions/.env" "$secrets_json" "$required" <<'PY'
import json, os, sys
src, out_path, required = sys.argv[1], sys.argv[2], sys.argv[3].split()
if not os.path.isfile(src):
    sys.exit(f"{src} not found (copy supabase/functions/.env.example)")
out = []
for line in open(src):
    line = line.strip()
    if line and not line.startswith('#') and '=' in line:
        k, v = line.split('=', 1)
        k, v = k.strip(), v.strip()
        if not v or v.startswith('<'):
            sys.exit(f"{k} is not filled in")
        out.append({"name": k, "value": v})
names = {s["name"] for s in out}
for k in required:
    if k not in names:
        sys.exit(f"{k} is missing")
with open(out_path, "w") as f:
    json.dump(out, f)
PY
}

check_auth() {
  python3 - "$here/auth-config.base.json" "$here/auth-config.json" "$auth_merged" <<'PY'
import json, os, sys
base_path, private_path, out_path = sys.argv[1:4]
PRIVATE = ["site_url", "smtp_host", "smtp_port", "smtp_user", "smtp_pass",
           "smtp_admin_email", "smtp_sender_name"]
base = json.load(open(base_path))
leaked = sorted(k for k in base if k == "site_url" or k.startswith("smtp_") and k != "smtp_max_frequency")
if leaked:
    sys.exit(f"auth-config.base.json must not hold {', '.join(leaked)}: those go in auth-config.json")
if not os.path.isfile(private_path):
    # Account only (account D14): no SMTP service, so no email is ever sent.
    # Account signs in with an email and password, confirmed at once.
    merged = {**base, "mailer_autoconfirm": True, "password_min_length": 8}
    with open(out_path, "w") as f:
        json.dump(merged, f)
    sys.exit(0)
private = json.load(open(private_path))
for k in PRIVATE:
    v = private.get(k)
    if v is None or str(v).strip() == "":
        sys.exit(f"{k} is missing")
    if str(v).strip().startswith("<"):
        sys.exit(f"{k} is not filled in")
merged = {**base, **private}
if not str(merged.get("smtp_pass", "")).strip():
    sys.exit("smtp_pass is missing")
with open(out_path, "w") as f:
    json.dump(merged, f)
PY
}

# ---- Steps --------------------------------------------------------------------------

migrations() {
  psql_ "$DB" -qX -v ON_ERROR_STOP=1 -c \
    "create schema if not exists supabase_migrations;
     create table if not exists supabase_migrations.schema_migrations
       (version text primary key, statements text[], name text);"
  for f in "$here"/migrations/*.sql; do
    b=$(basename "$f" .sql); v=${b%%_*}; n=${b#*_}
    done_=$(psql_ "$DB" -qXtA -c \
      "select 1 from supabase_migrations.schema_migrations where version='$v'")
    if [ -n "$done_" ]; then echo "migration $b: already applied"; continue; fi
    echo "migration $b: applying"
    { echo "begin;"; cat "$f";
      echo "insert into supabase_migrations.schema_migrations (version, name) values ('$v', '$n');";
      echo "commit;"; } | psql_ "$DB" -qX -v ON_ERROR_STOP=1
  done
}

secrets() {
  curl -fsS -X POST "${AUTH[@]}" -H 'Content-Type: application/json' \
    --data @"$secrets_json" "$API/secrets" >/dev/null
  # The cron secret's name before the rename, retired (account D9).
  # (Already gone after the first run: the 404 is expected.)
  curl -s -o /dev/null -X DELETE "${AUTH[@]}" -H 'Content-Type: application/json' \
    --data '["HS_CRON_SECRET"]' "$API/secrets" || true
  # Account's nightly clean-up calls account-gc from the database
  # (20261201000016): the project's address and the shared secret, in Vault.
  local cron_secret
  cron_secret=$(python3 -c 'import json,sys; print(next(s["value"] for s in json.load(open(sys.argv[1])) if s["name"]=="ACCT_CRON_SECRET"))' "$secrets_json")
  rm -f "$secrets_json"
  psql_ "$DB" -qX -v ON_ERROR_STOP=1 -v url="https://$REF.supabase.co" -v secret="$cron_secret" <<'SQL' >/dev/null
select vault.update_secret(id, :'url') from vault.secrets where name = 'acct_project_url';
select vault.create_secret(:'url', 'acct_project_url')
 where not exists (select 1 from vault.secrets where name = 'acct_project_url');
select vault.update_secret(id, :'secret') from vault.secrets where name = 'acct_cron_secret';
select vault.create_secret(:'secret', 'acct_cron_secret')
 where not exists (select 1 from vault.secrets where name = 'acct_cron_secret');
delete from vault.secrets where name in ('hs_project_url', 'hs_cron_secret');
SQL
  echo "secrets: set"
}

auth() {
  curl -fsS -X PATCH "${AUTH[@]}" -H 'Content-Type: application/json' \
    --data @"$auth_merged" "$API/config/auth" >/dev/null
  rm -f "$auth_merged"
  if sharing_mode; then
    echo "auth: email settings set"
  else
    echo "auth: Account only (no SMTP): email confirmation off"
  fi
}

functions() {
  local names=("$@")
  [ ${#names[@]} -gt 0 ] || names=($(cd "$here/functions" && ls -d */ | tr -d /))
  for n in "${names[@]}"; do
    [ -f "$here/functions/$n/index.ts" ] || die "no function named $n"
  done
  for n in "${names[@]}"; do
    curl -fsS -X POST "${AUTH[@]}" "$API/functions/deploy?slug=$n" \
      -F "metadata={\"entrypoint_path\":\"index.ts\",\"name\":\"$n\",\"verify_jwt\":false};type=application/json" \
      -F "file=@$here/functions/$n/index.ts;filename=index.ts" >/dev/null
    echo "function $n: deployed"
  done
  # The functions' names before the rename (account D9), now account-delete-data,
  # account-upload and account-gc: deleted once the new ones are up.
  local old code
  for old in delete-household household-upload household-gc; do
    code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "${AUTH[@]}" "$API/functions/$old")
    case "$code" in
      200|204) echo "function $old: deleted (retired)" ;;
      404) ;;
      *) die "function $old: deleting it answered HTTP $code" ;;
    esac
  done
}

# Account's stored files: household-files → account-files with Storage's move,
# object by object, then the empty old bucket goes (account D9). Storage keeps
# the bytes outside the database, so SQL can't move them. Authenticates with
# the project's service role key, read from the Management API and never shown.
# Resumable: a run after a failure moves what's left.
files() {
  local from=household-files to=account-files
  if [ "${1:-}" = "--reverse" ]; then from=account-files; to=household-files; fi
  # FILES_URL and FILES_SERVICE_KEY: a self-hosted project's address and service role key,
  # in place of the Management API's (`files` only).
  SUPABASE_URL_="${FILES_URL:-https://$REF.supabase.co}" python3 - "$API" "$SUPABASE_ACCESS_TOKEN" "$from" "$to" <<'PY'
import json, os, sys, urllib.error, urllib.request
api, token, src, dst = sys.argv[1:5]
base = os.environ["SUPABASE_URL_"]

def call(url, method="GET", body=None, headers=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json", "User-Agent": "nightingale-deploy", **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            text = r.read().decode()
            return r.status, json.loads(text) if text else None
    except urllib.error.HTTPError as e:
        text = e.read().decode()
        try:
            return e.code, json.loads(text)
        except ValueError:
            return e.code, text

service = os.environ.get("FILES_SERVICE_KEY")
if not service:
    status, keys = call(f"{api}/api-keys?reveal=true", headers={"Authorization": f"Bearer {token}"})
    if status != 200:
        sys.exit(f"files: the Management API didn't give the service key (HTTP {status})")
    service = next((k["api_key"] for k in keys if k.get("name") == "service_role" and k.get("api_key")), None) or \
              next((k["api_key"] for k in keys if k.get("type") == "secret" and k.get("api_key")), None)
if not service:
    sys.exit("files: the project has no service role or secret key")
auth = {"apikey": service, "Authorization": f"Bearer {service}"}

status, _ = call(f"{base}/storage/v1/bucket/{src}", headers=auth)
if status in (400, 404):
    print(f"files: no {src} bucket, nothing to move")
    sys.exit(0)
if status != 200:
    sys.exit(f"files: reading the {src} bucket answered HTTP {status}")
status, _ = call(f"{base}/storage/v1/bucket/{dst}", headers=auth)
if status != 200:
    status, body = call(f"{base}/storage/v1/bucket", "POST",
                        {"id": dst, "name": dst, "public": False, "file_size_limit": 5242880}, auth)
    if status != 200:
        sys.exit(f"files: making the {dst} bucket answered HTTP {status}: {body}")

def listing(prefix):
    out, offset = [], 0
    while True:
        status, page = call(f"{base}/storage/v1/object/list/{src}", "POST",
                            {"prefix": prefix, "limit": 1000, "offset": offset}, auth)
        if status != 200:
            sys.exit(f"files: listing {src}/{prefix} answered HTTP {status}")
        out += page
        if len(page) < 1000:
            return out
        offset += 1000

def objects():
    # <household id>/<sha256>: a folder has no id.
    found = []
    for o in listing(""):
        if o.get("id") is None:
            found += [f"{o['name']}/{x['name']}" for x in listing(o["name"]) if x.get("id") is not None]
        else:
            found.append(o["name"])
    return found

moved = 0
for key in objects():
    status, body = call(f"{base}/storage/v1/object/move", "POST",
                        {"bucketId": src, "sourceKey": key, "destinationBucket": dst, "destinationKey": key}, auth)
    if status != 200:
        status2, _ = call(f"{base}/storage/v1/object/info/{dst}/{key}", headers=auth)
        if status2 != 200:
            sys.exit(f"files: moving {key} answered HTTP {status}: {body}")
        # Already in the new bucket (a run stopped between copy and delete).
        call(f"{base}/storage/v1/object/{src}", "DELETE", {"prefixes": [key]}, auth)
    moved += 1
left = objects()
if left:
    sys.exit(f"files: {len(left)} objects are still in {src}; run it again")
status, body = call(f"{base}/storage/v1/bucket/{src}", "DELETE", None, auth)
if status != 200:
    sys.exit(f"files: deleting the empty {src} bucket answered HTTP {status}: {body}")
print(f"files: moved {moved} objects from {src} to {dst}, and deleted {src}")
PY
}

case "$what" in
  migrations) check_psql; migrations ;;
  secrets) check_psql; check_secrets; secrets ;;
  auth) check_auth; auth ;;
  functions) functions "$@" ;;
  files) files "$@" ;;
  all) check_psql; check_secrets; check_auth; migrations; secrets; auth; functions; files ;;
esac
