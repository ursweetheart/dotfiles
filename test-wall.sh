#!/usr/bin/env bash
# Runs `wall` with a fake waypaper, so the real wallpaper is left alone.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "%s/called"\n' "$t" > "$t/bin/waypaper"
chmod +x "$t/bin/waypaper"
touch "$t/my picture.jpg"

wall() { PATH="$t/bin:$PATH" "$here/home/.local/bin/wall" "$@" >/dev/null; }
fail() { echo "FAIL: $1"; exit 1; }

(cd "$t" && wall "my picture.jpg") || fail "a real picture was refused"
[ "$(cat "$t/called")" = "$(printf -- '--wallpaper\n%s' "$(realpath "$t/my picture.jpg")")" ] ||
    fail "waypaper didn't get the full path"
rm "$t/called"
! wall || fail "no argument accepted"
! wall "$t/missing.jpg" || fail "missing file accepted"
[ ! -e "$t/called" ] || fail "waypaper ran on bad input"
echo "wall: all checks passed"
