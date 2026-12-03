import AppKit
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import ArcImageCore

@Suite("ArcImage macOS Core & Finder Integration Tests")
struct ArcImageCoreTests {

    @Test("Default macOS appearance is Light Mode out of the box and persists changes")
    @MainActor
    func defaultAppearanceIsLightMode() {
        let suiteName = "com.arcimage.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = MacAppState(userDefaults: defaults)
        #expect(state.appearanceMode == .light)
        #expect(state.appearanceMode.colorScheme == .light)

        state.appearanceMode = .dark
        let reloaded = MacAppState(userDefaults: defaults)
        #expect(reloaded.appearanceMode == .dark)
    }

    @Test("All 6 supported languages resolve localized workspace and Finder strings")
    func sixLanguagesResolveCleanly() {
        for lang in MacLanguage.allCases {
            let l10n = ArcStrings(language: lang)
            #expect(!l10n.appSubtitle.isEmpty)
            #expect(!l10n.workspaceTitle(.files).isEmpty)
            #expect(!l10n.workspaceTitle(.archiveManager).isEmpty)
            #expect(!l10n.workspaceTitle(.imageStudio).isEmpty)
            #expect(!l10n.revealInFinder.isEmpty)
        }
        #expect(ArcStrings(language: .el).workspaceTitle(.imageStudio) == "Στούντιο Εικόνας")
    }

    @Test("Zip-Slip guard blocks path traversal while permitting nested archive paths")
    func zipSlipGuardBlocksTraversal() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("zipslip_\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let safe = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: root, entryPath: "docs/2026/report.pdf")
        #expect(safe.path.hasSuffix("/docs/2026/report.pdf"))

        #expect(throws: MacArchiveError.self) {
            _ = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: root, entryPath: "../../etc/passwd")
        }
        #expect(throws: MacArchiveError.self) {
            _ = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: root, entryPath: "/tmp/escape.sh")
        }
    }

    @Test("Archive engine compresses, inspects, and extracts ZIP (with password) and TAR.GZ")
    func archiveRoundTripZipAndTarGz() throws {
        let fm = FileManager.default
        let workDir = fm.temporaryDirectory.appendingPathComponent("arc_test_\(UUID().uuidString)")
        let srcDir = workDir.appendingPathComponent("src")
        let outDir = workDir.appendingPathComponent("out")
        let extDir = workDir.appendingPathComponent("extracted")
        try fm.createDirectory(at: srcDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: workDir) }

        let helloFile = srcDir.appendingPathComponent("hello.txt")
        try "Hello Liquid Glass macOS!".write(to: helloFile, atomically: true, encoding: .utf8)

        // 1. Standard TAR.GZ round-trip
        let tarGzURL = try MacArchiveService.compressItems(
            sourceURLs: [helloFile],
            destinationDirectory: outDir,
            config: MacCompressionConfig(archiveBaseName: "bundle", format: .tarGz, level: .normal)
        )
        let tarEntries = try MacArchiveService.inspectArchive(at: tarGzURL)
        #expect(tarEntries.count == 1)
        #expect(tarEntries[0].name == "hello.txt")

        let extractedTarDir = try MacArchiveService.extractArchive(at: tarGzURL, to: extDir)
        let extractedText = try String(contentsOf: extractedTarDir.appendingPathComponent("hello.txt"), encoding: .utf8)
        #expect(extractedText == "Hello Liquid Glass macOS!")

        // 2. Password-protected ZIP round-trip
        let encZipURL = try MacArchiveService.compressItems(
            sourceURLs: [helloFile],
            destinationDirectory: outDir,
            config: MacCompressionConfig(archiveBaseName: "secret", format: .zip, level: .fast, password: "macPass42")
        )
        let zipEntries = try MacArchiveService.inspectArchive(at: encZipURL)
        #expect(zipEntries.count == 1)
        #expect(zipEntries[0].isEncrypted == true)

        #expect(throws: MacArchiveError.self) {
            _ = try MacArchiveService.extractArchive(at: encZipURL, to: extDir, password: nil)
        }

        let unlockedDir = try MacArchiveService.extractArchive(at: encZipURL, to: extDir, password: "macPass42")
        let unlockedText = try String(contentsOf: unlockedDir.appendingPathComponent("hello.txt"), encoding: .utf8)
        #expect(unlockedText == "Hello Liquid Glass macOS!")
    }

    @Test("Image Studio resizes, locks aspect ratio, and encodes JPG, PNG, and 32-bit BMP")
    func imageStudioResizeAndConvert() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("img_test_\(UUID().uuidString)")
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        // Create synthetic 400x200 PNG test image
        let srcURL = tempDir.appendingPathComponent("sample.png")
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(
            data: nil,
            width: 400,
            height: 200,
            bitsPerComponent: 8,
            bytesPerRow: 400 * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.setFillColor(CGColor(srgbRed: 0.25, green: 0.45, blue: 0.95, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
        let cgImg = ctx.makeImage()!
        let pngData = NSMutableData()
        let dest = CGImageDestinationCreateWithData(pngData as CFMutableData, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, cgImg, nil)
        CGImageDestinationFinalize(dest)
        try (pngData as Data).write(to: srcURL)

        let items = MacImageService.loadBatchItems(from: [srcURL])
        #expect(items.count == 1)
        #expect(items[0].originalWidth == 400)
        #expect(items[0].originalHeight == 200)

        // 50% scale to JPG -> 200x100
        let jpgCfg = MacImageProcessConfig(resizeMode: .percent50, quality: 82, outputFormat: .jpeg, preserveExif: false)
        let processedJpg = try MacImageService.processSingleImage(
            item: items[0],
            config: jpgCfg,
            destinationDirectory: tempDir
        )
        #expect(processedJpg.outputWidth == 200)
        #expect(processedJpg.outputHeight == 100)
        #expect((processedJpg.actualOutputBytes ?? 0) > 0)

        // Exact pixels with aspect lock (100x100 box on 2:1 image -> 100x50) to BMP
        let bmpCfg = MacImageProcessConfig(
            resizeMode: .exactPixels,
            exactWidth: 100,
            exactHeight: 100,
            maintainAspectRatio: true,
            outputFormat: .bmp
        )
        let processedBmp = try MacImageService.processSingleImage(
            item: items[0],
            config: bmpCfg,
            destinationDirectory: tempDir
        )
        #expect(processedBmp.outputWidth == 100)
        #expect(processedBmp.outputHeight == 50)
        #expect(processedBmp.actualOutputBytes == Int64(54 + 100 * 50 * 4))
    }

    @Test("Finder Open-With and Services auto-routing selects matching workspace")
    @MainActor
    func finderIncomingActionsRouteCorrectly() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("finder_test_\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }

        let txtURL = dir.appendingPathComponent("notes.txt")
        try "notes".write(to: txtURL, atomically: true, encoding: .utf8)

        let suiteName = "com.arcimage.finder.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = MacAppState(userDefaults: defaults, initialDirectory: dir)
        state.handleFinderAction(.compress([txtURL]))
        #expect(state.activeWorkspace == .archiveManager)
        #expect(state.archiveMode == .compress)
        #expect(state.showCompressionSheet == true)
        #expect(state.compressionConfig.archiveBaseName == "notes")

        state.handleFinderAction(.autoRoute([dir]))
        #expect(state.activeWorkspace == .files)
        #expect(state.currentDirectory == dir.standardizedFileURL)
    }
}
