#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCT_NAME="GitScope"
BUNDLE_ID="com.oreo.GitScope"
BUILD_DIR="$ROOT_DIR/.build/release"
APP_DIR="$ROOT_DIR/.build/${PRODUCT_NAME}.app"
INSTALL_DIR="${GITSCOPE_INSTALL_DIR:-/Applications}"
if [[ ! -w "$INSTALL_DIR" ]]; then
  INSTALL_DIR="${HOME}/Applications"
fi

usage() {
  cat <<USAGE
Usage: scripts/build-app.sh [--install] [--open]

Builds ${PRODUCT_NAME}.app at:
  ${APP_DIR}

Options:
  --install   Copy the app to ${INSTALL_DIR}/${PRODUCT_NAME}.app
  --open      Open the built or installed app after packaging
USAGE
}

INSTALL=0
OPEN_APP=0

for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL=1
      ;;
    --open)
      OPEN_APP=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      usage >&2
      exit 64
      ;;
  esac
done

cd "$ROOT_DIR"
swift build -c release --product "$PRODUCT_NAME"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BUILD_DIR/$PRODUCT_NAME" "$APP_DIR/Contents/MacOS/$PRODUCT_NAME"
chmod +x "$APP_DIR/Contents/MacOS/$PRODUCT_NAME"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${PRODUCT_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${PRODUCT_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${PRODUCT_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
</dict>
</plist>
PLIST

xattr -cr "$APP_DIR" 2>/dev/null || true
codesign --force --deep --sign - "$APP_DIR" >/dev/null

TARGET_APP="$APP_DIR"
if [[ "$INSTALL" -eq 1 ]]; then
  mkdir -p "$INSTALL_DIR"
  rm -rf "$INSTALL_DIR/${PRODUCT_NAME}.app"
  ditto --noqtn "$APP_DIR" "$INSTALL_DIR/${PRODUCT_NAME}.app"
  TARGET_APP="$INSTALL_DIR/${PRODUCT_NAME}.app"
fi

xattr -cr "$TARGET_APP" 2>/dev/null || true
xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true
xattr -dr com.apple.provenance "$TARGET_APP" 2>/dev/null || true
"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister" -f "$TARGET_APP" 2>/dev/null || true

if [[ "$OPEN_APP" -eq 1 ]]; then
  open "$TARGET_APP"
fi

echo "$TARGET_APP"
