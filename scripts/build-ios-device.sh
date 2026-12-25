#!/usr/bin/env bash
# 在 Mac 上本地构建 iPhone / iPad 通用设备版（未签名 IPA，需用爱思助手 / Sideloadly 自签安装）
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${1:-Release}"
DERIVED="build"

xcodebuild \
  -project HaoFenShu.xcodeproj \
  -scheme HaoFenShu \
  -configuration "$CONFIG" \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="$DERIVED/Build/Products/${CONFIG}-iphoneos/HaoFenShu.app"
if [ ! -d "$APP" ]; then
  echo "构建产物不存在：$APP" >&2
  exit 1
fi

rm -rf Payload
mkdir -p Payload
cp -R "$APP" Payload/HaoFenShu.app
OUT="HaoFenShu-iOS-iPadOS-unsigned.ipa"
rm -f "$OUT"
zip -qry "$OUT" Payload
rm -rf Payload

echo "已生成：$(pwd)/$OUT"