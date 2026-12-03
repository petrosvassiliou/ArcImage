import AppKit
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import ArcImageCore

@Suite("ArcImage macOS Core, Quick Look, Favorites, Settings & Finder Integration Tests")
struct ArcImageCoreTests {

    @Test("Default macOS appearance is Light Mode out of the box and persists Settings preferences")
    @MainActor
    func defaultAppearanceAndSettingsPersist() {
        let suiteName = "com.arcimage.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = MacAppState(userDefaults: defaults)
        #expect(state.appearanceMode == .light)
        #expect(state.appearanceMode.colorScheme == .light)
        #expect(state.defaultArchiveFormat == .zip)
        #expect(state.defaultImageFormat == .jpeg)

        state.appearanceMode = .dark
        state.defaultArchiveFormat = .tarGz
        state.defaultCompressionLevel = .maximum
        state.defaultImageFormat = .png
        state.defaultImageQuality = 92
        state.revealAfterExtraction = true

        let reloaded = MacAppState(userDefaults: defaults)
        #expect(reloaded.appearanceMode == .dark)
        #expect(reloaded.defaultArchiveFormat == .tarGz)
        #expect(reloaded.compressionConfig.format == .tarGz)
        #expect(reloaded.defaultCompressionLevel == .maximum)
        #expect(reloaded.defaultImageFormat == .png)
        #expect(reloaded.imageConfig.outputFormat == .png)
        #expect(reloaded.defaultImageQuality == 92)
        #expect(reloaded.revealAfterExtraction == true)
    }

    @Test("All 6 supported languages resolve localized workspace, Finder, and extended location strings")
    func sixLanguagesResolveCleanly() {
        for lang in MacLanguage.allCases {
            let l10n = ArcStrings(language: lang)
            #expect(!l10n.appSubtitle.isEmpty)
            #expect(!l10n.workspaceTitle(.files).isEmpty)
            #expect(!l10n.workspaceTitle(.archiveManager).isEmpty)
            #expect(!l10n.workspaceTitle(.imageStudio).isEmpty)
            #expect(!l10n.revealInFinder.isEmpty)
            for loc in MacQuickLocation.allCases {
                #expect(!l10n.quickLocationTitle(loc).isEmpty)
            }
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

    @Test("Spacebar Quick Look toggles files AND previews entries inside standard and encrypted archives")
    @MainActor
    func spacebarQuickLookAndInsideArchivePreview() throws {
        let fm = FileManager.default
        let workDir = fm.temporaryDirectory.appendingPathComponent("ql_test_\(UUID().uuidString)")
        let srcDir = workDir.appendingPathComponent("src")
        let outDir = workDir.appendingPathComponent("out")
        let qlCache = workDir.appendingPathComponent("ql_cache")
        try fm.createDirectory(at: srcDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: workDir) }

        let fileA = srcDir.appendingPathComponent("alpha.txt")
        let fileB = srcDir.appendingPathComponent("bravo [2026].txt")
        try "Alpha preview".write(to: fileA, atomically: true, encoding: .utf8)
        try "Bravo preview".write(to: fileB, atomically: true, encoding: .utf8)

        let suiteName = "com.arcimage.ql.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = MacAppState(userDefaults: defaults, initialDirectory: srcDir, quickLookCacheDirectory: qlCache)

        // 1. Spacebar in Files Browser opens Quick Look on selected file, updates on selection change, and closes on 2nd Spacebar
        state.selectedFileIDs = [fileA.standardizedFileURL.path]
        #expect(state.toggleQuickLook() == true)
        #expect(state.quickLookURL == fileA.standardizedFileURL)

        state.selectedFileIDs = [fileB.standardizedFileURL.path]
        #expect(state.quickLookURL == fileB.standardizedFileURL)

        #expect(state.toggleQuickLook() == true)
        #expect(state.quickLookURL == nil)

        // 2. Quick Look inside unencrypted .zip (including bracket glob characters in entry filename)
        let zipURL = try MacArchiveService.compressItems(
            sourceURLs: [fileA, fileB],
            destinationDirectory: outDir,
            config: MacCompressionConfig(archiveBaseName: "docs", format: .zip)
        )
        state.activeWorkspace = .archiveManager
        state.archiveMode = .explore
        state.currentArchiveURL = zipURL
        state.archiveEntries = try MacArchiveService.inspectArchive(at: zipURL)
        state.selectedArchiveEntryPaths = ["bravo [2026].txt"]

        #expect(state.toggleQuickLook() == true)
        let previewURL = try #require(state.quickLookURL)
        #expect(previewURL.lastPathComponent == "bravo [2026].txt")
        #expect(try String(contentsOf: previewURL, encoding: .utf8) == "Bravo preview")
        #expect(state.quickLookCacheSizeBytes() > 0)

        //Dismiss & clear cache
        _ = state.toggleQuickLook()
        #expect(state.quickLookURL == nil)
        state.clearQuickLookCache()
        #expect(state.quickLookCacheSizeBytes() == 0)

        // 3. Quick Look inside password-protected .zip prompts password, then previews on unlock
        let encZipURL = try MacArchiveService.compressItems(
            sourceURLs: [fileA],
            destinationDirectory: outDir,
            config: MacCompressionConfig(archiveBaseName: "vault", format: .zip, password: "pw123")
        )
        state.currentArchiveURL = encZipURL
        state.archiveEntries = try MacArchiveService.inspectArchive(at: encZipURL)
        state.selectedArchiveEntryPaths = ["alpha.txt"]

        #expect(state.previewArchiveEntry("alpha.txt") == true)
        #expect(state.pendingPasswordArchiveURL == encZipURL.standardizedFileURL)
        #expect(state.quickLookURL == nil)

        state.submitArchivePassword("pw123")
        let unlockedPreview = try #require(state.quickLookURL)
        #expect(try String(contentsOf: unlockedPreview, encoding: .utf8) == "Alpha preview")
    }

    @Test("Sidebar Favorites support adding, renaming, reordering, and Drag & Drop of folders and files")
    @MainActor
    func editableAndDragDropSidebarFavorites() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("fav_test_\(UUID().uuidString)")
        let customFolderA = tempRoot.appendingPathComponent("Projects")
        let customFolderB = tempRoot.appendingPathComponent("ClientAssets")
        let looseFile = tempRoot.appendingPathComponent("brief.txt")
        try fm.createDirectory(at: customFolderA, withIntermediateDirectories: true)
        try fm.createDirectory(at: customFolderB, withIntermediateDirectories: true)
        try "Project brief".write(to: looseFile, atomically: true, encoding: .utf8)
        defer { try? fm.removeItem(at: tempRoot) }

        let suiteName = "com.arcimage.favs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = MacAppState(userDefaults: defaults, initialDirectory: tempRoot)
        let initialCount = state.sidebarFavorites.count
        #expect(initialCount == MacQuickLocation.defaultSidebarLocations.count)

        // Drop two folders onto Favorites -> inserts both into Favorites
        #expect(state.handleURLDropOnFavorites([customFolderA, customFolderB], at: 1) == true)
        #expect(state.sidebarFavorites.count == initialCount + 2)
        #expect(state.sidebarFavorites[1].standardizedPath == customFolderA.standardizedFileURL.path)
        #expect(state.sidebarFavorites[2].standardizedPath == customFolderB.standardizedFileURL.path)

        // Rename & customize icon
        state.renameFavorite(id: customFolderA.standardizedFileURL.path, newTitle: "Work Projects", newSymbol: "briefcase")
        #expect(state.sidebarFavorites[1].displayTitle(using: state.strings) == "Work Projects")
        #expect(state.sidebarFavorites[1].symbolName == "briefcase")

        // Drag-reorder Favorite to top
        state.moveSidebarFavorites(fromOffsets: IndexSet(integer: 1), toOffset: 0)
        #expect(state.sidebarFavorites[0].standardizedPath == customFolderA.standardizedFileURL.path)

        // Drop a file onto the Favorite folder -> copies file safely into that folder
        let targetFav = state.sidebarFavorites[0]
        #expect(state.handleURLDropOnFavorites([looseFile], onto: targetFav) == true)
        #expect(fm.fileExists(atPath: customFolderA.appendingPathComponent("brief.txt").path))

        // Persistence across reload
        let reloaded = MacAppState(userDefaults: defaults, initialDirectory: tempRoot)
        #expect(reloaded.sidebarFavorites.first?.displayTitle(using: reloaded.strings) == "Work Projects")
    }

    @Test("Finder Right-Click Quick Actions install valid workflow bundles and execute 1-click image conversions")
    func finderQuickActionsWorkflowAndHeadlessImageConversion() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("finder_qa_\(UUID().uuidString)")
        let servicesDir = tempDir.appendingPathComponent("Services")
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        // 1. Sync Finder Quick Actions into isolated Services folder and validate plist schema
        let subset: Set<FinderQuickActionKind> = [.convertToJPG, .convertToPNG, .resize50Percent, .stripExif]
        try FinderQuickActionsManager.syncQuickActions(
            enabled: subset,
            executablePath: "/Applications/ArcImage.app/Contents/MacOS/ArcImage",
            servicesDirectory: servicesDir
        )
        let installed = FinderQuickActionsManager.installedActions(in: servicesDir)
        #expect(installed == subset)

        // 2. Create synthetic 300x200 PNG and run headless 1-click JPG + 50% resize conversions
        let srcPNG = tempDir.appendingPathComponent("photo.png")
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(
            data: nil,
            width: 300,
            height: 200,
            bitsPerComponent: 8,
            bytesPerRow: 300 * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.setFillColor(CGColor(srgbRed: 0.9, green: 0.3, blue: 0.2, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        let cgImg = ctx.makeImage()!
        let data = NSMutableData()
        let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, cgImg, nil)
        CGImageDestinationFinalize(dest)
        try (data as Data).write(to: srcPNG)

        let jpgOut = FinderQuickActionsManager.performQuickImageOperation(mode: "jpg", urls: [srcPNG], revealInFinder: false)
        #expect(jpgOut.count == 1)
        #expect(jpgOut[0].pathExtension == "jpg")

        let resizedOut = FinderQuickActionsManager.performQuickImageOperation(mode: "resize50", urls: [srcPNG], revealInFinder: false)
        #expect(resizedOut.count == 1)
        let reloadedItems = MacImageService.loadBatchItems(from: resizedOut)
        #expect(reloadedItems.first?.originalWidth == 150)
        #expect(reloadedItems.first?.originalHeight == 100)
    }
}
