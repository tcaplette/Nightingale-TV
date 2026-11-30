#!/usr/bin/env bash
# Household sync backend checks (household-sync task 2.6), in a throwaway
# supabase/postgres container that is always removed afterwards:
#   1. supabase/deploy.sh --db-url … migrations applies every migration, and a
#      second run skips them all;
#   (services_stub.sql first: the Storage and Realtime parts a real project has)
#   2. checks.sql: RLS isolation, refused writes, newest-wins, the clamp,
#      every limit, purge and reset, and the cascades.
# Needs Docker (through `sg docker` when this shell doesn't have the group).
# Nothing here touches a real project.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
IMAGE="${SUPABASE_POSTGRES_IMAGE:-supabase/postgres:17.11.0.019}"
name="ntv-sync-sqltest-$$"
port=$((55000 + RANDOM % 5000))
pw="throwaway-$RANDOM$RANDOM"

docker_() {
  if docker info >/dev/null 2>&1; then docker "$@"; else sg docker -c "$(printf '%q ' docker "$@")"; fi
}
cleanup() { docker_ rm -f -v "$name" >/dev/null 2>&1 || true; }
trap cleanup EXIT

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

# psql from the same image, on the host network, as a command deploy.sh runs.
wrap="$(mktemp -d)"
trap 'cleanup; rm -rf "$wrap"' EXIT
cat > "$wrap/psql" <<EOF
#!/usr/bin/env bash
if docker info >/dev/null 2>&1; then exec docker run --rm -i --network host $IMAGE psql "\$@"
else exec sg docker -c "\$(printf '%q ' docker run --rm -i --network host $IMAGE psql "\$@")"; fi
EOF
chmod +x "$wrap/psql"
export PSQL="$wrap/psql"
psql_() { "$wrap/psql" "$@"; }
admin="postgresql://supabase_admin:$pw@127.0.0.1:$port/postgres"
url="postgresql://postgres:$pw@127.0.0.1:$port/postgres"

echo "storage and realtime stand-ins"
psql_ "$admin" -qX -v ON_ERROR_STOP=1 < "$here/services_stub.sql"

echo "deploy.sh migrations (first run)"
first=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations)
echo "$first"
echo "$first" | grep -q "household_tables: applying" || { echo "FAIL: household migrations not applied" >&2; exit 1; }
echo "deploy.sh migrations (second run)"
second=$(bash "$root/supabase/deploy.sh" --db-url "$url" migrations)
if echo "$second" | grep -v "already applied" | grep -q .; then
  echo "$second"; echo "FAIL: the second run applied something" >&2; exit 1
fi
echo "ok: a second run skips every migration ($(echo "$second" | wc -l) already applied)"

echo "checks"
psql_ "$url" -qX -v ON_ERROR_STOP=1 < "$here/checks.sql" 2>&1 | grep -E '^(ok:|ERROR|FAIL|CONTEXT|psql:)' 
echo "all checks passed"
