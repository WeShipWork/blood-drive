#!/bin/bash
# build.sh [sheet|all|encode]: builds the scene of the README with Baku.
#   sheet  a contact sheet with the main moments, for review (default)
#   all    every frame, then both pictures of the README in dist/assets/
#   encode only the last step of `all`, from frames that are already there
# It needs ba (Baku), node, cwebp, webpmux and ffmpeg. Work files go to BUILD (default /tmp/blood-drive-art).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="${BUILD:-/tmp/blood-drive-art}"
STILL=184
S="blood-drive-art"
mkdir -p "$BUILD"

# The loop starts on the still picture, with the sign lit, because the first frame is what most people see.
encode() {
  node "$HERE/encode.mjs" "$BUILD/frames" "$STILL" "$BUILD/parts" "$BUILD/hero.webp"
  node "$HERE/loss.mjs" "$BUILD/hero.webp" "$BUILD/frames" "$STILL"
  ffmpeg -hide_banner -loglevel error -y -i "$BUILD/frames/frame_$(printf %04d "$STILL").png" -q:v 2 "$BUILD/hero-still.jpg"
  "$HERE/../name.sh" "$BUILD/hero.webp" "$BUILD/hero-still.jpg"
}
if [ "${1:-sheet}" = encode ]; then encode; exit; fi
trap 'ba --session "$S" session.shutdown >/dev/null 2>&1 || true' EXIT

node "$HERE/screen.mjs" "$BUILD/screen"
for part in set anim; do
  echo "build $part"
  nice -n 15 ba --session "$S" script "$HERE/$part.js" --root "$HERE" --module_paths "$HERE" --max_heap_mb 3000 --params "{\"build\":\"$BUILD\"}" >"$BUILD/$part.json"
done

if [ "${1:-sheet}" = sheet ]; then
  nice -n 15 ba --session "$S" render.contact_sheet --json "{\"path\":\"$BUILD/sheet.png\",\"frames\":[1,27,50,66,76,80,98,112,137,166,184,214],\"tile_width\":960,\"tile_height\":390,\"cols\":2}" >"$BUILD/sheet.json"
  echo "$BUILD/sheet.png"
  exit
fi

nice -n 15 ba --session "$S" render.sequence --out_dir "$BUILD/frames" --frame_start 1 --frame_end 240 >"$BUILD/render.json"
encode
