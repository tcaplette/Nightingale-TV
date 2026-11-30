#!/usr/bin/env bash
# Account's "What never syncs" check (2026-11-29-household-sync tasks 3.3):
#   tool/sync_backend_tests/grep_secrets.sh <account email> <data folder> [--device <name>]
# Pulls every row and stored file of the account's household with the peer
# (tool/share_peer account-dump), takes every secret from the app's data folder
# (each access and refresh token, password, client secret, installId, and the
# share and Account sign-ins' tokens), and searches the household for
# each. Prints counts only, never a value. Exit 1 when any secret is found.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
[ $# -ge 2 ] || { echo "usage: $0 <account email> <data folder> [--device <name>]" >&2; exit 2; }
email="$1"; data="$2"; shift 2
[ -d "$data" ] || { echo "no data folder at $data" >&2; exit 2; }
dump="$(mktemp -d)"
trap 'rm -rf "$dump"' EXIT
(cd "$here/../share_peer" && dart run bin/share_peer.dart account-dump "$email" "$dump" "$@") >/dev/null
python3 -I "$here/grep_secrets.py" "$data" "$dump"
