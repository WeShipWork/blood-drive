#!/bin/bash
# Builds the native test apps. It starts nothing.
# Usage: build.sh [OUT]   OUT is dist/test-apps in the repository when you leave it out.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../../dist/test-apps}"
mkdir -p "$out"; out="$(cd "$out" && pwd)"
swift=(xcrun swiftc -swift-version 5 -O -target arm64-apple-macosx15.0 -warnings-as-errors)

# bundle NAME ID SOURCES...: one signed app. The signature is ad hoc, so it needs no certificate.
bundle() {
  local name="$1" id="$2" app="$out/$1.app"; shift 2
  mkdir -p "$app/Contents/MacOS"
  "${swift[@]}" -module-name "${name// /}" -o "$app/Contents/MacOS/$name" "$here"/shared/*.swift "$@"
  # LSHandlerRank None: the app can open a file that a test gives it, but it never becomes the default app.
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>CFBundleDocumentTypes</key><array><dict>
<key>CFBundleTypeName</key><string>Any file</string><key>CFBundleTypeRole</key><string>Viewer</string>
<key>LSHandlerRank</key><string>None</string><key>LSItemContentTypes</key><array><string>public.data</string></array>
</dict></array>
</dict></plist>
PLIST
  plutil -lint -s "$app/Contents/Info.plist"
  codesign --force --sign - "$app"
  codesign --verify --strict "$app"
  echo "built $app"
}

bundle Donor dev.blooddrive.donor "$here"/donor/*.swift
bundle Cover dev.blooddrive.cover "$here"/cover/*.swift
bundle "Donor WebKit" dev.blooddrive.donor-webkit "$here"/webkit/*.swift
"${swift[@]}" -module-name Front -o "$out/front" "$here"/shared/Json.swift "$here"/shared/Desk.swift "$here"/front/main.swift
echo "built $out/front"
mkdir -p "$out/web"; cp "$here"/web/* "$out/web/"
echo "copied $out/web"

"$here/check-start.sh" "$out" Donor.app Cover.app "Donor WebKit.app" front web
