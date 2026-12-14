#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ImhotepFrancoArab"
VOLUME_NAME="Imhotep FrancoArab"
BUNDLE_DIR="$ROOT_DIR/dist/${APP_NAME}.app"
DMG_PATH="$ROOT_DIR/dist/${APP_NAME}-macOS.dmg"
RW_DMG="$ROOT_DIR/dist/${APP_NAME}-rw.dmg"
STAGING_DIR="$(mktemp -d /tmp/imhotep_dmg_staging.XXXXXX)"

cleanup() {
  rm -rf "$STAGING_DIR" "$RW_DMG"
}
trap cleanup EXIT

# 1. Build (and sign) the .app bundle (forwards optional --bump / --bump=minor|major)
"$ROOT_DIR/scripts/build_macos.sh" "$@"

APP_VERSION="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["macos"]["version"])' "$ROOT_DIR/versions.json" 2>/dev/null || echo "0.1.0")"
VERSIONED_DMG_PATH="$ROOT_DIR/dist/${APP_NAME}-macOS-v${APP_VERSION}.dmg"

if [[ ! -d "$BUNDLE_DIR" ]]; then
  echo "Error: $BUNDLE_DIR not found."
  exit 1
fi

echo "==> [DMG 1/4] Staging ${APP_NAME}.app and Applications drag-and-drop link..."
cp -R "$BUNDLE_DIR" "$STAGING_DIR/${APP_NAME}.app"
ln -s /Applications "$STAGING_DIR/Applications"

echo "==> [DMG 2/4] Creating writable disk image..."
rm -f "$DMG_PATH" "$RW_DMG"
hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDRW \
  "$RW_DMG" >/dev/null

echo "==> [DMG 3/4] Configuring drag-and-drop Finder layout & volume icon..."
ATTACH_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG")"
MOUNT_DIR="$(echo "$ATTACH_OUTPUT" | awk -F'\t' '/\/Volumes\// {print $NF; exit}')"

if [[ -n "$MOUNT_DIR" && -d "$MOUNT_DIR" ]]; then
  # Apply custom volume icon if available
  if [[ -f "$ROOT_DIR/assets/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/assets/AppIcon.icns" "$MOUNT_DIR/.VolumeIcon.icns"
    SetFile -c icnC "$MOUNT_DIR/.VolumeIcon.icns" 2>/dev/null || true
    SetFile -a C "$MOUNT_DIR" 2>/dev/null || true
  fi

  # Position App on the left and Applications folder on the right via Finder AppleScript
  osascript <<EOF >/dev/null 2>&1 || true
tell application "Finder"
  tell disk "$VOLUME_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 140, 740, 460}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set position of item "${APP_NAME}.app" of container window to {150, 155}
    set position of item "Applications" of container window to {390, 155}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF

  sync
  hdiutil detach "$MOUNT_DIR" -quiet || hdiutil detach "$MOUNT_DIR" -force -quiet
fi

echo "==> [DMG 4/4] Compressing final read-only DMG..."
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null

# Optional: Sign & Notarize for zero Gatekeeper warnings on macOS
if [[ -n "${DEVELOPER_ID:-}" ]]; then
  echo "==> Signing DMG with Developer ID..."
  codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG_PATH"

  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    echo "==> Submitting DMG to Apple Notarization (profile: ${NOTARY_PROFILE})..."
    xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
    echo "==> Stapling notarization ticket to DMG..."
    xcrun stapler staple "$DMG_PATH"
    xcrun stapler validate "$DMG_PATH"
  else
    echo "Note: DEVELOPER_ID was set without NOTARY_PROFILE. Set NOTARY_PROFILE to notarize & staple."
  fi
else
  echo "Note: Built with ad-hoc signing (no DEVELOPER_ID set)."
  echo "      To open without macOS Gatekeeper warnings on other Macs, sign & notarize with:"
  echo "      DEVELOPER_ID=\"Developer ID Application: ...\" NOTARY_PROFILE=\"...\" ./scripts/build_dmg.sh"
fi

cp -f "$DMG_PATH" "$VERSIONED_DMG_PATH"

echo ""
echo "DMG ready (macOS v${APP_VERSION}, release tag: macos-v${APP_VERSION}):"
echo "  - $VERSIONED_DMG_PATH"
echo "  - $DMG_PATH"
ls -lh "$VERSIONED_DMG_PATH" "$DMG_PATH"
