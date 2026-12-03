#!/usr/bin/env bash
# ==============================================================================
# ArcImage for macOS — Native Liquid Glass .app Bundle Builder
# Builds the Swift 6 executable, generates AppIcon.icns, bundles Info.plist with
# Finder Open-With & NSServices Quick Actions, and ad-hoc signs ArcImage.app.
# ==============================================================================
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$MACOS_DIR"

CONFIG="${1:-release}"
OUT_DIR="$MACOS_DIR/build"
APP_BUNDLE="$OUT_DIR/ArcImage.app"

# Select MacOSX26.5.sdk automatically when CommandLineTools is active without Xcode.app
if ! xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
  if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
  fi
fi

echo "==> [1/4] Building ArcImage ($CONFIG) with Swift 6..."
swift build -c "$CONFIG"
BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)/ArcImage"

echo "==> [2/4] Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/ArcImage"
chmod +x "$APP_BUNDLE/Contents/MacOS/ArcImage"
cp "$MACOS_DIR/Packaging/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

echo "==> [3/4] Generating high-DPI macOS AppIcon.icns..."
ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" << 'SWIFT_ICON'
import AppKit
import CoreGraphics
import Foundation

let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: px,
        height: px,
        bitsPerComponent: 8,
        bytesPerRow: px * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let f = CGFloat(px)
    let inset = f * 0.08
    let rect = CGRect(x: inset, y: inset, width: f - inset * 2, height: f - inset * 2)
    let path = CGPath(roundedRect: rect, cornerWidth: f * 0.22, cornerHeight: f * 0.22, transform: nil)
    ctx.addPath(path)
    ctx.clip()

    let colors = [
        CGColor(srgbRed: 0.27, green: 0.22, blue: 0.85, alpha: 1.0),
        CGColor(srgbRed: 0.45, green: 0.20, blue: 0.90, alpha: 1.0),
        CGColor(srgbRed: 0.03, green: 0.68, blue: 0.82, alpha: 1.0)
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: f), end: CGPoint(x: f, y: 0), options: [])

    // Amber sun accent
    ctx.setFillColor(CGColor(srgbRed: 0.98, green: 0.75, blue: 0.16, alpha: 0.95))
    ctx.fillEllipse(in: CGRect(x: f * 0.60, y: f * 0.60, width: f * 0.16, height: f * 0.16))

    // Sculpted white arch / mountain silhouette
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.92))
    let mtn = CGMutablePath()
    mtn.move(to: CGPoint(x: f * 0.18, y: f * 0.22))
    mtn.addLine(to: CGPoint(x: f * 0.43, y: f * 0.56))
    mtn.addLine(to: CGPoint(x: f * 0.58, y: f * 0.38))
    mtn.addLine(to: CGPoint(x: f * 0.70, y: f * 0.50))
    mtn.addLine(to: CGPoint(x: f * 0.84, y: f * 0.22))
    mtn.closeSubpath()
    ctx.addPath(mtn)
    ctx.fillPath()

    let cgImg = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cgImg)
    let png = rep.representation(using: .png, properties: [:])!
    try png.write(to: outDir.appendingPathComponent(filename))
}
SWIFT_ICON

iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET_DIR")"

echo "==> [4/4] Signing $APP_BUNDLE and refreshing macOS Services..."
codesign --force --deep --sign - "$APP_BUNDLE"

# Sync ~/Applications/ArcImage.app (and /Applications/ArcImage.app if already installed & writable)
# so macOS pbs & Finder Quick Actions always locate the latest signed binary.
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/ArcImage.app"
cp -R "$APP_BUNDLE" "$HOME/Applications/ArcImage.app"
if [[ -d "/Applications/ArcImage.app" && -w "/Applications/ArcImage.app" ]]; then
  rm -rf "/Applications/ArcImage.app"
  cp -R "$APP_BUNDLE" "/Applications/ArcImage.app"
fi

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -f "$APP_BUNDLE" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$HOME/Applications/ArcImage.app" >/dev/null 2>&1 || true
fi

if [[ -x "/System/Library/CoreServices/pbs" ]]; then
  /System/Library/CoreServices/pbs -update >/dev/null 2>&1 || true
fi

echo "Built native Liquid Glass macOS app at: $APP_BUNDLE"
