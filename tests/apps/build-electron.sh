#!/bin/bash
# Builds "Donor Electron.app" from the official Electron download. It starts nothing.
# Usage: build-electron.sh [OUT]   OUT is dist/test-apps in the repository when you leave it out.
# The download is about 120 MB. It stays in OUT/downloads, and a second run uses it again.
set -euo pipefail
version=45.8.2
sha256=4b70082b29acbb746d1a0d4f20290ca7f988f2c07a29a2082b2b3b88bac79b1e
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../../dist/test-apps}"
mkdir -p "$out/downloads"; out="$(cd "$out" && pwd)"
zip="$out/downloads/electron-v$version-darwin-arm64.zip"

matches() { [ -f "$zip" ] && echo "$sha256  $zip" | shasum -a 256 -c - > /dev/null 2>&1; }
if ! matches; then
  curl --fail --location --silent --show-error --retry 3 -o "$zip.part" \
    "https://github.com/electron/electron/releases/download/v$version/electron-v$version-darwin-arm64.zip"
  mv "$zip.part" "$zip"
  if ! matches; then
    echo "refused: the download does not have the pinned hash $sha256" >&2
    mv "$zip" "$zip.refused"; exit 1
  fi
fi

work="$(mktemp -d "$out/electron-work.XXXXXX")"
trap '/bin/rm -rf "$work"' EXIT
ditto -x -k "$zip" "$work"
app="$work/Donor Electron.app"
mv "$work/Electron.app" "$app"
mkdir "$app/Contents/Resources/app"
cp "$here"/electron/main.js "$here"/electron/flags.js "$here"/electron/log.js "$here"/electron/package.json "$app/Contents/Resources/app/"
/bin/rm -f "$app/Contents/Resources/default_app.asar"
# The program gets the name of the app, so all test apps start with one rule: NAME.app/Contents/MacOS/NAME.
# The helper apps keep the name "Electron Helper": Electron looks for that name first.
mv "$app/Contents/MacOS/Electron" "$app/Contents/MacOS/Donor Electron"
plist="$app/Contents/Info.plist"
plutil -replace CFBundleExecutable -string "Donor Electron" "$plist"
plutil -replace CFBundleIdentifier -string dev.blooddrive.donor-electron "$plist"
plutil -replace CFBundleName -string "Donor Electron" "$plist"
plutil -replace CFBundleDisplayName -string "Donor Electron" "$plist"
# The files changed, so the old signature is wrong. A new ad hoc signature needs no certificate.
codesign --force --deep --sign - "$app" 2> /dev/null
codesign --verify --deep --strict "$app"
/bin/rm -rf "$out/Donor Electron.app"
mv "$app" "$out/Donor Electron.app"
"$here/check-start.sh" "$out" "Donor Electron.app"
echo "built $out/Donor Electron.app"
