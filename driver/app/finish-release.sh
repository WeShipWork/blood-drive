#!/bin/sh
# finish-release.sh RUN_ID [VISION_MODEL]: finishes a release locally on macOS using
# Linux + Windows artifacts built by GitHub Actions (when macOS runners queue, or when
# signing with your local Keychain instead of CI secrets). It publishes nothing.
#
# Example:
#   gh workflow run release.yml -f skip_macos=true
#   DRIVE_SIGN="Developer ID Application: NAME (TEAM)" DRIVE_NOTARY=blood-drive \
#     sh driver/app/finish-release.sh <run-id>
set -eu
cd "$(dirname "$0")/../.."

run_id=${1:-}
[ -n "$run_id" ] || { echo "usage: sh driver/app/finish-release.sh <gh-run-id> [vision-model-dir]" >&2; exit 2; }
shift

if [ -n "$(git status --porcelain)" ]; then
  git status --short
  echo "A release comes from committed files only. Commit or stash the files above first." >&2
  exit 1
fi

version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' driver/base/rpc.blood)
[ -n "$version" ] || { echo "finish-release.sh: could not read VERSION from driver/base/rpc.blood" >&2; exit 1; }

rm -rf dist/release dist/release-app
mkdir -p dist/release-app/files
trap 'rm -rf dist/release-app' EXIT

echo "Downloading linux-windows-release from GitHub Actions run $run_id ..."
gh run download "$run_id" -n linux-windows-release -D dist/release-app/files
[ -e dist/release-app/files/install-linux.sh ] || { echo "finish-release.sh: run $run_id did not contain install-linux.sh" >&2; exit 1; }
[ -e dist/release-app/files/install.ps1 ] || { echo "finish-release.sh: run $run_id did not contain install.ps1" >&2; exit 1; }

BLOOD_CPU=generic ./drive build
sh driver/app/bundle.sh dist/release-app
# pack.sh sees install-linux.sh already in dist/release-app/files and embeds its SHA-256 into install.sh.
sh driver/app/pack.sh "dist/release-app/Blood Drive.app" dist/release-app/files

# If the CI run included vision add-ons (or a model folder was explicitly passed), bundle macOS vision too.
if [ $# -gt 0 ] || ls dist/release-app/files/blood-drive-vision-*.zip >/dev/null 2>&1; then
  BLOOD_CPU=generic ./drive vision "$@"
  cp "dist/vision/blood-drive-vision-$version-macos-arm64.zip" dist/release-app/files/
  cp "dist/vision/blood-drive-vision-$version-macos-arm64.json" dist/release-app/files/
fi

mv dist/release-app/files dist/release

kept=driver/app/signer.txt
now=$(sed -n "s/^  signer='\(.*\)'$/\1/p" dist/release/install.sh)
case "$now" in *"anchor apple generic"*)
  if [ ! -e "$kept" ]; then
    echo "$now" > dist/signer.txt
    echo "This is the first public package. Keep its signer: cp dist/signer.txt $kept"
  fi ;;
esac

echo "From commit $(git rev-parse --short HEAD), in dist/release:"
ls -l dist/release
echo ""
echo "Upload as a draft release with:"
echo "  git tag v$version && git push origin HEAD v$version"
echo "  gh release create v$version --verify-tag --draft --title \"Blood Drive $version\" --generate-notes dist/release/*"
