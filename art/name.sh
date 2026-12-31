#!/bin/bash
# name.sh FILE..: copies pictures to dist/assets/ under the names that they get in the bucket (art/README.md). It uploads nothing.
set -euo pipefail
out="$(cd "$(dirname "$0")/.." && pwd)/dist/assets"
mkdir -p "$out"
for file in "$@"; do
  name="$(basename "$file")"
  sum="$(shasum -a 256 "$file" | cut -c1-8)"
  cp "$file" "$out/${name%.*}-$sum.${name##*.}"
  echo "$out/${name%.*}-$sum.${name##*.}"
done
