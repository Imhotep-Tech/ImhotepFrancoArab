#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ImhotepFrancoArab"
BUNDLE_DIR="$ROOT_DIR/dist/${APP_NAME}.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

# Optional auto-increment: `./scripts/build_macos.sh --bump` (or `--bump=minor` / `--bump=major`)
for arg in "$@"; do
  case "$arg" in
    --bump)
      echo "==> Auto-incrementing macOS patch version in versions.json..."
      "$ROOT_DIR/scripts/bump_version.sh" macos patch
      ;;
    --bump=*)
      BUMP_PART="${arg#--bump=}"
      echo "==> Auto-incrementing macOS ${BUMP_PART} version in versions.json..."
      "$ROOT_DIR/scripts/bump_version.sh" macos "$BUMP_PART"
      ;;
  esac
done

APP_VERSION="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["macos"]["version"])' "$ROOT_DIR/versions.json" 2>/dev/null || echo "0.1.0")"
APP_BUILD="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["macos"]["build"])' "$ROOT_DIR/versions.json" 2>/dev/null || echo "1")"
echo "==> Building ${APP_NAME} for macOS v${APP_VERSION} (build ${APP_BUILD})..."

echo "==> [1/4] Building Rust core (imhotep-core) in release mode..."
(cd "$ROOT_DIR/core" && cargo build --release)

echo "==> [2/4] Building native macOS Swift app in release mode..."
(cd "$ROOT_DIR/macos" && swift build -c release)

SWIFT_BIN="$(cd "$ROOT_DIR/macos" && swift build -c release --show-bin-path)/${APP_NAME}"
if [[ ! -f "$SWIFT_BIN" ]]; then
  echo "Error: compiled binary not found at $SWIFT_BIN"
  exit 1
fi

echo "==> [3/4] Assembling ${BUNDLE_DIR}..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR/data"

cp "$SWIFT_BIN" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/core/data/"* "$RESOURCES_DIR/data/"
if [[ -f "$ROOT_DIR/assets/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/assets/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi
if [[ -f "$ROOT_DIR/assets/logo.png" ]]; then
  cp "$ROOT_DIR/assets/logo.png" "$RESOURCES_DIR/logo.png"
fi

cat > "$CONTENTS_DIR/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>ImhotepFrancoArab</string>
    <key>CFBundleIdentifier</key>
    <string>tech.imhotep.francoarab</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Imhotep FrancoArab</string>
    <key>CFBundleDisplayName</key>
    <string>Imhotep FrancoArab</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${APP_BUILD}</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

if [[ -n "${DEVELOPER_ID:-}" ]]; then
  echo "==> [4/4] Developer ID signing (Hardened Runtime) ${BUNDLE_DIR}..."
  codesign --force --deep --options runtime --timestamp --sign "$DEVELOPER_ID" "$BUNDLE_DIR"
else
  echo "==> [4/4] Ad-hoc code signing ${BUNDLE_DIR}..."
  codesign --force --deep --sign - "$BUNDLE_DIR"
  # Clear stale ad-hoc Accessibility & Input Monitoring TCC entries so macOS doesn't silently reject the rebuilt binary
  tccutil reset Accessibility tech.imhotep.francoarab >/dev/null 2>&1 || true
  tccutil reset ListenEvent tech.imhotep.francoarab >/dev/null 2>&1 || true
fi

echo ""
echo "Built successfully: $BUNDLE_DIR"
echo "Run it with: open \"$BUNDLE_DIR\""
