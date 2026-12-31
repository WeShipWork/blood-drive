#!/bin/sh
# pack_windows.sh PROGRAM FOLDER: puts the program for Windows and its installer into FOLDER. It publishes nothing.
# ./drive windows build makes the program. There is only one for x64: MinGW-w64 in tests/windows/image gives the linker the libraries of
# Windows for x64 alone. Windows 11 on arm64 runs it too.
#
# DRIVE_SIGN_WINDOWS names a program that signs the file it gets, at that place. Without it, nobody signs the program.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$here/../base/rpc.blood")
place="https://github.com/WeShipWork/blood-drive/releases/download/v$version"
out=$2
archive="$out/Blood-Drive-$version-windows-x64.zip"
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
stop() { echo "pack_windows.sh: $*" >&2; exit 1; }
sum() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -c 1-64; }
# The numbers of COUNT bytes from the byte AT.
bytes() { od -An -tu1 -j"$1" -N"$2" "$work/blood-drive.exe" | tr -d ' '; }

cp "$1" "$work/blood-drive.exe"
# A program of Windows begins with "MZ", and its bytes 60 and 61 say where the next head begins: "PE", two zeros and the processor.
# 100 and 134 are x64.
[ "$(bytes 0 2)" = 7790 ] && [ "$(bytes $(($(bytes 60 1) + 256 * $(bytes 61 1))) 6)" = 806900100134 ] || stop "$1 is no program of Windows for x64"
[ -z "${DRIVE_SIGN_WINDOWS:-}" ] || "$DRIVE_SIGN_WINDOWS" "$work/blood-drive.exe"
sh "$here/licenses.sh" >"$work/LICENSES.txt"
rm -f "$archive"
if [ -x "$here/../../dist/drive-tools" ]; then
  (cd "$work" && "$here/../../dist/drive-tools" zip-pack archive.zip blood-drive.exe LICENSES.txt)
else
  (cd "$work" && zip -q archive.zip blood-drive.exe LICENSES.txt)
fi
mv "$work/archive.zip" "$archive"
sed -e "s|@VERSION@|$version|g" -e "s|@PLACE@|$place|g" -e "s|@SHA256_X64@|$(sum <"$archive")|g" "$here/install.ps1" >"$out/install.ps1"
if grep -n '@[A-Z0-9_]*@' "$out/install.ps1"; then stop "install.ps1 has an empty place"; fi
# Windows PowerShell reads a script from the network letter by letter in an old alphabet.
if LC_ALL=C grep -n '[^ -~]' "$out/install.ps1"; then stop "install.ps1 has a letter that is not in ASCII"; fi
echo "Blood Drive $version for Windows, x64, $(if [ -n "${DRIVE_SIGN_WINDOWS:-}" ]; then echo "signed with $DRIVE_SIGN_WINDOWS"; else echo "signed by nobody"; fi)."
