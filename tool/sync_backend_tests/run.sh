#!/usr/bin/env bash
# Account backend checks (account task 3.5; 2026-11-29-household-sync task 2.6),
# each phase in its own throwaway supabase/postgres container, always removed
# afterwards. Nothing here touches a real project.
#   1. An empty database: supabase/deploy.sh --db-url … migrations applies
#      every migration (…09 to …16), a second run skips them all, and only
#      acct_* objects are left; then checks.sql: RLS isolation, refused writes,
#      newest-wins, the clamp, every limit, purge and reset, and the cascades,
#      under the acct_* names.
#   2. A database with a household under the names before the rename (…09 to …15
#      and rename_seed.sql): …16 keeps every household, device, record,
#      deletion marker, head and file; the rollback brings the hs_* names back
#      with every row; and deploy.sh renames it again.
#   (services_stub.sql first, each time: the Storage and Realtime parts a real
#   project has.)
# Needs Docker (through `sg docker` when this shell doesn't have the group).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
IMAGE="${SUPABASE_POSTGRES_IMAGE:-supabase/postgres:17.11.0.019}"
pw="throwaway-$RANDOM$RANDOM"
containers=()

docker_() {
  if docker info >/dev/null 2>&1; then docker "$@"; else sg docker -c "$(printf '%q ' docker "$@")"; fi
}
wrap="$(mktemp -d)"
cleanup() {
  for c in "${containers[@]+"${containers[@]}"}"; do docker_ rm -f -v "$c" >/dev/null 2>&1 || true; done
  rm -rf "$wrap"
}
trap cleanup EXIT

# psql from the same image, on the host network, as a command deploy.sh runs.
cat > "$wrap/psql" <<EOF
#!/usr/bin/env bash
if docker info >/dev/null 2>&1; then exec docker run --rm -i --network host $IMAGE psql "\$@"
else exec sg docker -c "\$(printf '%q ' docker run --rm -i --network host $IMAGE psql "\$@")"; fi
EOF
chmod +x "$wrap/psql"
export PSQL="$wrap/psql"
psql_() { "$wrap/psql" "$@"; }

# A new database with the service stand-ins; sets $admin and $url.
start_db() {
  local name="ntv-sync-sqltest-$$-$1" port=$((55000 + RANDOM % 5000))
  containers+=("$name")
  echo "starting $IMAGE as $name"
  docker_ run -d --name "$name" -e POSTGRES_PASSWORD="$pw" -p "127.0.0.1:$port:5432" "$IMAGE" >/dev/null
  for i in $(seq 1 60); do
    docker_ exec "$name" pg_isready -U postgres -h 127.0.0.1 >/dev/null 2>&1 && break
    [ "$i" = 60 ] && { echo "the database did not start" >&2; exit 1; }
    sleep 1
  done
  # The image restarts once after its init scripts; wait for that too.
  sleep 3
  until docker_ exec "$name" pg_isready -U postgres -h 127.0.0.1 >/dev/null 2>&1; do sleep 1; done
  admin="postgresql://supabase_admin:$pw@127.0.0.1:$port/postgres"
  url="postgresql://postgres:$pw@127.0.0.1:$port/postgres"
  echo "storage and realtime stand-ins"
  psql_ "$admin" -qX -v ON_ERROR_STOP=1 < "$here/services_stub.sql" >/dev/null 2>&1
}

# Anything still under the names before the rename.
left_over() {
  psql_ "$url" -qXtA -c "select coalesce(string_agg(n, ', '), '') from (
      select relname n from pg_class where relname ~ '^hs_'
      union all select proname from pg_proc where proname ~ '^hs_'
      union all select polname from pg_policy where polname ~ '^hs_'
      union all select conname from pg_constraint where conname ~ '^hs_'
      union all select jobname from cron.job where jobname ~ '^hs-') t"
}

# ---- 1. An empty database --------------------------------------------------------
start_db empty
echo "deploy.sh migrations (first run)"
first=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations)
echo "$first"
echo "$first" | grep -q "household_tables: applying" || { echo "FAIL: household migrations not applied" >&2; exit 1; }
echo "$first" | grep -q "account_rename: applying" || { echo "FAIL: the rename was not applied" >&2; exit 1; }
echo "deploy.sh migrations (second run)"
second=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations)
if echo "$second" | grep -v "already applied" | grep -q .; then
  echo "$second"; echo "FAIL: the second run applied something" >&2; exit 1
fi
echo "ok: a second run skips every migration ($(echo "$second" | wc -l) already applied)"
left=$(left_over)
[ -z "$left" ] || { echo "FAIL: names from before the rename left after …16: $left" >&2; exit 1; }
echo "ok: an empty database ends with only acct_* objects"
[ "$(psql_ "$url" -qXtA -c 'select acct_schema_version()')" = 2 ] || { echo "FAIL: acct_schema_version is not 2" >&2; exit 1; }
echo "ok: acct_schema_version() answers 2"

echo "checks"
psql_ "$url" -qX -v ON_ERROR_STOP=1 < "$here/checks.sql" 2>&1 | grep -E '^(ok:|ERROR|FAIL|CONTEXT|psql:)'

# ---- 2. A household under the names before the rename, renamed and rolled back ----
start_db renamed
psql_ "$url" -qX -c "create schema if not exists supabase_migrations;
  create table if not exists supabase_migrations.schema_migrations (version text primary key, statements text[], name text)" >/dev/null
for f in "$root"/supabase/migrations/*.sql; do
  b=$(basename "$f" .sql); v=${b%%_*}
  [[ "$v" < 20261201000016 ]] || continue
  { echo "begin;"; cat "$f"; echo "insert into supabase_migrations.schema_migrations (version, name) values ('$v', '${b#*_}');"; echo "commit;"; } |
    psql_ "$url" -qX -v ON_ERROR_STOP=1 >/dev/null || { echo "FAIL: $b didn't apply" >&2; exit 1; }
done
psql_ "$url" -qX -v ON_ERROR_STOP=1 < "$here/rename_seed.sql" >/dev/null
counts() {
  psql_ "$url" -qXtA -c "select (select count(*) from public.${1}households) || '/' || (select count(*) from public.${1}devices)
    || '/' || (select count(*) from public.${1}records) || '/' || (select count(*) from public.${1}records where data is null)
    || '/' || (select count(*) from public.${1}heads) || '/' || (select count(*) from public.${1}files)"
}
before=$(counts hs_)
echo "a household under the hs_* names: $before (households/devices/records/markers/heads/files)"
renamed=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations 2>&1) ||
  { echo "$renamed"; echo "FAIL: the rename failed" >&2; exit 1; }
echo "$renamed" | grep -q "account_rename: applying" || { echo "$renamed"; echo "FAIL: the rename wasn't applied" >&2; exit 1; }
after=$(counts acct_)
[ "$before" = "$after" ] || { echo "FAIL: rows before $before, after the rename $after" >&2; exit 1; }
left=$(left_over)
[ -z "$left" ] || { echo "FAIL: names from before the rename left after it: $left" >&2; exit 1; }
echo "ok: the rename keeps every household, device, record, deletion marker, head and file ($after)"
psql_ "$url" -qX -v ON_ERROR_STOP=1 < "$root/supabase/rollback/20261201000016_account_rename_down.sql" >/dev/null
back=$(counts hs_)
[ "$before" = "$back" ] || { echo "FAIL: rows before $before, after the rollback $back" >&2; exit 1; }
[ "$(psql_ "$url" -qXtA -c 'select hs_schema_version()')" = 1 ] || { echo "FAIL: the rollback's hs_schema_version" >&2; exit 1; }
echo "ok: the rollback brings back the hs_* names with every row ($back)"
again=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations 2>&1) || { echo "$again"; exit 1; }
echo "$again" | grep -q "account_rename: applying" ||
  { echo "$again"; echo "FAIL: the rename didn't apply again after the rollback" >&2; exit 1; }
[ "$(counts acct_)" = "$before" ] || { echo "FAIL: rows after renaming again" >&2; exit 1; }
echo "ok: after the rollback, deploy.sh renames again with every row"
echo "deploy.sh's two modes (Account only, and with Sharing)"
bash "$here/deploy_modes.sh"
echo "all checks passed"
