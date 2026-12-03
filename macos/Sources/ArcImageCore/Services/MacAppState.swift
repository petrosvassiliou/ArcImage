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

    // MARK: - Shell & Appearance (Light Mode Default)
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
    public var strings: ArcStrings { ArcStrings(language: language) }
    public var showInspector: Bool = true
    public var quickLookURL: URL?
    public var statusMessage: String?
    public var isStatusError: Bool = false
    public var statusRevealURL: URL?

    // MARK: - Files Browser State
    public var volumes: [MacFileService.VolumeRoot] = []
    public var currentDirectory: URL
    public var directoryHistory: [URL] = []
    public var fileEntries: [MacFileEntry] = []
    public var selectedFileIDs: Set<String> = []
    public var fileSearchQuery: String = ""
    public var fileSortOrder: MacSortOrder = .name {
        didSet { reloadCurrentDirectory() }
    }
    public var showHiddenFiles: Bool = false {
        didSet { reloadCurrentDirectory() }
    }
    public var filesGridView: Bool = true

    // MARK: - Archive Manager State
    public var archiveMode: MacArchiveWorkspaceMode = .compress
    public var sourceURLsToCompress: [URL] = []
    public var selectedCompressPaths: Set<String> = []
    public var compressionConfig = MacCompressionConfig()
    public var showCompressionSheet: Bool = false

    public var currentArchiveURL: URL?
    public var archiveEntries: [MacArchiveEntry] = []
    public var selectedArchiveEntryPaths: Set<String> = []
    public var archiveSearchQuery: String = ""
    public var archiveDestinationDirectory: URL
    public var pendingPasswordArchiveURL: URL?
    public var pendingPasswordForExtraction: Bool = false
    public var passwordErrorText: String?
    public var isArchiveBusy: Bool = false

    // MARK: - Image Studio State
    public var imageBatchItems: [MacImageBatchItem] = []
    public var selectedImageIDs: Set<String> = []
    public var imageConfig = MacImageProcessConfig()
    public var imageDestinationDirectory: URL
    public var isImageBatchBusy: Bool = false
    public var imageProgressFraction: Double = 0.0

    public static let appearanceDefaultsKey = "arcimage.macos.appearance"
    public static let languageDefaultsKey = "arcimage.macos.language"

    public init(userDefaults: UserDefaults = .standard, initialDirectory: URL? = nil) {
        self.userDefaults = userDefaults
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

        let downloads = MacQuickLocation.downloads.url
        let pictures = MacQuickLocation.pictures.url
        self.currentDirectory = (initialDirectory ?? downloads).standardizedFileURL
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
            if clean.count == 1, let fmt = MacArchiveFormat.detect(fileName: clean[0].lastPathComponent) {
                _ = fmt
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

    public func prepareCompression(from urls: [URL]) {
        let clean = urls.map(\.standardizedFileURL)
        guard !clean.isEmpty else { return }
        activeWorkspace = .archiveManager
        archiveMode = .compress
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
                self.passwordErrorText = nil
                self.isArchiveBusy = false
                if autoExtractAll {
                    self.extractCurrentArchive(onlySelected: false, password: password)
                }
            } catch MacArchiveError.passwordRequired {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = std
                self.pendingPasswordForExtraction = autoExtractAll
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
                        password: password
                    )
                }.value
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = nil
                self.passwordErrorText = nil
                self.postStatus("Extracted to \(extractedURL.lastPathComponent)", isError: false, revealURL: extractedURL)
                self.reloadCurrentDirectory()
            } catch MacArchiveError.passwordRequired {
                self.isArchiveBusy = false
                self.pendingPasswordArchiveURL = archiveURL
                self.pendingPasswordForExtraction = true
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

            for idx in self.imageBatchItems.indices {
                if let replacement = updatedByID[self.imageBatchItems[idx].id] {
                    self.imageBatchItems[idx] = replacement
                }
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
}
