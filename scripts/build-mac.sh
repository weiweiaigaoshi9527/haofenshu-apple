#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${1:-Release}"
DERIVED="build"

xcodebuild \
  -project HaoFenShu.xcodeproj \
  -scheme HaoFenShu \
  -configuration "$CONFIG" \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  build

APP="$DERIVED/Build/Products/$CONFIG/HaoFenShu.app"
if [ ! -d "$APP" ]; then
  echo "构建产物不存在：$APP" >&2
  exit 1
fi

# 本地 ad-hoc 签名，避免 Gatekeeper 直接拒绝未签名 App
codesign --force --deep --sign - "$APP" 2>/dev/null || true

echo "已生成：$(pwd)/$APP"
echo "运行：open \"$APP\""
