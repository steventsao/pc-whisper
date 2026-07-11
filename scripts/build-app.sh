#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h:h}"
cd "$ROOT"

command -v xcodegen >/dev/null || {
  print -u2 "Missing xcodegen. Install it with: brew install xcodegen"
  exit 1
}

xcodegen generate
xcodebuild \
  -project PCWhisper.xcodeproj \
  -scheme PCWhisper \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath .build/DerivedData \
  CODE_SIGN_IDENTITY=- \
  build

mkdir -p dist
rm -rf "dist/PCWhisper.app"
ditto ".build/DerivedData/Build/Products/Release/PCWhisper.app" "dist/PCWhisper.app"
print "Built $ROOT/dist/PCWhisper.app"
