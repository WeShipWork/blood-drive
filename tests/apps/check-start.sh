#!/bin/bash
# Checks that the start commands in README.md name programs that the build made. It starts nothing.
# Usage: check-start.sh OUT NAME...   Each NAME is an app, a program or a folder in OUT.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; out="$1"; shift
paths="$(grep -oE '"[$]apps/[^"]+"' "$here/README.md" | sed -e 's|^"[$]apps/||' -e 's|"$||' | sort -u)"
for name in "$@"; do
  seen=0
  while IFS= read -r path; do
    [ "${path%%/*}" = "$name" ] || continue
    seen=1
    if [ "${path##*.}" = py ]; then [ -f "$out/$path" ]; else [ -f "$out/$path" ] && [ -x "$out/$path" ]; fi ||
      { echo "README.md starts $path, but the build has no such program" >&2; exit 1; }
    if [ "${name##*.}" = app ]; then
      program="$(plutil -extract CFBundleExecutable raw "$out/$name/Contents/Info.plist")"
      [ "$path" = "$name/Contents/MacOS/$program" ] || { echo "$name starts $program, but README.md says $path" >&2; exit 1; }
    fi
  done <<< "$paths"
  [ "$seen" = 1 ] || { echo "README.md has no start command for $name" >&2; exit 1; }
done
