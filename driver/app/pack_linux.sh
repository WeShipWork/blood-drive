#!/bin/sh
# pack_linux.sh ARM64 X86_64 FOLDER: puts the two programs for Linux and their installer into FOLDER. It publishes nothing.
# ./drive linux build makes the programs. pack.sh comes after this, because its install.sh holds the hash of the installer for Linux.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$here/../base/rpc.blood")
place="https://github.com/WeShipWork/blood-drive/releases/download/v$version"
out=$3
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sum() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -c 1-64; }

pack() {
  # Bytes 18 and 19 of the head name the processor: 183 is arm64, and 62 is x86_64.
  [ "$(od -An -tu1 -j18 -N1 "$2" | tr -d ' ')" = "$3" ] || { echo "pack_linux.sh: $2 is no program for $1" >&2; exit 1; }
  cp "$2" "$work/blood-drive"
  chmod 755 "$work/blood-drive"
  sh "$here/licenses.sh" >"$work/LICENSES.txt"
  # The tar of macOS would add files with its own marks.
  COPYFILE_DISABLE=1 tar -czf "$out/Blood-Drive-$version-linux-$1.tar.gz" -C "$work" blood-drive LICENSES.txt
}
pack arm64 "$1" 183
pack x86_64 "$2" 62
sed -e "s|@VERSION@|$version|g" -e "s|@PLACE@|$place|g" \
  -e "s|@SHA256_ARM64@|$(sum <"$out/Blood-Drive-$version-linux-arm64.tar.gz")|g" \
  -e "s|@SHA256_X86_64@|$(sum <"$out/Blood-Drive-$version-linux-x86_64.tar.gz")|g" "$here/install-linux.sh" >"$out/install-linux.sh"
if grep -n '@[A-Z0-9_]*@' "$out/install-linux.sh"; then echo "pack_linux.sh: install-linux.sh has an empty place" >&2; exit 1; fi
sh -n "$out/install-linux.sh"
echo "Blood Drive $version for Linux, arm64 and x86_64."
