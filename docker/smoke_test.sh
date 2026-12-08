#!/usr/bin/env bash
# The release workflow's native smoke test (docker-arm64 D5): starts the
# image with an empty /config and checks that it becomes healthy, serves the
# web admin on 8484, runs an app for this machine's architecture, and stops
# with exit code 0 within 10 s of `docker stop`. Prints the container's log
# when a check fails.
#
#   docker/smoke_test.sh <image>[@digest] <x86_64|aarch64> [host port]
set -euo pipefail

IMAGE="${1:?usage: smoke_test.sh <image> <x86_64|aarch64> [port]}"
WANT_ARCH="${2:?usage: smoke_test.sh <image> <x86_64|aarch64> [port]}"
PORT="${3:-8484}"
NAME="ntv-smoke-$$"
VOLUME="ntv-smoke-config-$$"

fail() {
  echo "FAIL $*" >&2
  echo "--- container log ---" >&2
  docker logs "$NAME" >&2 2>&1 || true
  exit 1
}
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  docker volume rm "$VOLUME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

ARCH="$(docker run --rm --entrypoint uname "$IMAGE" -m)"
[[ "$ARCH" == "$WANT_ARCH" ]] || { echo "FAIL the image runs on $ARCH, not $WANT_ARCH" >&2; exit 1; }
echo "ok   architecture: $ARCH"

docker volume create "$VOLUME" >/dev/null
docker run -d --name "$NAME" -p "127.0.0.1:$PORT:8484" -v "$VOLUME:/config" "$IMAGE" >/dev/null

STATUS=""
for _ in $(seq 1 90); do
  STATUS="$(docker inspect -f '{{.State.Health.Status}}' "$NAME" 2>/dev/null || echo gone)"
  [[ "$STATUS" == healthy ]] && break
  [[ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" == true ]] || fail "the container stopped"
  sleep 2
done
[[ "$STATUS" == healthy ]] || fail "not healthy within 180 s (status: $STATUS)"
echo "ok   healthy"

curl -fsS -o /dev/null "http://127.0.0.1:$PORT/" || fail "the web admin didn't answer 200 on $PORT"
echo "ok   web admin answers 200"

START=$(date +%s)
docker stop "$NAME" >/dev/null
TOOK=$(( $(date +%s) - START ))
CODE="$(docker inspect -f '{{.State.ExitCode}}' "$NAME")"
(( TOOK <= 10 )) || fail "docker stop took ${TOOK} s"
[[ "$CODE" == 0 ]] || fail "exit code $CODE after docker stop"
echo "ok   stopped in ${TOOK} s with exit code 0"
