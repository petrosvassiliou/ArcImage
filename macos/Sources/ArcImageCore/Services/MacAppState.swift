import AppKit
import Foundation
import Observation

public enum FinderIncomingAction: Sendable, Equatable {
    case autoRoute([URL])
    case compress([URL])
    case extract([URL])
    case editImages([URL])
}

@MainActor
@Observable
public final class MacAppState {
    private let userDefaults: UserDefaults

    // MARK: - Shell & Persisted Settings (Light Mode Default)
    public var activeWorkspace: AppWorkspace = .files
    public var appearanceMode: MacAppearanceMode {
        didSet {
            userDefaults.set(appearanceMode.rawValue, forKey: Self.appearanceDefaultsKey)
            applyNSAppearance()
        }
    }
    public var language: MacLanguage {
        didSet {
            userDefaults.set(language.rawValue, forKey: Self.languageDefaultsKey)
        }
    }
    public var defaultStartupLocation: MacQuickLocation {
        didSet {
            userDefaults.set(defaultStartupLocation.rawValue, forKey: Self.startupLocationDefaultsKey)
        }
    }
    public var defaultArchiveFormat: MacArchiveFormat {
        didSet {
            userDefaults.set(defaultArchiveFormat.rawValue, forKey: Self.defaultArchiveFormatKey)
            compressionConfig.format = defaultArchiveFormat
        }
    }
    public var defaultCompressionLevel: MacCompressionLevel {
        didSet {
            userDefaults.set(defaultCompressionLevel.rawValue, forKey: Self.defaultCompressionLevelKey)
            compressionConfig.level = defaultCompressionLevel
        }
    }
    public var revealAfterExtraction: Bool {
        didSet {
            userDefaults.set(revealAfterExtraction, forKey: Self.revealAfterExtractionKey)
        }
    }
    public var defaultImageFormat: MacImageFormat {
        didSet {
            userDefaults.set(defaultImageFormat.rawValue, forKey: Self.defaultImageFormatKey)
            imageConfig.outputFormat = defaultImageFormat
        }
    }
    public var defaultImageQuality: Int {
        didSet {
            let clamped = max(1, min(100, defaultImageQuality))
            userDefaults.set(clamped, forKey: Self.defaultImageQualityKey)
            imageConfig.quality = clamped
        }
    }
    public var defaultResizeMode: MacResizeMode {
        didSet {
            userDefaults.set(defaultResizeMode.rawValue, forKey: Self.defaultResizeModeKey)
            imageConfig.resizeMode = defaultResizeMode
        }
    }
    public var defaultPreserveExif: Bool {
        didSet {
            userDefaults.set(defaultPreserveExif, forKey: Self.defaultPreserveExifKey)
            imageConfig.preserveExif = defaultPreserveExif
        }
    }

    public var strings: ArcStrings { ArcStrings(language: language) }
    public var showInspector: Bool {
        didSet {
            userDefaults.set(showInspector, forKey: Self.showInspectorDefaultsKey)
        }
    }
    public var quickLookURL: URL?
    public var statusMessage: String?
    public var isStatusError: Bool = false
    public var statusRevealURL: URL?

    // MARK: - Files Browser & Editable Sidebar Favorites State
    public var sidebarFavorites: [MacSidebarFavorite] {
        didSet {
            if let encoded = try? JSONEncoder().encode(sidebarFavorites) {
                userDefaults.set(encoded, forKey: Self.sidebarFavoritesDefaultsKey)
            }
        }
    }
    public var enabledFinderQuickActions: Set<FinderQuickActionKind> {
        didSet {
            let raw = enabledFinderQuickActions.map(\.rawValue).sorted()
            userDefaults.set(raw, forKey: Self.finderQuickActionsDefaultsKey)
        }
    }
    public var volumes: [MacFileService.VolumeRoot] = []
    public var currentDirectory: URL
    public var directoryHistory: [URL] = []
    public var fileEntries: [MacFileEntry] = []
    public var selectedFileIDs: Set<String> = [] {
        didSet {
            if quickLookURL != nil, activeWorkspace == .files, let next = selectedFileEntries.first?.url {
                quickLookURL = next
            }
        }
    }
    public var fileSearchQuery: String = ""
    public var fileSortOrder: MacSortOrder {
        didSet {
            userDefaults.set(fileSortOrder.rawValue, forKey: Self.fileSortDefaultsKey)
            reloadCurrentDirectory()
        }
    }
    public var showHiddenFiles: Bool {
        didSet {
            userDefaults.set(showHiddenFiles, forKey: Self.showHiddenDefaultsKey)
            reloadCurrentDirectory()
        }
    }
    public var filesGridView: Bool {
        didSet {
            userDefaults.set(filesGridView, forKey: Self.filesGridViewDefaultsKey)
        }
    }

    // MARK: - Archive Manager State
    public var archiveMode: MacArchiveWorkspaceMode = .compress
    public var sourceURLsToCompress: [URL] = []
    public var selectedCompressPaths: Set<String> = [] {
        didSet {
            if quickLookURL != nil,
               activeWorkspace == .archiveManager,
               archiveMode == .compress,
               let selected = sourceURLsToCompress.first(where: { selectedCompressPaths.contains($0.path) }) {
                quickLookURL = selected
            }
        }
    }
    public var compressionConfig: MacCompressionConfig
    public var showCompressionSheet: Bool = false

    public var currentArchiveURL: URL?
    public var archiveEntries: [MacArchiveEntry] = []
    public var selectedArchiveEntryPaths: Set<String> = [] {
        didSet {
            if quickLookURL != nil,
               activeWorkspace == .archiveManager,
               archiveMode == .explore,
               selectedArchiveEntryPaths != oldValue,
               !selectedArchiveEntryPaths.isEmpty {
                previewArchiveEntry(selectedArchiveEntryPaths.first)
            }
        }
    }
    public var archiveSearchQuery: String = ""
    public var archiveDestinationDirectory: URL
    public var pendingPasswordArchiveURL: URL?
    public var pendingPasswordForExtraction: Bool = false
    public var pendingPasswordQuickLookEntryPath: String?
    public var passwordErrorText: String?
    public var isArchiveBusy: Bool = false
    private var unlockedArchivePassword: String?

    // MARK: - Image Studio State
    public var imageBatchItems: [MacImageBatchItem] = []
    public var selectedImageIDs: Set<String> = [] {
        didSet {
            if quickLookURL != nil,
               activeWorkspace == .imageStudio,
               let item = imageBatchItems.first(where: { selectedImageIDs.contains($0.id) }) {
                quickLookURL = item.actualOutputURL ?? item.url
            }
        }
    }
    public var imageConfig: MacImageProcessConfig
    public var imageDestinationDirectory: URL
    public var isImageBatchBusy: Bool = false
    public var imageProgressFraction: Double = 0.0

    // MARK: - Apple-Compliant Auto-Update State
    public static let autoUpdateCooldownSeconds: TimeInterval = 43_200 // 12 hours
    public var autoCheckUpdates: Bool {
        didSet {
            userDefaults.set(autoCheckUpdates, forKey: Self.autoCheckUpdatesKey)
        }
    }
    public var includeBetaUpdates: Bool {
        didSet {
            userDefaults.set(includeBetaUpdates, forKey: Self.includeBetaUpdatesKey)
        }
    }
    public var updateStatus: MacUpdateStatus = .idle
    public var showUpdateSheet: Bool = false
    public let currentVersionName: String = MacUpdateService.currentAppVersion
    private var hasPerformedStartupUpdateCheck: Bool = false

    // MARK: - Archive Manager & Picture Studio Recents State
    public static let maxRecentArchives = 12
    public static let maxRecentImages = 16
    public var recentArchives: [MacRecentArchiveItem] {
        didSet {
            if let encoded = try? JSONEncoder().encode(recentArchives) {
                userDefaults.set(encoded, forKey: Self.recentArchivesDefaultsKey)
            }
        }
    }
    public var recentImages: [MacRecentImageItem] {
        didSet {
            if let encoded = try? JSONEncoder().encode(recentImages) {
                userDefaults.set(encoded, forKey: Self.recentImagesDefaultsKey)
            }
        }
    }

    // MARK: - UserDefaults Keys
    public static let appearanceDefaultsKey = "arcimage.macos.appearance"
    public static let languageDefaultsKey = "arcimage.macos.language"
    public static let startupLocationDefaultsKey = "arcimage.macos.startupLocation"
    public static let showInspectorDefaultsKey = "arcimage.macos.showInspector"
    public static let filesGridViewDefaultsKey = "arcimage.macos.filesGridView"
    public static let fileSortDefaultsKey = "arcimage.macos.fileSortOrder"
    public static let showHiddenDefaultsKey = "arcimage.macos.showHiddenFiles"
    public static let defaultArchiveFormatKey = "arcimage.macos.defaultArchiveFormat"
    public static let defaultCompressionLevelKey = "arcimage.macos.defaultCompressionLevel"
    public static let revealAfterExtractionKey = "arcimage.macos.revealAfterExtraction"
    public static let defaultImageFormatKey = "arcimage.macos.defaultImageFormat"
    public static let defaultImageQualityKey = "arcimage.macos.defaultImageQuality"
    public static let defaultResizeModeKey = "arcimage.macos.defaultResizeMode"
    public static let defaultPreserveExifKey = "arcimage.macos.defaultPreserveExif"
    public static let sidebarFavoritesDefaultsKey = "arcimage.macos.sidebarFavorites"
    public static let finderQuickActionsDefaultsKey = "arcimage.macos.finderQuickActions"
    public static let autoCheckUpdatesKey = "arcimage.macos.autoCheckUpdates"
    public static let includeBetaUpdatesKey = "arcimage.macos.includeBetaUpdates"
    public static let lastAutoUpdateCheckEpochKey = "arcimage.macos.lastAutoUpdateCheckEpoch"
    public static let recentArchivesDefaultsKey = "arcimage.macos.recentArchives"
    public static let recentImagesDefaultsKey = "arcimage.macos.recentImages"

    public let quickLookCacheDirectory: URL

    public init(
        userDefaults: UserDefaults = .standard,
        initialDirectory: URL? = nil,
        quickLookCacheDirectory: URL? = nil
    ) {
        self.userDefaults = userDefaults
        self.quickLookCacheDirectory = quickLookCacheDirectory
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("arcimage_quicklook_cache", isDirectory: true)

        if let rawAppearance = userDefaults.string(forKey: Self.appearanceDefaultsKey),
           let savedMode = MacAppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = savedMode
        } else {
            // Light mode is the explicit out-of-the-box default on macOS
            self.appearanceMode = .light
        }

        if let rawLang = userDefaults.string(forKey: Self.languageDefaultsKey),
           let savedLang = MacLanguage(rawValue: rawLang) {
            self.language = savedLang
        } else {
            self.language = .en
        }

        let startupLoc = userDefaults.string(forKey: Self.startupLocationDefaultsKey)
            .flatMap(MacQuickLocation.init(rawValue:)) ?? .downloads
        self.defaultStartupLocation = startupLoc

        let savedInspector = userDefaults.object(forKey: Self.showInspectorDefaultsKey) as? Bool ?? true
        self.showInspector = savedInspector

        let savedGrid = userDefaults.object(forKey: Self.filesGridViewDefaultsKey) as? Bool ?? true
        self.filesGridView = savedGrid

        let savedSort = userDefaults.string(forKey: Self.fileSortDefaultsKey)
            .flatMap(MacSortOrder.init(rawValue:)) ?? .name
        self.fileSortOrder = savedSort

        let savedHidden = userDefaults.object(forKey: Self.showHiddenDefaultsKey) as? Bool ?? false
        self.showHiddenFiles = savedHidden

        let savedArcFmt = userDefaults.string(forKey: Self.defaultArchiveFormatKey)
            .flatMap(MacArchiveFormat.init(rawValue:))
            .flatMap { $0.isCompressible ? $0 : nil } ?? .zip
        self.defaultArchiveFormat = savedArcFmt

        let savedArcLvl = userDefaults.string(forKey: Self.defaultCompressionLevelKey)
            .flatMap(MacCompressionLevel.init(rawValue:)) ?? .normal
        self.defaultCompressionLevel = savedArcLvl

        self.revealAfterExtraction = userDefaults.object(forKey: Self.revealAfterExtractionKey) as? Bool ?? false

        let savedImgFmt = userDefaults.string(forKey: Self.defaultImageFormatKey)
            .flatMap(MacImageFormat.init(rawValue:)) ?? .jpeg
        self.defaultImageFormat = savedImgFmt

        let savedQuality = (userDefaults.object(forKey: Self.defaultImageQualityKey) as? Int) ?? 85
        self.defaultImageQuality = max(1, min(100, savedQuality))

        let savedResize = userDefaults.string(forKey: Self.defaultResizeModeKey)
            .flatMap(MacResizeMode.init(rawValue:)) ?? .percent50
        self.defaultResizeMode = savedResize

        let savedExif = userDefaults.object(forKey: Self.defaultPreserveExifKey) as? Bool ?? true
        self.defaultPreserveExif = savedExif

        if let favData = userDefaults.data(forKey: Self.sidebarFavoritesDefaultsKey),
           let decodedFavs = try? JSONDecoder().decode([MacSidebarFavorite].self, from: favData) {
            self.sidebarFavorites = decodedFavs
        } else {
            self.sidebarFavorites = MacQuickLocation.defaultSidebarLocations.map(MacSidebarFavorite.fromQuickLocation)
        }

        if let savedActionStrings = userDefaults.stringArray(forKey: Self.finderQuickActionsDefaultsKey) {
            self.enabledFinderQuickActions = Set(savedActionStrings.compactMap(FinderQuickActionKind.init(rawValue:)))
        } else {
            self.enabledFinderQuickActions = Set(FinderQuickActionKind.allCases)
        }

        self.autoCheckUpdates = userDefaults.object(forKey: Self.autoCheckUpdatesKey) as? Bool ?? true
        let defaultIncludeBeta = MacUpdateService.currentAppVersion.contains("-")
        self.includeBetaUpdates = userDefaults.object(forKey: Self.includeBetaUpdatesKey) as? Bool ?? defaultIncludeBeta

        let fm = FileManager.default
        if let recArcData = userDefaults.data(forKey: Self.recentArchivesDefaultsKey),
           let decodedArc = try? JSONDecoder().decode([MacRecentArchiveItem].self, from: recArcData) {
            self.recentArchives = Array(
                decodedArc.filter { fm.fileExists(atPath: $0.standardizedPath) }
                    .prefix(Self.maxRecentArchives)
            )
        } else {
            self.recentArchives = []
        }

        if let recImgData = userDefaults.data(forKey: Self.recentImagesDefaultsKey),
           let decodedImg = try? JSONDecoder().decode([MacRecentImageItem].self, from: recImgData) {
            self.recentImages = Array(
                decodedImg.filter { fm.fileExists(atPath: $0.standardizedPath) }
                    .prefix(Self.maxRecentImages)
            )
        } else {
            self.recentImages = []
        }

        self.compressionConfig = MacCompressionConfig(
            archiveBaseName: "Archive",
            format: savedArcFmt,
            level: savedArcLvl
        )
        self.imageConfig = MacImageProcessConfig(
            resizeMode: savedResize,
            quality: max(1, min(100, savedQuality)),
            outputFormat: savedImgFmt,
            preserveExif: savedExif
        )

        let downloads = MacQuickLocation.downloads.url
        let pictures = MacQuickLocation.pictures.url
        self.currentDirectory = (initialDirectory ?? startupLoc.url).standardizedFileURL
        self.archiveDestinationDirectory = downloads.standardizedFileURL
        self.imageDestinationDirectory = pictures.standardizedFileURL
        self.volumes = MacFileService.mountedVolumes()

        applyNSAppearance()
        reloadCurrentDirectory()
    }

    public func applyNSAppearance() {
        guard let app = NSApp else { return }
        switch appearanceMode {
        case .light:
            app.appearance = NSAppearance(named: .aqua)
        case .dark:
            app.appearance = NSAppearance(named: .darkAqua)
        case .system:
            app.appearance = nil
        }
    }

    // MARK: - Files Browser Operations

    public var filteredFileEntries: [MacFileEntry] {
        let trimmed = fileSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fileEntries }
        return fileEntries.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }

    public var selectedFileEntries: [MacFileEntry] {
        fileEntries.filter { selectedFileIDs.contains($0.id) }
    }

    public var canNavigateBackDirectory: Bool {
        !directoryHistory.isEmpty
    }

    public var canNavigateUpDirectory: Bool {
        currentDirectory.path != "/"
    }

    public func openDirectory(_ url: URL, recordHistory: Bool = true) {
        let standardized = url.standardizedFileURL
        if recordHistory && standardized != currentDirectory {
            directoryHistory.append(currentDirectory)
            if directoryHistory.count > 24 {
                directoryHistory.removeFirst()
            }
        }
        currentDirectory = standardized
        selectedFileIDs.removeAll()
        reloadCurrentDirectory()
    }

    public func navigateBackDirectory() {
        guard let prev = directoryHistory.popLast() else { return }
        currentDirectory = prev
        selectedFileIDs.removeAll()
        reloadCurrentDirectory()
    }

    public func navigateUpDirectory() {
        guard canNavigateUpDirectory else { return }
        openDirectory(currentDirectory.deletingLastPathComponent())
    }

    public func reloadCurrentDirectory() {
        volumes = MacFileService.mountedVolumes()
        do {
            fileEntries = try MacFileService.listDirectory(
                at: currentDirectory,
                showHidden: showHiddenFiles,
                sortOrder: fileSortOrder
            )
        } catch {
            fileEntries = []
            postStatus(error.localizedDescription, isError: true)
        }
    }

    public func activateFileEntry(_ entry: MacFileEntry) {
        switch entry.kind {
        case .folder:
            openDirectory(entry.url)
        case .archive:
            openArchiveForExploration(entry.url)
        case .image:
            routeImagesToStudio([entry.url])
        case .other:
            MacFileService.openInFinderOrDefaultApp(entry.url)
        }
    }

    public func moveSelectedFilesToTrash() {
        let urls = selectedFileEntries.map(\.url)
        guard !urls.isEmpty else { return }
        do {
            try MacFileService.moveToTrash(urls)
            selectedFileIDs.removeAll()
            reloadCurrentDirectory()
            postStatus("Moved \(urls.count) item(s) to Trash.", isError: false)
        } catch {
            postStatus(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Finder Integration & Routing

    public func handleFinderAction(_ action: FinderIncomingAction) {
        switch action {
        case .compress(let urls):
            guard !urls.isEmpty else { return }
            prepareCompression(from: urls)

        case .extract(let urls):
            guard let first = urls.first else { return }
            openArchiveForExploration(first, autoExtractAll: true)

        case .editImages(let urls):
            routeImagesToStudio(urls)

        case .autoRoute(let urls):
            let clean = urls.map(\.standardizedFileURL)
            guard !clean.isEmpty else { return }
            if clean.count == 1, MacArchiveFormat.detect(fileName: clean[0].lastPathComponent) != nil {
                openArchiveForExploration(clean[0])
            } else if clean.allSatisfy({ MacImageFormat.isSupportedInput(fileName: $0.lastPathComponent) }) {
                routeImagesToStudio(clean)
            } else if clean.count == 1, (try? clean[0].resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                activeWorkspace = .files
                openDirectory(clean[0])
            } else {
                prepareCompression(from: clean)
            }
        }
    }

    // MARK: - Archive Operations

    public var filteredArchiveEntries: [MacArchiveEntry] {
        let q = archiveSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return archiveEntries }
        return archiveEntries.filter { $0.path.localizedCaseInsensitiveContains(q) }
    }

    public var selectedArchiveEntry: MacArchiveEntry? {
        guard let firstPath = selectedArchiveEntryPaths.first else { return nil }
        return archiveEntries.first { $0.path == firstPath }
    }

    public func prepareCompression(from urls: [URL]) {
        let clean = urls.map(\.standardizedFileURL)
        guard !clean.isEmpty else { return }
        activeWorkspace = .archiveManager
        archiveMode = .compress
        compressionConfig.format = defaultArchiveFormat
        compressionConfig.level = defaultCompressionLevel
        addSourcesToCompress(clean)
        if let first = clean.first {
            archiveDestinationDirectory = first.deletingLastPathComponent()
            compressionConfig.archiveBaseName = first.deletingPathExtension().lastPathComponent
        }
        showCompressionSheet = true
    }

    public func addSourcesToCompress(_ urls: [URL]) {
        var existing = Set(sourceURLsToCompress.map(\.path))
        for url in urls.map(\.standardizedFileURL) where !existing.contains(url.path) {
            sourceURLsToCompress.append(url)
            existing.insert(url.path)
        }
    }

    public func openArchiveForExploration(_ url: URL, password: String? = nil, autoExtractAll: Bool = false) {
        let std = url.standardizedFileURL
        if currentArchiveURL != std {
            unlockedArchivePassword = nil
        }
        if let password, !password.isEmpty {
            unlockedArchivePassword = password
        }
        activeWorkspace = .archiveManager
        archiveMode = .explore
        currentArchiveURL = std
        archiveDestinationDirectory = std.deletingLastPathComponent()
        selectedArchiveEntryPaths.removeAll()
        isArchiveBusy = true

        Task {
            do {
                let inspected = try await Task.detached {
                    try MacArchiveService.inspectArchive(at: std, password: password)
                }.value
                self.archiveEntries = inspected
                self.pendingPasswordArchiveURL = nil
                self.pendingPasswordQuickLookEntryPath = nil
                self.passwordErrorText = nil
                self.isArchiveBusy = false
                self.recordRecentArchive(url: std, action: .opened)
                if autoExtractAll {
                    self.extractCurrentArchive(onlySelected: false, password: password)
                }
            } catch MacArchiveError.passwordRequired {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = std
                self.pendingPasswordForExtraction = autoExtractAll
                self.pendingPasswordQuickLookEntryPath = nil
                self.passwordErrorText = nil
            } catch MacArchiveError.invalidPassword {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = std
                self.passwordErrorText = MacArchiveError.invalidPassword.errorDescription
            } catch {
                self.isArchiveBusy = false
                self.archiveEntries = []
                self.postStatus(error.localizedDescription, isError: true)
            }
        }
    }

    public func runCompression() {
        let targets: [URL]
        if !selectedCompressPaths.isEmpty {
            targets = sourceURLsToCompress.filter { selectedCompressPaths.contains($0.path) }
        } else {
            targets = sourceURLsToCompress
        }
        guard !targets.isEmpty else { return }
        let dest = archiveDestinationDirectory
        let cfg = compressionConfig
        showCompressionSheet = false
        isArchiveBusy = true

        Task {
            do {
                let outputURL = try await Task.detached {
                    try MacArchiveService.compressItems(
                        sourceURLs: targets,
                        destinationDirectory: dest,
                        config: cfg
                    )
                }.value
                self.isArchiveBusy = false
                self.recordRecentArchive(url: outputURL, action: .created)
                self.postStatus("Archive created: \(outputURL.lastPathComponent)", isError: false, revealURL: outputURL)
                self.reloadCurrentDirectory()
            } catch {
                self.isArchiveBusy = false
                self.postStatus(error.localizedDescription, isError: true)
            }
        }
    }

    public func extractCurrentArchive(onlySelected: Bool, password: String? = nil) {
        guard let archiveURL = currentArchiveURL else { return }
        let effectivePassword = password ?? unlockedArchivePassword
        let dest = archiveDestinationDirectory
        let selection: Set<String>? = onlySelected && !selectedArchiveEntryPaths.isEmpty ? selectedArchiveEntryPaths : nil
        isArchiveBusy = true

        Task {
            do {
                let extractedURL = try await Task.detached {
                    try MacArchiveService.extractArchive(
                        at: archiveURL,
                        to: dest,
                        selectedPaths: selection,
                        password: effectivePassword
                    )
                }.value
                if let effectivePassword, !effectivePassword.isEmpty {
                    self.unlockedArchivePassword = effectivePassword
                }
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = nil
                self.pendingPasswordQuickLookEntryPath = nil
                self.passwordErrorText = nil
                self.recordRecentArchive(url: archiveURL, action: .extracted)
                self.postStatus("Extracted to \(extractedURL.lastPathComponent)", isError: false, revealURL: extractedURL)
                self.reloadCurrentDirectory()
                if self.revealAfterExtraction {
                    MacFileService.revealInFinder([extractedURL])
                }
            } catch MacArchiveError.passwordRequired {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = archiveURL
                self.pendingPasswordForExtraction = true
                self.pendingPasswordQuickLookEntryPath = nil
                self.passwordErrorText = nil
            } catch MacArchiveError.invalidPassword {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = archiveURL
                self.pendingPasswordForExtraction = true
                self.passwordErrorText = MacArchiveError.invalidPassword.errorDescription
            } catch {
                self.isArchiveBusy = false
                self.postStatus(error.localizedDescription, isError: true)
            }
        }
    }

    public func submitArchivePassword(_ password: String) {
        guard let url = pendingPasswordArchiveURL else { return }
        if let qlPath = pendingPasswordQuickLookEntryPath {
            unlockedArchivePassword = password
            _ = previewArchiveEntry(qlPath, passwordOverride: password)
            return
        }
        if pendingPasswordForExtraction {
            extractCurrentArchive(onlySelected: !selectedArchiveEntryPaths.isEmpty, password: password)
        } else {
            openArchiveForExploration(url, password: password)
        }
    }

    // MARK: - Batch Image Studio Operations

    public func routeImagesToStudio(_ urls: [URL]) {
        activeWorkspace = .imageStudio
        let loaded = MacImageService.loadBatchItems(from: urls)
        var existing = Set(imageBatchItems.map(\.id))
        for item in loaded where !existing.contains(item.id) {
            imageBatchItems.append(item)
            existing.insert(item.id)
        }
        if let first = loaded.first {
            imageDestinationDirectory = first.url.deletingLastPathComponent()
        }
        if !loaded.isEmpty {
            let recentItems = loaded.map { item in
                MacRecentImageItem(
                    url: item.url,
                    name: item.name,
                    width: item.originalWidth,
                    height: item.originalHeight,
                    sizeBytes: item.originalSizeBytes,
                    action: .opened
                )
            }
            recordRecentImages(recentItems)
        }
    }

    public func setExactWidthMaintainingAspect(_ newWidth: Int) {
        let clamped = max(1, min(16384, newWidth))
        imageConfig.exactWidth = clamped
        if imageConfig.maintainAspectRatio, let ref = imageBatchItems.first, ref.originalWidth > 0 {
            let ratio = Double(ref.originalHeight) / Double(ref.originalWidth)
            imageConfig.exactHeight = max(1, Int((Double(clamped) * ratio).rounded()))
        }
    }

    public func setExactHeightMaintainingAspect(_ newHeight: Int) {
        let clamped = max(1, min(16384, newHeight))
        imageConfig.exactHeight = clamped
        if imageConfig.maintainAspectRatio, let ref = imageBatchItems.first, ref.originalHeight > 0 {
            let ratio = Double(ref.originalWidth) / Double(ref.originalHeight)
            imageConfig.exactWidth = max(1, Int((Double(clamped) * ratio).rounded()))
        }
    }

    public func runImageBatch() {
        let activeItems: [MacImageBatchItem]
        if !selectedImageIDs.isEmpty {
            activeItems = imageBatchItems.filter { selectedImageIDs.contains($0.id) }
        } else {
            activeItems = imageBatchItems
        }
        guard !activeItems.isEmpty else { return }

        let cfg = imageConfig
        let dest = imageDestinationDirectory
        isImageBatchBusy = true
        imageProgressFraction = 0.0

        Task {
            var updatedByID: [String: MacImageBatchItem] = [:]
            var totalBytes: Int64 = 0
            var lastOutputURL: URL?

            for (index, item) in activeItems.enumerated() {
                do {
                    let processed = try await Task.detached {
                        try MacImageService.processSingleImage(
                            item: item,
                            config: cfg,
                            destinationDirectory: dest
                        )
                    }.value
                    updatedByID[item.id] = processed
                    totalBytes += processed.actualOutputBytes ?? 0
                    lastOutputURL = processed.actualOutputURL
                } catch {
                    self.isImageBatchBusy = false
                    self.postStatus(error.localizedDescription, isError: true)
                    return
                }
                self.imageProgressFraction = Double(index + 1) / Double(activeItems.count)
            }

            var convertedRecentItems: [MacRecentImageItem] = []
            for idx in self.imageBatchItems.indices {
                if let replacement = updatedByID[self.imageBatchItems[idx].id] {
                    self.imageBatchItems[idx] = replacement
                    if let outURL = replacement.actualOutputURL {
                        let fallbackDims = cfg.targetDimensions(
                            originalWidth: replacement.originalWidth,
                            originalHeight: replacement.originalHeight
                        )
                        convertedRecentItems.append(
                            MacRecentImageItem(
                                url: outURL,
                                width: replacement.outputWidth ?? fallbackDims.0,
                                height: replacement.outputHeight ?? fallbackDims.1,
                                sizeBytes: replacement.actualOutputBytes ?? MacFileService.recursiveFileSize(at: outURL),
                                formatLabel: cfg.outputFormat.displayName,
                                action: .converted
                            )
                        )
                    }
                }
            }
            if !convertedRecentItems.isEmpty {
                self.recordRecentImages(convertedRecentItems)
            }
            self.isImageBatchBusy = false
            self.postStatus(
                "Converted \(updatedByID.count) image(s) • Output: \(MacByteFormatter.format(totalBytes))",
                isError: false,
                revealURL: lastOutputURL
            )
            self.reloadCurrentDirectory()
        }
    }

    public func postStatus(_ message: String, isError: Bool, revealURL: URL? = nil) {
        self.statusMessage = message
        self.isStatusError = isError
        self.statusRevealURL = revealURL
    }

    // MARK: - Spacebar & Inside-Archive Quick Look Support

    /// Candidate URLs in the current workspace so Quick Look supports arrow-key scrubbing once opened.
    public var quickLookCollection: [URL] {
        switch activeWorkspace {
        case .files:
            let urls = filteredFileEntries.map(\.url)
            if let current = quickLookURL, !urls.contains(current) {
                return [current] + urls
            }
            return urls

        case .imageStudio:
            let urls = imageBatchItems.map { $0.actualOutputURL ?? $0.url }
            if let current = quickLookURL, !urls.contains(current) {
                return [current] + urls
            }
            return urls

        case .archiveManager:
            if archiveMode == .compress {
                let urls = sourceURLsToCompress
                if let current = quickLookURL, !urls.contains(current) {
                    return [current] + urls
                }
                return urls
            } else {
                return quickLookURL.map { [$0] } ?? []
            }
        }
    }

    /// Previews a file inside the currently opened compressed archive using Quick Look.
    /// Prompts for the archive password automatically when the entry is encrypted and not yet unlocked.
    @discardableResult
    public func previewArchiveEntry(_ explicitEntryPath: String? = nil, passwordOverride: String? = nil) -> Bool {
        guard let archiveURL = currentArchiveURL else { return false }

        let chosenPath = explicitEntryPath
            ?? selectedArchiveEntryPaths.first
            ?? filteredArchiveEntries.first(where: { !$0.isDirectory })?.path

        guard let chosenPath else {
            quickLookURL = archiveURL
            return true
        }

        // If the selected entry is a folder inside the archive, resolve its first child file if available
        let resolvedEntry: MacArchiveEntry?
        if let exact = archiveEntries.first(where: { $0.path == chosenPath }), !exact.isDirectory {
            resolvedEntry = exact
        } else {
            let prefix = chosenPath.hasSuffix("/") ? chosenPath : chosenPath + "/"
            resolvedEntry = archiveEntries.first(where: { !$0.isDirectory && $0.path.hasPrefix(prefix) })
        }

        guard let targetEntry = resolvedEntry else {
            quickLookURL = archiveURL
            return true
        }

        let effectivePassword = passwordOverride ?? unlockedArchivePassword
        if targetEntry.isEncrypted && (effectivePassword == nil || effectivePassword?.isEmpty == true) {
            pendingPasswordArchiveURL = archiveURL
            pendingPasswordForExtraction = false
            pendingPasswordQuickLookEntryPath = targetEntry.path
            passwordErrorText = nil
            return true
        }

        do {
            let previewURL = try MacArchiveService.extractEntryForQuickLook(
                at: archiveURL,
                entryPath: targetEntry.path,
                password: effectivePassword,
                cacheRoot: quickLookCacheDirectory
            )
            if let effectivePassword, !effectivePassword.isEmpty {
                unlockedArchivePassword = effectivePassword
            }
            pendingPasswordArchiveURL = nil
            pendingPasswordQuickLookEntryPath = nil
            passwordErrorText = nil
            quickLookURL = previewURL
            return true
        } catch MacArchiveError.passwordRequired {
            pendingPasswordArchiveURL = archiveURL
            pendingPasswordForExtraction = false
            pendingPasswordQuickLookEntryPath = targetEntry.path
            passwordErrorText = nil
            return true
        } catch MacArchiveError.invalidPassword {
            pendingPasswordArchiveURL = archiveURL
            pendingPasswordForExtraction = false
            pendingPasswordQuickLookEntryPath = targetEntry.path
            passwordErrorText = MacArchiveError.invalidPassword.errorDescription
            return true
        } catch {
            postStatus(error.localizedDescription, isError: true)
            return false
        }
    }

    /// Toggles Quick Look on Spacebar press or `⌘Y`. Returns `true` if handled.
    @discardableResult
    public func toggleQuickLook() -> Bool {
        if quickLookURL != nil {
            quickLookURL = nil
            return true
        }

        switch activeWorkspace {
        case .files:
            guard let target = selectedFileEntries.first?.url else { return false }
            quickLookURL = target
            return true

        case .imageStudio:
            if let selected = imageBatchItems.first(where: { selectedImageIDs.contains($0.id) }) {
                quickLookURL = selected.actualOutputURL ?? selected.url
                return true
            }
            if let first = imageBatchItems.first {
                quickLookURL = first.actualOutputURL ?? first.url
                return true
            }
            return false

        case .archiveManager:
            if archiveMode == .compress {
                if let selected = sourceURLsToCompress.first(where: { selectedCompressPaths.contains($0.path) }) {
                    quickLookURL = selected
                    return true
                }
                if let first = sourceURLsToCompress.first {
                    quickLookURL = first
                    return true
                }
                return false
            } else {
                return previewArchiveEntry()
            }
        }
    }

    public func quickLookCacheSizeBytes() -> Int64 {
        MacFileService.recursiveFileSize(at: quickLookCacheDirectory)
    }

    public func clearQuickLookCache() {
        try? FileManager.default.removeItem(at: quickLookCacheDirectory)
    }

    // MARK: - Sidebar Favorites Editing & Drag-and-Drop

    public func isFavorite(_ url: URL) -> Bool {
        let stdPath = url.standardizedFileURL.path
        return sidebarFavorites.contains { $0.standardizedPath == stdPath }
    }

    @discardableResult
    public func addFavoriteFolder(
        _ url: URL,
        at insertionIndex: Int? = nil,
        customTitle: String? = nil,
        customSymbol: String? = nil
    ) -> Bool {
        let std = url.standardizedFileURL
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: std.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }

        if let existingIdx = sidebarFavorites.firstIndex(where: { $0.standardizedPath == std.path }) {
            if let insertionIndex {
                moveSidebarFavorites(fromOffsets: IndexSet(integer: existingIdx), toOffset: insertionIndex)
            }
            return true
        }

        let fav = MacSidebarFavorite.fromFolderURL(std, customTitle: customTitle, customSymbol: customSymbol)
        if let insertionIndex {
            let clamped = max(0, min(sidebarFavorites.count, insertionIndex))
            sidebarFavorites.insert(fav, at: clamped)
        } else {
            sidebarFavorites.append(fav)
        }
        return true
    }

    public func removeFavorite(id: String) {
        sidebarFavorites.removeAll { $0.id == id }
    }

    public func renameFavorite(id: String, newTitle: String?, newSymbol: String? = nil) {
        guard let idx = sidebarFavorites.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = newTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        sidebarFavorites[idx].customTitle = (trimmed?.isEmpty == true) ? nil : trimmed
        if let newSymbol {
            sidebarFavorites[idx].customSymbol = newSymbol.isEmpty ? nil : newSymbol
        }
    }

    public func moveSidebarFavorites(fromOffsets source: IndexSet, toOffset destination: Int) {
        var updated = sidebarFavorites
        let moving = source.map { updated[$0] }
        for idx in source.sorted(by: >) {
            updated.remove(at: idx)
        }
        let adjustedDest = destination - source.filter { $0 < destination }.count
        let clampedDest = max(0, min(updated.count, adjustedDest))
        updated.insert(contentsOf: moving, at: clampedDest)
        sidebarFavorites = updated
    }

    public func moveFavoriteStep(id: String, delta: Int) {
        guard let idx = sidebarFavorites.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + delta
        guard target >= 0 && target < sidebarFavorites.count else { return }
        var updated = sidebarFavorites
        let item = updated.remove(at: idx)
        updated.insert(item, at: target)
        sidebarFavorites = updated
    }

    public func isBuiltInLocationPinned(_ location: MacQuickLocation) -> Bool {
        let path = location.url.standardizedFileURL.path
        return sidebarFavorites.contains { $0.standardizedPath == path }
    }

    public func setBuiltInLocationPinned(_ location: MacQuickLocation, pinned: Bool) {
        let path = location.url.standardizedFileURL.path
        if pinned {
            if !isBuiltInLocationPinned(location) {
                sidebarFavorites.append(MacSidebarFavorite.fromQuickLocation(location))
            }
        } else {
            sidebarFavorites.removeAll { $0.standardizedPath == path }
        }
    }

    public func resetDefaultFavorites() {
        sidebarFavorites = MacQuickLocation.defaultSidebarLocations.map(MacSidebarFavorite.fromQuickLocation)
    }

    /// Handles dropping URLs onto the Favorites section or onto a specific Favorite row:
    /// - Directories are pinned into Favorites (or reordered if already in Favorites).
    /// - Files dropped onto a specific `targetFavorite` folder are copied safely into that folder.
    @discardableResult
    public func handleURLDropOnFavorites(
        _ urls: [URL],
        at insertionIndex: Int? = nil,
        onto targetFavorite: MacSidebarFavorite? = nil
    ) -> Bool {
        let clean = urls.map(\.standardizedFileURL)
        guard !clean.isEmpty else { return false }

        let fm = FileManager.default
        var directories: [URL] = []
        var regularFiles: [URL] = []

        for url in clean {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir) {
                if isDir.boolValue {
                    directories.append(url)
                } else {
                    regularFiles.append(url)
                }
            }
        }

        var handled = false
        var nextIndex = insertionIndex
        for dir in directories {
            if addFavoriteFolder(dir, at: nextIndex) {
                handled = true
                if let currentIdx = nextIndex {
                    nextIndex = currentIdx + 1
                }
            }
        }

        if !regularFiles.isEmpty, let targetFavorite {
            do {
                let copied = try MacFileService.copyItems(regularFiles, into: targetFavorite.url)
                if !copied.isEmpty {
                    postStatus(
                        "Copied \(copied.count) file(s) to \(targetFavorite.displayTitle(using: strings))",
                        isError: false,
                        revealURL: copied.first
                    )
                    if currentDirectory == targetFavorite.url {
                        reloadCurrentDirectory()
                    }
                    handled = true
                }
            } catch {
                postStatus(error.localizedDescription, isError: true)
            }
        }

        return handled
    }

    // MARK: - Finder Right-Click Quick Actions Sync

    public func setFinderQuickActionEnabled(_ kind: FinderQuickActionKind, enabled: Bool, servicesDirectory: URL? = nil) {
        if enabled {
            enabledFinderQuickActions.insert(kind)
        } else {
            enabledFinderQuickActions.remove(kind)
        }
        syncFinderQuickActions(servicesDirectory: servicesDirectory)
    }

    public func syncFinderQuickActions(servicesDirectory: URL? = nil) {
        do {
            try FinderQuickActionsManager.syncQuickActions(
                enabled: enabledFinderQuickActions,
                servicesDirectory: servicesDirectory ?? FinderQuickActionsManager.defaultServicesDirectory
            )
        } catch {
            postStatus(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Apple-Compliant Automatic & Manual Update Checks

    public func performStartupUpdateCheckIfEnabled(nowEpoch: TimeInterval = Date().timeIntervalSince1970) {
        guard !hasPerformedStartupUpdateCheck else { return }
        hasPerformedStartupUpdateCheck = true
        guard autoCheckUpdates else { return }

        if MacUpdateService.isMacAppStoreBuild() {
            updateStatus = .managedByMacAppStore(currentVersion: currentVersionName)
            return
        }

        let lastCheck = userDefaults.double(forKey: Self.lastAutoUpdateCheckEpochKey)
        guard (nowEpoch - lastCheck) >= Self.autoUpdateCooldownSeconds else { return }
        userDefaults.set(nowEpoch, forKey: Self.lastAutoUpdateCheckEpochKey)

        let includeBeta = includeBetaUpdates
        let currentVer = currentVersionName
        Task {
            let result = await MacUpdateService.checkForUpdates(
                currentVersion: currentVer,
                includeBeta: includeBeta
            )
            self.updateStatus = result
            if case .updateAvailable = result {
                self.showUpdateSheet = true
            }
        }
    }

    public func checkForUpdatesManually() {
        updateStatus = .checking
        userDefaults.set(Date().timeIntervalSince1970, forKey: Self.lastAutoUpdateCheckEpochKey)
        let includeBeta = includeBetaUpdates
        let currentVer = currentVersionName
        Task {
            let result = await MacUpdateService.checkForUpdates(
                currentVersion: currentVer,
                includeBeta: includeBeta
            )
            self.updateStatus = result
        }
    }

    // MARK: - Archive Manager & Picture Studio Recents Management

    public func recordRecentArchive(url: URL, action: MacRecentArchiveAction) {
        let std = url.standardizedFileURL
        guard FileManager.default.fileExists(atPath: std.path) else { return }
        let size = MacFileService.recursiveFileSize(at: std)
        let entry = MacRecentArchiveItem(url: std, sizeBytes: size, action: action)
        var updated = recentArchives.filter { $0.standardizedPath != entry.standardizedPath }
        updated.insert(entry, at: 0)
        if updated.count > Self.maxRecentArchives {
            updated = Array(updated.prefix(Self.maxRecentArchives))
        }
        recentArchives = updated
    }

    public func removeRecentArchive(id: String) {
        recentArchives.removeAll { $0.id == id }
    }

    public func clearRecentArchives() {
        recentArchives.removeAll()
    }

    public func pruneMissingRecents() {
        let fm = FileManager.default
        let validArchives = recentArchives.filter { fm.fileExists(atPath: $0.standardizedPath) }
        if validArchives.count != recentArchives.count {
            recentArchives = validArchives
        }
        let validImages = recentImages.filter { fm.fileExists(atPath: $0.standardizedPath) }
        if validImages.count != recentImages.count {
            recentImages = validImages
        }
    }

    public func recordRecentImages(_ items: [MacRecentImageItem]) {
        guard !items.isEmpty else { return }
        let fm = FileManager.default
        var updated = recentImages
        for item in items.reversed() where fm.fileExists(atPath: item.standardizedPath) {
            updated.removeAll { $0.standardizedPath == item.standardizedPath }
            updated.insert(item, at: 0)
        }
        if updated.count > Self.maxRecentImages {
            updated = Array(updated.prefix(Self.maxRecentImages))
        }
        recentImages = updated
    }

    public func recordRecentImageURLs(_ urls: [URL], action: MacRecentImageAction) {
        let batch = MacImageService.loadBatchItems(from: urls)
        let items = batch.map { loaded in
            MacRecentImageItem(
                url: loaded.url,
                name: loaded.name,
                width: loaded.originalWidth,
                height: loaded.originalHeight,
                sizeBytes: loaded.originalSizeBytes,
                action: action
            )
        }
        recordRecentImages(items)
    }

    public func removeRecentImage(id: String) {
        recentImages.removeAll { $0.id == id }
    }

    public func clearRecentImages() {
        recentImages.removeAll()
    }

    public func loadAllRecentImagesIntoBatch() {
        pruneMissingRecents()
        let urls = recentImages.map(\.url)
        guard !urls.isEmpty else { return }
        routeImagesToStudio(urls)
    }
}
