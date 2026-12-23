#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="TuoYuCleaner"
APP_DISPLAY="托予净化"
APP_DIR="build/${APP_DISPLAY}.app"
ARCH="$(uname -m)"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

swiftc -O -swift-version 5 -parse-as-library \
  -target "${ARCH}-apple-macosx14.0" \
  -framework SwiftUI -framework AppKit -framework CryptoKit \
  Sources/*.swift \
  -o "$APP_DIR/Contents/MacOS/${APP_NAME}"

cp Info.plist "$APP_DIR/Contents/Info.plist"

# 应用图标（浅色 + 夜间两套）
if [ -f "Assets/AppIcon.icns" ]; then
  cp "Assets/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi
if [ -f "Assets/AppIcon-Dark.icns" ]; then
  cp "Assets/AppIcon-Dark.icns" "$APP_DIR/Contents/Resources/AppIcon-Dark.icns"
fi
if [ -f "Assets/AppIcon-1024.png" ]; then
  cp "Assets/AppIcon-1024.png" "$APP_DIR/Contents/Resources/AppIcon-1024.png"
fi
if [ -f "Assets/AppIcon-Dark-1024.png" ]; then
  cp "Assets/AppIcon-Dark-1024.png" "$APP_DIR/Contents/Resources/AppIcon-Dark-1024.png"
fi
if [ -f "Assets/MenuBarIcon.png" ]; then
  cp "Assets/MenuBarIcon.png" "$APP_DIR/Contents/Resources/MenuBarIcon.png"
fi

# 中英文本地化名称
mkdir -p "$APP_DIR/Contents/Resources/zh-Hans.lproj" "$APP_DIR/Contents/Resources/en.lproj"
cat > "$APP_DIR/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" <<'STRINGS'
CFBundleDisplayName = "托予净化";
CFBundleName = "托予净化";
STRINGS
cat > "$APP_DIR/Contents/Resources/en.lproj/InfoPlist.strings" <<'STRINGS'
CFBundleDisplayName = "TuoYu Cleaner";
CFBundleName = "TuoYu Cleaner";
STRINGS

# 签名：优先使用本机钥匙串里的 Apple Development / Developer ID 证书，
# 保持代码签名身份稳定，避免每次重新编译后 TCC 授权失效。
if [ -z "${SIGN_IDENTITY:-}" ]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Developer ID Application|Apple Development/ {print $2; exit}')"
fi
if [ -z "${SIGN_IDENTITY:-}" ]; then
  SIGN_IDENTITY="-"
fi
echo "Signing with: $SIGN_IDENTITY"
codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
echo "Built: $APP_DIR"
