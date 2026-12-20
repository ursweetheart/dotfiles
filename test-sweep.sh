#!/usr/bin/env bash
# Runs `sweep -y` on a throwaway home folder; sudo and the package tools are fakes.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home"

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$t/bin/$1"; chmod +x "$t/bin/$1"; }
stub sudo 'exit 1'     # every root step fails
stub pacman 'exit 1'   # no orphans
stub pgrep 'exit 1'    # Firefox closed
stub paccache 'echo "==> finished dry run: 1 candidates (disk space saved: 1.00 GiB)"'
stub uv 'if [ "$2" = dir ]; then echo "$HOME/.cache/uv"; else rm -rf "$HOME/.cache/uv"; fi'
stub npm 'if [ "$1" = config ]; then echo "$HOME/.npm"; else exit 1; fi'   # clean fails

put() { mkdir -p "$t/home/$(dirname "$1")"; head -c 8192 /dev/urandom > "$t/home/$1"; }
keep=(docs/thesis.bak-2 .npm/_cacache/x)
junk=(app.conf.bak-20260101-000000 .local/share/Trash/files/.env .local/share/Trash/info/.env.trashinfo
      .cache/{yay,thumbnails,mozilla,pip,go-build,uv}/.hidden)
for f in "${keep[@]}" "${junk[@]}"; do put "$f"; done

out=$(HOME="$t/home" PATH="$t/bin:$PATH" "$here/home/.local/bin/sweep" -y 2>&1)
fail() { printf '%s\nFAIL: %s\n' "$out" "$1"; exit 1; }
cleaned() { awk -v RS= -v title="$1" 'index($0, title) && /cleaned/ {found=1} END {exit !found}' <<<"$out"; }

for f in "${keep[@]}"; do [ -e "$t/home/$f" ] || fail "deleted $f"; done
for f in "${junk[@]}"; do [ ! -e "$t/home/$f" ] || fail "left $f behind"; done
cleaned "uv cache" || fail "uv cache not reported cleaned"
for s in "npm cache" "Old package downloads"; do ! cleaned "$s" || fail "$s failed but says cleaned"; done
echo "sweep: all checks passed"
