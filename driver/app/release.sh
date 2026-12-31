#!/bin/sh
# ./drive release [MODEL]: makes the files of a release in dist/release, from committed files only. It publishes nothing.
# MODEL is the folder of the icon model for the vision add-on, as in ./drive vision.
set -eu
cd "$(dirname "$0")/../.."
if [ -n "$(git status --porcelain)" ]; then
  git status --short
  echo "A release comes from committed files only. Commit the files above or take them away, then run ./drive release again." >&2
  exit 1
fi
if [ -z "${DRIVE_WINDOWS_HOST:-}" ]; then
  echo "DRIVE_WINDOWS_HOST is empty: name the Linux computer that holds the Windows machine, because the vision add-on for Windows is made and tried there." >&2
  exit 1
fi
# The files come into dist/release as the last step, so what lies there is always a whole package.
rm -rf dist/release dist/release-app dist/vision
trap 'rm -rf dist/release-app' EXIT
./drive build
sh driver/app/bundle.sh dist/release-app
# The programs for Linux come from the Linux test machine, because Blood cannot link them on a Mac.
./drive linux build blood-drive
sh driver/app/pack_linux.sh dist/linux/blood-drive-aarch64 dist/linux/blood-drive-x86_64 dist/release-app/files
# The program for Windows comes from a container beside the Windows test machine, which DRIVE_WINDOWS_HOST names.
./drive windows build
sh driver/app/pack_windows.sh dist/windows/blood-drive.exe dist/release-app/files
sh driver/app/pack.sh "dist/release-app/Blood Drive.app" dist/release-app/files
# `blood-drive vision install` finds the add-on in the release of its own version. The app loads it, so Gatekeeper does not look at it.
./drive vision "$@"
./drive linux vision "$@"
./drive windows vision "$@"
for system in macos-arm64 linux-arm64 linux-x86_64 windows-x86_64; do
  cp dist/vision/*-$system.zip dist/vision/*-$system.json dist/release-app/files/
done
mv dist/release-app/files dist/release

kept=driver/app/signer.txt
now=$(sed -n "s/^  signer='\(.*\)'$/\1/p" dist/release/install.sh)
case "$now" in *"anchor apple generic"*)
  if [ ! -e $kept ]; then
    echo "$now" > dist/signer.txt
    echo "This is the first public package. Keep its signer, so that ./drive release refuses each other one: cp dist/signer.txt $kept"
  fi ;;
esac
echo "From commit $(git rev-parse --short HEAD), in dist/release:"
ls -l dist/release
