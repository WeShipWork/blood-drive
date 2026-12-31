#!/bin/sh
# Makes "Blood Drive.app" in dist/, or in another folder, from the program that `./drive build` left in dist/.
set -eu
cd "$(dirname "$0")/../.."
app="${1:-dist}/Blood Drive.app"
version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' driver/base/rpc.blood)
[ -n "$version" ] || { echo "driver/base/rpc.blood names no VERSION"; exit 1; }
mkdir -p "$app/Contents/MacOS"
sed "s/VERSION/$version/" driver/app/Info.plist > "$app/Contents/Info.plist"
cp dist/blood-drive "$app/Contents/MacOS/blood-drive"
# The licenses of all code in the program ask that their text goes with it.
mkdir -p "$app/Contents/Resources"
sh driver/app/licenses.sh > "$app/Contents/Resources/LICENSES.txt"
codesign --force --sign "${DRIVE_SIGN:--}" "$app" 2>&1 | grep -v "replacing existing signature" || true
codesign --verify --strict "$app"
echo "made $app $version"
