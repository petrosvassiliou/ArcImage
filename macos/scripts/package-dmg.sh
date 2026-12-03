#!/usr/bin/env bash
# ==============================================================================
# ArcImage for macOS — DMG & ZIP Release Packager
# Builds ArcImage.app (release) and packages both a drag-to-Applications .dmg
# and a notarization/GitHub-ready .zip archive into ../dist/.
# ==============================================================================
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$MACOS_DIR/.." && pwd)"
VERSION="${1:-2.0.0-beta.1}"
DIST_DIR="${2:-$REPO_ROOT/dist}"

"$MACOS_DIR/scripts/build-app.sh" release

APP_BUNDLE="$MACOS_DIR/build/ArcImage.app"
mkdir -p "$DIST_DIR"

ZIP_OUT="$DIST_DIR/ArcImage-${VERSION}-macOS-arm64.zip"
DMG_OUT="$DIST_DIR/ArcImage-${VERSION}-macOS-arm64.dmg"

echo "==> Creating macOS ZIP archive: $ZIP_OUT"
rm -f "$ZIP_OUT"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_OUT"

echo "==> Creating drag-to-Applications macOS DMG: $DMG_OUT"
STAGE_DIR="$(mktemp -d)"
cp -R "$APP_BUNDLE" "$STAGE_DIR/ArcImage.app"
ln -s /Applications "$STAGE_DIR/Applications"

rm -f "$DMG_OUT"
hdiutil create \
  -volname "ArcImage ${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_OUT" >/dev/null

rm -rf "$STAGE_DIR"

echo "macOS release artifacts created:"
ls -lh "$DMG_OUT" "$ZIP_OUT"
