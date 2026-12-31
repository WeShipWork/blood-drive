#!/bin/sh
# Puts the app that this checkout built into /Applications of a test machine.
set -eu
case "$(/usr/sbin/sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
# A test that changed the machine leaves its way back here, for the case that somebody killed it.
[ ! -e undo.sh ] || sh undo.sh
to="/Applications/Blood Drive.app"
mark=$(cat app/Contents/MacOS/blood-drive app/Contents/Info.plist | shasum | cut -c1-40)
[ "$(cat installed 2>/dev/null)" != "$mark" ] || exit 0
pkill -x blood-drive || true
rm -f installed
rsync -a --delete app/ "$to/"
# macOS ties a permission to the signature. An ad-hoc signature changes with each build, and the permission would be
# lost. This requirement names only the id. It suits a test machine alone: any program could claim the same id.
# A release has the hardened runtime, so each test runs with it too.
codesign --force --options runtime --sign - --identifier work.weship.blood-drive -r='designated => identifier "work.weship.blood-drive"' "$to" 2>/dev/null
echo "$mark" > installed
