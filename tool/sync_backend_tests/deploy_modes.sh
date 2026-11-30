#!/usr/bin/env bash
# supabase/deploy.sh's two modes (account task 3.8, design D14), with no request sent anywhere:
# a copy of supabase/ in a temp folder, a made-up credentials file, and a stand-in curl that
# records what each step would send to the Management API.
#   - Account only (no auth-config.json): `auth` sends the base settings plus
#     mailer_autoconfirm true and password_min_length 8, and says so; `secrets` needs only
#     ACCT_CRON_SECRET.
#   - With auth-config.json (Sharing): `auth` sends the SMTP settings without autoconfirm,
#     and `secrets` refuses a .env without PREVIEW_SALT and INVITE_ORIGIN.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$t/supabase/functions" "$t/bin"
cp "$root/supabase/deploy.sh" "$root/supabase/auth-config.base.json" "$t/supabase/"
cat > "$t/creds.txt" <<'EOF'
SUPABASE_PROJECT_REF=abcdefghijklmnopqrst
SUPABASE_ACCESS_TOKEN=sbp_test
SUPABASE_DB_PASSWORD=pw
SUPABASE_DB_HOST=db.example.invalid
EOF
# curl: keeps every --data @file body it would send, answers 200.
cat > "$t/bin/curl" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do case "\$a" in @*) cp "\${a#@}" "$t/sent-\$(date +%s%N).json" ;; esac; done
echo 200
EOF
# psql: accepts everything (the Vault secrets).
printf '#!/usr/bin/env bash\ncat >/dev/null\n' > "$t/bin/psql"
chmod +x "$t/bin/curl" "$t/bin/psql"
run() { PATH="$t/bin:$PATH" PSQL="$t/bin/psql" bash "$t/supabase/deploy.sh" --creds "$t/creds.txt" "$@"; }
last() { ls -t "$t"/sent-*.json | head -1; }

# ---- Account only ----
echo 'ACCT_CRON_SECRET=0123456789abcdef0123456789abcdef' > "$t/supabase/functions/.env"
out=$(run auth)
echo "$out" | grep -q "auth: Account only (no SMTP): email confirmation off" || fail "auth didn't say Account only: $out"
python3 - "$(last)" <<'PY' || fail "Account-only auth settings"
import json, sys
s = json.load(open(sys.argv[1]))
assert s.get("mailer_autoconfirm") is True, s.get("mailer_autoconfirm")
assert s.get("password_min_length") == 8, s.get("password_min_length")
assert not any(k.startswith("smtp_") and k != "smtp_max_frequency" for k in s), "SMTP settings sent"
PY
echo "ok: Account only: auth turns confirming emails off and sets a minimum password length of 8"
out=$(run secrets) || fail "secrets refused a .env with only ACCT_CRON_SECRET"
echo "$out" | grep -q "secrets: set" || fail "secrets: $out"
echo "ok: Account only: secrets needs only ACCT_CRON_SECRET"

# ---- With Sharing (auth-config.json) ----
cat > "$t/supabase/auth-config.json" <<'EOF'
{"site_url": "https://example.org", "smtp_host": "smtp.example.org", "smtp_port": "465", "smtp_user": "u",
 "smtp_pass": "p", "smtp_admin_email": "noreply@example.org", "smtp_sender_name": "Test"}
EOF
out=$(run auth)
echo "$out" | grep -q "auth: email settings set" || fail "auth with auth-config.json: $out"
python3 - "$(last)" <<'PY' || fail "Sharing auth settings"
import json, sys
s = json.load(open(sys.argv[1]))
assert "mailer_autoconfirm" not in s, "autoconfirm with SMTP"
assert s["smtp_host"] == "smtp.example.org"
PY
echo "ok: with auth-config.json: the SMTP settings, and confirming emails stay on"
if run secrets >/dev/null 2>&1; then fail "secrets accepted a .env without Sharing's secrets"; fi
echo "ok: with auth-config.json: secrets needs PREVIEW_SALT and INVITE_ORIGIN too"
echo "all deploy mode checks passed"
