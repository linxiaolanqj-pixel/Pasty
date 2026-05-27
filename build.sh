#!/usr/bin/env bash
# 把 swift build 的产物打包成 Pasty.app
# 用法: ./build.sh
set -euo pipefail

APP_NAME="Pasty"
BUNDLE_ID="com.pasty.app"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "▶ swift build (release)"
cd "$ROOT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)"
EXEC="$BIN_PATH/$APP_NAME"

if [[ ! -x "$EXEC" ]]; then
    echo "✘ 未找到可执行文件: $EXEC"
    exit 1
fi

APP_DIR="$ROOT_DIR/$APP_NAME.app"
echo "▶ 组装 $APP_DIR"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$EXEC" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Build/Info.plist" "$APP_DIR/Contents/Info.plist"

# 把 SPM 处理过的资源 bundle 一并带进来（如果有），通常是 Pasty_Pasty.bundle
shopt -s nullglob
for bundle in "$BIN_PATH"/*.bundle; do
    cp -R "$bundle" "$APP_DIR/Contents/Resources/"
done
shopt -u nullglob

# 给本机签个 ad-hoc，否则 macOS 会拦截"未签名 App"
echo "▶ ad-hoc codesign"
codesign --force --deep --sign - "$APP_DIR" >/dev/null

echo ""
echo "✔ 构建完成: $APP_DIR"
echo ""
echo "运行方式："
echo "  open '$APP_DIR'"
echo "或安装到 /Applications："
echo "  cp -R '$APP_DIR' /Applications/"
