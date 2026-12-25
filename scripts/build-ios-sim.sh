#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${1:-Debug}"
DERIVED="build"

xcodebuild \
  -project HaoFenShu.xcodeproj \
  -scheme HaoFenShu \
  -configuration "$CONFIG" \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  build

APP="$DERIVED/Build/Products/${CONFIG}-iphonesimulator/HaoFenShu.app"
if [ ! -d "$APP" ]; then
  echo "构建产物不存在：$APP" >&2
  exit 1
fi

echo "已生成：$(pwd)/$APP"
echo "安装到已启动的模拟器：xcrun simctl install booted \"$APP\""
