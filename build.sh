#!/bin/bash
# Usage: ./build.sh [test|install]   Set SIGN_IDENTITY to sign with your own certificate.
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

xcode build -configuration Release -destination 'generic/platform=macOS' CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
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
