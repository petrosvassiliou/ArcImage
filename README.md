> **Archived Repository:** This multi-platform repository has been archived. Active development continues exclusively for Apple platforms (macOS, iPadOS, iOS, and iPhone Duo) in **ArcImageX**.

<div align="center">

<img src="docs/logo.svg" alt="ArcImage Logo" width="112" height="112" />

# ArcImage

**Native File Browser, Multi-Format Archiver & Batch Image Studio for macOS and Android Phones & Foldables**

[![Latest Release](https://img.shields.io/github/v/release/petrosvassiliou/ArcImage?style=flat-square&logo=github&label=Release&color=4338CA)](https://github.com/petrosvassiliou/ArcImage/releases/latest)
[![Android CI](https://img.shields.io/github/actions/workflow/status/petrosvassiliou/ArcImage/android-ci.yml?branch=main&style=flat-square&logo=githubactions&label=CI)](https://github.com/petrosvassiliou/ArcImage/actions/workflows/android-ci.yml)
[![macOS 26+](https://img.shields.io/badge/macOS-26%2B%20Liquid%20Glass-0891B2?style=flat-square&logo=apple&logoColor=white)](#macos--liquid-glass--finder-integration)
[![Android API 28–36](https://img.shields.io/badge/Android-9.0%E2%80%9317%20(API%2028%E2%80%9336)-4338CA?style=flat-square&logo=android&logoColor=white)](#android-phones--foldables--material-3-expressive)
[![Material 3 Expressive](https://img.shields.io/badge/Jetpack%20Compose-Material%203%20Expressive-7C3AED?style=flat-square&logo=jetpackcompose&logoColor=white)](https://developer.android.com/jetpack/compose)
[![Languages](https://img.shields.io/badge/Languages-EN%20%C2%B7%20DE%20%C2%B7%20IT%20%C2%B7%20FR%20%C2%B7%20ES%20%C2%B7%20EL-00A896?style=flat-square)](#localization)

</div>

---

**ArcImage** is a 100% offline, privacy-first utility suite built with **zero cross-platform compromises**:
- **macOS (`macos/`):** Native **Swift 6 + SwiftUI / AppKit** application featuring Apple **Liquid Glass** (`GlassEffectContainer`, `.glassEffect`, `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)`), native macOS controls, **Light Mode out-of-the-box default** (with Light / Dark / System switching), **Quick Look**, and deep **Finder** integration.
- **Android Phones & Foldables (`:app`):** Native **Kotlin + Jetpack Compose** application crafted with **Material 3 Expressive** (`ShortNavigationBar`, `WideNavigationRail`, connected Split Buttons & morphing button groups, spring physics, **Dynamic Color + System theme default**) and hinge-aware **Foldable** postures (**Book Fold**, **Tabletop / Flex Mode**, and **Unfolded Dual-Pane**).

Both apps deliver full 3-workspace parity across **Files Browser**, **Archive Manager & Explorer**, and **Batch Image Studio** in 6 languages (`EN`, `DE`, `IT`, `FR`, `ES`, `EL`).

---

## macOS — Liquid Glass & Finder Integration

### Highlights
- **Real Apple Liquid Glass UI:** Built natively against the macOS 26+ SDK using `GlassEffectContainer`, interactive `.glassEffect(.regular.interactive())` floating action bars & cards, `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)`, translucent `NavigationSplitView` sidebar, and a collapsible right-hand `.inspector` column.
- **Light Mode Default + Full Appearance Control:** Launches in crisp **Light** appearance (`.aqua`) by default, with instant switching between **Light**, **Dark** (`.darkAqua`), and **System** from both the window toolbar and the **Workspace → Appearance** menu.
- **Deep Finder Integration:**
  - **Finder "Open With" & Dock Drop (`CFBundleDocumentTypes`):** Registered for archives (`.zip`, `.7z`, `.rar`, `.tar`, `.tar.gz`, `.tar.bz2`, `.tar.xz`, `.gz`, `.bz2`, `.xz`), images (`JPG`, `PNG`, `HEIC`, `WebP`, `GIF`, `BMP`, `TIFF`), and folders.
  - **Finder Services / Quick Actions (`NSServices`):** Right-click items in Finder to invoke *Compress with ArcImage*, *Extract Archive with ArcImage*, or *Resize & Convert Images with ArcImage*.
  - **Quick Look, Share & Reveal in Finder:** Preview any file or batch image with Quick Look (`⌘Y`), share via native macOS `ShareLink`, move items safely to the macOS **Trash**, or jump straight to Finder (`⌘⇧R`).
- **Zero-JVM Native Engines:** Hardware-accelerated `ImageIO` / `CoreGraphics` image resizing & EXIF stripping/preservation, plus Zip-Slip-guarded archive compression & extraction powered by macOS `libarchive` (`bsdtar`), `zip`/`unzip` (with password support), `gzip`, `bzip2`, and `xz`.

### Building & Testing on macOS

```bash
# Run Swift 6 unit tests (Light-mode default, ZipSlipGuard, Archive codecs, ImageIO Studio, Finder routing)
./macos/scripts/test-macos.sh

# Build & ad-hoc sign the native ArcImage.app bundle (macos/build/ArcImage.app)
./macos/scripts/build-app.sh release

# Launch ArcImage.app
open macos/build/ArcImage.app
```

---

## Android Phones & Foldables — Material 3 Expressive

### Highlights
- **Material 3 Expressive Design System:**
  - **Dynamic Color + System Theme Default** on Android 12+ (with Light, Dark, System, and Dynamic Color controls in the top bar).
  - **Expressive Navigation & Controls:** `ShortNavigationBar` on phones and cover displays, collapsible `WideNavigationRail` on unfolded foldables and tablets, connected `ExpressiveSplitButton` (pairing Android's native Photo Picker with the Document Picker, and Add Files with Add Folder), morphing segmented button groups (`PillTabs`), spring-animated squircle-to-pill cards, and tactile haptic feedback.
- **Optimized for Foldables (`FoldableLayoutState` & AndroidX Window 1.5):**
  - **Unfolded Inner Display (`600–839dp`) & Expanded (`840dp+`):** Dual-pane master/detail layouts across all three workspaces — including a new live **File & Folder Inspector** right pane in `Files`, side-by-side **Archive Info + Contents Explorer**, and two-pane **Image Batch Grid + Live Before/After Controls** (`calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth`).
  - **Book Posture (Half-Opened Vertical Hinge):** Automatically collapses the side rail, proportions left/right panes around the physical crease, and enforces exact pixel-to-dp hinge gutter clearance (`separatingVerticalHingeBounds`) so controls never straddle the fold.
  - **Tabletop / Flex Posture (Half-Opened Horizontal Hinge):** Places visual previews and lists on the upper half above the crease while anchoring navigation chips, sliders, and primary actions on the flat lower half.

### Supported Formats

| Capability | Formats | Security & Metadata |
| :--- | :--- | :--- |
| **Compress** | `.zip`, `.7z`, `.tar`, `.tar.gz`, `.tar.bz2`, `.tar.xz`, `.gz`, `.bz2`, `.xz` | AES-256 / Zip password support, 4 compression levels |
| **Inspect & Extract** | All above + `.rar` (**RAR4 & RAR5**) | `ZipSlipGuard` canonical path & symlink escape protection |
| **Batch Image Studio** | `JPG`, `PNG`, `HEIC`, `WEBP`, `GIF`, `BMP` | Aspect-ratio lock, 1–100% quality, EXIF preserve or privacy strip |

### Building & Testing on Android

```bash
# Configure local JDK 17 + Android SDK API 36 on macOS (one-time helper)
./scripts/setup-macos.sh

# Run JVM unit tests (ViewModels, Foldable postures, Archive codecs, AES-256, ZipSlipGuard, GIF/BMP encoders)
./gradlew testDebugUnitTest

# Run Android Lint checks
./gradlew lintDebug lintVitalRelease

# Build debug & release APKs (universal, arm64-v8a, x86_64)
./gradlew assembleDebug assembleRelease
```

---

## Localization

Instant runtime language switching across **English** (`en`), **German** (`de`), **Italian** (`it`), **French** (`fr`), **Spanish** (`es`), and **Greek** (`el`) on both macOS and Android.

---

## Security & Privacy

- **100% Local Processing:** Zero analytics SDKs, zero ads, and zero cloud uploads.
- **Zip-Slip Protection:** Every archive extraction path on both macOS (`MacZipSlipGuard`) and Android (`ZipSlipGuard`) is canonicalized and verified before writing to disk.
- **Play-Protect-Compliant Android Updates:** Uses official Google Play In-App Updates or browser release notes without requesting `REQUEST_INSTALL_PACKAGES`.
