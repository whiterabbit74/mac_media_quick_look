#!/bin/bash
# Usage: ./build.sh [test|install|release]
# Set SIGN_IDENTITY and TEAM_ID to sign with your own certificate.
# "release" makes a notarized disk image; it needs a Developer ID identity and NOTARY_PROFILE.
set -euo pipefail
cd "$(dirname "$0")"

if command -v xcodegen >/dev/null; then xcodegen generate --quiet; fi
xcode() {
  xcodebuild "$@" -project VideoQuickLook.xcodeproj -scheme VideoQuickLook -derivedDataPath build/DerivedData \
    -quiet CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="${SIGN_IDENTITY:--}" DEVELOPMENT_TEAM="${TEAM_ID:-}"
}

if [[ "${1:-}" == test ]]; then
  xcode test -destination "platform=macOS,arch=$(uname -m)"
  exit
fi

timestamp=
if [[ "${1:-}" == release ]]; then
  : "${SIGN_IDENTITY:?}" "${NOTARY_PROFILE:?}"
  timestamp=--timestamp
fi

xcode build -configuration Release -destination 'generic/platform=macOS' CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  OTHER_CODE_SIGN_FLAGS="$timestamp"
app=build/DerivedData/Build/Products/Release/VideoQuickLook.app
rm -rf build/VideoQuickLook.app
mv "$app" build/VideoQuickLook.app
echo "Built build/VideoQuickLook.app"

if [[ "${1:-}" == install ]]; then
  rm -rf /Applications/VideoQuickLook.app
  mv build/VideoQuickLook.app /Applications/
  pluginkit -a /Applications/VideoQuickLook.app/Contents/PlugIns/VideoQuickLookExtension.appex
  qlmanage -r >/dev/null
  open /Applications/VideoQuickLook.app
  echo "Installed to /Applications. Select an .mkv in Finder and press Space."
fi

if [[ "${1:-}" == release ]]; then
  rm -rf build/dmg build/VideoQuickLook.dmg
  mkdir build/dmg
  mv build/VideoQuickLook.app build/dmg/
  ln -s /Applications build/dmg/Applications
  hdiutil create -quiet -volname "Video Quick Look" -srcfolder build/dmg -format UDZO build/VideoQuickLook.dmg
  codesign --sign "$SIGN_IDENTITY" --timestamp build/VideoQuickLook.dmg
  xcrun notarytool submit build/VideoQuickLook.dmg --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple build/VideoQuickLook.dmg
fi
