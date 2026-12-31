#!/bin/bash
# Unit tests of the test apps. They show no window, take no focus and send no input, so they are safe on a desktop.
# Usage: test.sh [PICTURES_DIR]   With a folder, the tests also save a picture of each page there.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d /tmp/blood-drive-unit.XXXXXX)"
# The log server has this folder in its command line. It must not outlive a test that crashed.
trap 'pkill -f "$work/web.log" || true; /bin/rm -rf "$work"' EXIT
pictures="${1:-}"; if [ -n "$pictures" ]; then mkdir -p "$pictures"; fi
donor=(); for f in "$here"/donor/*.swift; do [ "$(basename "$f")" = main.swift ] || donor+=("$f"); done
xcrun swiftc -swift-version 5 -target arm64-apple-macosx15.0 -module-name unit -o "$work/unit" \
  "$here"/shared/*.swift "${donor[@]}" "$here/cover/Cover.swift" "$here/webkit/WebHost.swift" "$here"/unit/*.swift
"$work/unit" "$here" "$work" ${pictures:+"$pictures"}
if command -v node > /dev/null; then node --test "$here/electron/shell.test.js" | tail -8
else echo "skipped the tests of the Electron shell: node is not here"; fi
