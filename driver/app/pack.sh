#!/bin/sh
# pack.sh APP FOLDER: signs the app and puts the files of a release into FOLDER. It publishes nothing.
#
# DRIVE_SIGN names the identity in the keychain. Without it, the signature is ad hoc and changes with each build.
# DRIVE_NOTARY names the keychain profile of `xcrun notarytool store-credentials`. An identity of the kind
# "Developer ID Application" needs it: Apple then checks the app, and its ticket goes into the app.
# docs/releasing.md has all steps in order.
set -eu
app=$1
out=$2
here=$(cd "$(dirname "$0")" && pwd)
stop() { echo "pack.sh: $*" >&2; exit 1; }

version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
said=$("$app/Contents/MacOS/blood-drive" version)
[ "$said" = "blood-drive $version" ] || stop "Info.plist says $version, and the program says: $said"
place="https://github.com/WeShipWork/blood-drive/releases/download/v$version"
archive="$out/Blood-Drive-$version.zip"
mkdir -p "$out"
zipped() { ditto -c -k --keepParent --norsrc --noextattr --noqtn --noacl "$app" "$1"; }

# DRIVE_SIGN can be the name of the identity or its SHA-1. The name says who made it.
sign=${DRIVE_SIGN:--}
name=$(security find-identity -p codesigning | sed -n "s/^ *[0-9]*) $sign \"\(.*\)\".*/\1/p" | head -1)
case "${name:-$sign}" in
  "Developer ID Application:"*)
    kind=public
    [ -n "${DRIVE_NOTARY:-}" ] || stop "a Developer ID needs DRIVE_NOTARY too, the profile of notarytool. Read docs/releasing.md."
    codesign --force --options runtime --timestamp --sign "$sign" "$app" ;;
  -) kind=adhoc; codesign --force --options runtime --sign - "$app" ;;
  *) kind=private; codesign --force --options runtime --timestamp=none --sign "$sign" "$app" ;;
esac

codesign --verify --strict "$app"
# The requirement in the signature. macOS keeps the permissions of a person only for an app that meets it.
signer=$(codesign -d -r- "$app" 2>/dev/null | sed -n 's/^#* *designated => //p')
case "$signer" in '' | *[\'\|\&\\]*) stop "install.sh cannot hold this requirement: $signer" ;; esac
# signer.txt holds the one of the first public release.
if [ $kind = public ] && [ -e "$here/signer.txt" ] && [ "$signer" != "$(cat "$here/signer.txt")" ]; then
  stop "the signer is not the one of the last release, in $here/signer.txt. Each person who updates would lose the permissions. No package was made. The signer is now: $signer"
fi

if [ $kind = public ]; then
  # Apple gets the zip, and the ticket goes into the app, because a zip cannot hold one. notarytool ends with 0 for a refused app too.
  zipped "$out/for-apple.zip"
  xcrun notarytool submit "$out/for-apple.zip" --keychain-profile "$DRIVE_NOTARY" --wait --output-format plist > "$out/for-apple.plist" ||
    { cat "$out/for-apple.plist"; stop "Apple did not take the app."; }
  if [ "$(plutil -extract status raw "$out/for-apple.plist")" != Accepted ]; then
    xcrun notarytool log "$(plutil -extract id raw "$out/for-apple.plist")" --keychain-profile "$DRIVE_NOTARY"
    stop "Apple refused the app. The list above says why."
  fi
  rm "$out/for-apple.zip" "$out/for-apple.plist"
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  spctl --assess --type execute --verbose "$app"
fi

build=$(codesign -d -vvv "$app" 2>&1 | sed -n 's/^CDHash=//p')
[ -n "$build" ] || stop "codesign names no CDHash"

zipped "$archive"
sha=$(shasum -a 256 "$archive" | cut -c 1-64)
echo "$sha  Blood-Drive-$version.zip" > "$archive.sha256"
# pack_linux.sh ran before this when the release has programs for Linux.
linux=
if [ -e "$out/install-linux.sh" ]; then linux=$(shasum -a 256 "$out/install-linux.sh" | cut -c 1-64); fi
sed -e "s|@LINUX@|$linux|g" -e "s|@VERSION@|$version|g" -e "s|@SHA256@|$sha|g" -e "s|@CDHASH@|$build|g" -e "s|@REQUIREMENT@|$signer|g" -e "s|@PLACE@|$place|g" "$here/install.sh" > "$out/install.sh"
if grep -n '@[A-Z0-9]*@' "$out/install.sh"; then stop "install.sh has an empty place"; fi
sh -n "$out/install.sh"

echo "Blood Drive $version, signed with: $signer"
case $kind in
  public) echo "This is a PUBLIC package: signed by ${name:-$sign}, and checked by Apple." ;;
  private) echo "This is a PRIVATE package: signed by ${name:-$sign}, which Apple does not know. An update keeps the permissions. Do not publish it." ;;
  adhoc) echo "This is a TEST package: nobody signed it. Each update loses the permissions. Do not publish it. To sign it, set DRIVE_SIGN." ;;
esac
