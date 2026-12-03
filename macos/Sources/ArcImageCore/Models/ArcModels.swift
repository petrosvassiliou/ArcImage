import Foundation
import SwiftUI

// MARK: - Navigation & Appearance (Light Mode Default)

public enum AppWorkspace: String, CaseIterable, Identifiable, Sendable {
    case files
    case archiveManager
    case imageStudio

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .files: return "folder"
        case .archiveManager: return "doc.zipper"
        case .imageStudio: return "photo.on.rectangle.angled"
        }
    }
}

/// macOS Appearance Preference — defaults to `.light` per ArcImage design specification,
/// with full user switching between Light, Dark, and System appearance.
public enum MacAppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case light
    case dark
    case system

    public var id: String { rawValue }

    public var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    public var symbolName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }
}

public enum MacLanguage: String, CaseIterable, Identifiable, Sendable {
    case en
    case de
    case it
    case fr
    case es
    case el

    public var id: String { rawValue }

    public var nativeName: String {
        switch self {
        case .en: return "English"
        case .de: return "Deutsch"
        case .it: return "Italiano"
        case .fr: return "Français"
        case .es: return "Español"
        case .el: return "Ελληνικά"
        }
    }

    public var flagEmoji: String {
        switch self {
        case .en: return "🇬🇧"
        case .de: return "🇩🇪"
        case .it: return "🇮🇹"
        case .fr: return "🇫🇷"
        case .es: return "🇪🇸"
        case .el: return "🇬🇷"
        }
    }
}

// MARK: - Files Browser Models

public enum MacFileKind: String, Sendable, Equatable {
    case folder
    case archive
    case image
    case other

    public var symbolName: String {
        switch self {
        case .folder: return "folder.fill"
        case .archive: return "doc.zipper"
        case .image: return "photo.fill"
        case .other: return "doc.fill"
        }
    }

    public static func classify(url: URL, isDirectory: Bool) -> MacFileKind {
        if isDirectory { return .folder }
        let name = url.lastPathComponent
        if MacArchiveFormat.detect(fileName: name) != nil { return .archive }
        if MacImageFormat.isSupportedInput(fileName: name) { return .image }
        return .other
    }
}

public enum MacSortOrder: String, CaseIterable, Identifiable, Sendable {
    case name
    case date
    case size
    case kind

    public var id: String { rawValue }
}

public enum MacQuickLocation: String, CaseIterable, Identifiable, Codable, Sendable {
    case home
    case desktop
    case downloads
    case documents
    case pictures
    case movies
    case music
    case applications
    case developer

    public var id: String { rawValue }

    public static let defaultSidebarLocations: [MacQuickLocation] = [
        .home, .desktop, .downloads, .documents, .pictures
    ]

    public var symbolName: String {
        switch self {
        case .home: return "house"
        case .desktop: return "menubar.dock.rectangle"
        case .downloads: return "arrow.down.circle"
        case .documents: return "doc.text"
        case .pictures: return "photo.on.rectangle"
        case .movies: return "film"
        case .music: return "music.note"
        case .applications: return "app.badge"
        case .developer: return "hammer"
        }
    }

    public var url: URL {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        switch self {
        case .home: return home
        case .desktop: return fm.urls(for: .desktopDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Desktop")
        case .downloads: return fm.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Downloads")
        case .documents: return fm.urls(for: .documentDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Documents")
        case .pictures: return fm.urls(for: .picturesDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Pictures")
        case .movies: return fm.urls(for: .moviesDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Movies")
        case .music: return fm.urls(for: .musicDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Music")
        case .applications: return URL(fileURLWithPath: "/Applications")
        case .developer: return home.appendingPathComponent("Developer")
        }
    }

    public static func matching(url: URL) -> MacQuickLocation? {
        let std = url.standardizedFileURL.path
        return allCases.first { $0.url.standardizedFileURL.path == std }
    }
}

/// Editable, reorderable Sidebar Favorite item supporting built-in macOS folders and custom user directories.
public struct MacSidebarFavorite: Identifiable, Codable, Hashable, Sendable {
    public var id: String { standardizedPath }
    public var standardizedPath: String
    public var customTitle: String?
    public var customSymbol: String?
    public var quickLocation: MacQuickLocation?

    public init(
        standardizedPath: String,
        customTitle: String? = nil,
        customSymbol: String? = nil,
        quickLocation: MacQuickLocation? = nil
    ) {
        self.standardizedPath = URL(fileURLWithPath: standardizedPath).standardizedFileURL.path
        self.customTitle = customTitle
        self.customSymbol = customSymbol
        self.quickLocation = quickLocation
    }

    public var url: URL {
        URL(fileURLWithPath: standardizedPath).standardizedFileURL
    }

    public var symbolName: String {
        if let customSymbol, !customSymbol.isEmpty {
            return customSymbol
        }
        if let quickLocation {
            return quickLocation.symbolName
        }
        return "folder"
    }

    public func displayTitle(using strings: ArcStrings) -> String {
        if let customTitle, !customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return customTitle
        }
        if let quickLocation {
            return strings.quickLocationTitle(quickLocation)
        }
        let last = url.lastPathComponent
        return last.isEmpty ? standardizedPath : last
    }

    public static func fromQuickLocation(_ location: MacQuickLocation) -> MacSidebarFavorite {
        MacSidebarFavorite(
            standardizedPath: location.url.standardizedFileURL.path,
            quickLocation: location
        )
    }

    public static func fromFolderURL(_ url: URL, customTitle: String? = nil, customSymbol: String? = nil) -> MacSidebarFavorite {
        let std = url.standardizedFileURL
        return MacSidebarFavorite(
            standardizedPath: std.path,
            customTitle: customTitle,
            customSymbol: customSymbol,
            quickLocation: MacQuickLocation.matching(url: std)
        )
    }
}

public struct MacFileEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let sizeBytes: Int64
    public let childCount: Int
    public let modifiedDate: Date
    public let kind: MacFileKind

    public init(
        url: URL,
        name: String,
        isDirectory: Bool,
        sizeBytes: Int64,
        childCount: Int,
        modifiedDate: Date,
        kind: MacFileKind
    ) {
        self.id = url.standardizedFileURL.path
        self.url = url.standardizedFileURL
        self.name = name
        self.isDirectory = isDirectory
        self.sizeBytes = sizeBytes
        self.childCount = childCount
        self.modifiedDate = modifiedDate
        self.kind = kind
    }
}

// MARK: - Archive Models

public enum MacArchiveWorkspaceMode: String, CaseIterable, Identifiable, Sendable {
    case compress
    case explore

    public var id: String { rawValue }
}

public enum MacArchiveFormat: String, CaseIterable, Identifiable, Sendable {
    case zip = "zip"
    case sevenZ = "7z"
    case tar = "tar"
    case tarGz = "tar.gz"
    case tarBz2 = "tar.bz2"
    case tarXz = "tar.xz"
    case gz = "gz"
    case bz2 = "bz2"
    case xz = "xz"
    case rar = "rar"

    public var id: String { rawValue }

    public var fileExtension: String { rawValue }

    public var displayName: String {
        switch self {
        case .zip: return "ZIP (.zip)"
        case .sevenZ: return "7-Zip (.7z)"
        case .tar: return "TAR (.tar)"
        case .tarGz: return "TAR.GZ (.tar.gz)"
        case .tarBz2: return "TAR.BZ2 (.tar.bz2)"
        case .tarXz: return "TAR.XZ (.tar.xz)"
        case .gz: return "GZip (.gz)"
        case .bz2: return "BZip2 (.bz2)"
        case .xz: return "XZ (.xz)"
        case .rar: return "RAR (.rar)"
        }
    }

    public var isCompressible: Bool {
        self != .rar
    }

    public var isSingleStream: Bool {
        self == .gz || self == .bz2 || self == .xz
    }

    public var supportsPasswordEncryption: Bool {
        self == .zip
    }

    public static var compressibleFormats: [MacArchiveFormat] {
        allCases.filter(\.isCompressible)
    }

    public static func detect(fileName: String) -> MacArchiveFormat? {
        let lower = fileName.lowercased()
        if lower.hasSuffix(".tar.gz") || lower.hasSuffix(".tgz") { return .tarGz }
        if lower.hasSuffix(".tar.bz2") || lower.hasSuffix(".tbz2") || lower.hasSuffix(".tbz") { return .tarBz2 }
        if lower.hasSuffix(".tar.xz") || lower.hasSuffix(".txz") { return .tarXz }
        if lower.hasSuffix(".zip") || lower.hasSuffix(".cbz") || lower.hasSuffix(".jar") { return .zip }
        if lower.hasSuffix(".7z") { return .sevenZ }
        if lower.hasSuffix(".rar") || lower.hasSuffix(".cbr") { return .rar }
        if lower.hasSuffix(".tar") { return .tar }
        if lower.hasSuffix(".gz") { return .gz }
        if lower.hasSuffix(".bz2") { return .bz2 }
        if lower.hasSuffix(".xz") { return .xz }
        return nil
    }
}

public enum MacCompressionLevel: String, CaseIterable, Identifiable, Sendable {
    case store
    case fast
    case normal
    case maximum

    public var id: String { rawValue }

    public var zipFlag: String {
        switch self {
        case .store: return "-0"
        case .fast: return "-1"
        case .normal: return "-6"
        case .maximum: return "-9"
        }
    }
}

public struct MacCompressionConfig: Equatable, Sendable {
    public var archiveBaseName: String
    public var format: MacArchiveFormat
    public var level: MacCompressionLevel
    public var password: String

    public init(
        archiveBaseName: String = "Archive",
        format: MacArchiveFormat = .zip,
        level: MacCompressionLevel = .normal,
        password: String = ""
    ) {
        self.archiveBaseName = archiveBaseName
        self.format = format
        self.level = level
        self.password = password
    }
}

public struct MacArchiveEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let path: String
    public let name: String
    public let isDirectory: Bool
    public let uncompressedSize: Int64
    public let compressedSize: Int64
    public let isEncrypted: Bool
    public let modifiedDate: Date?

    public init(
        path: String,
        name: String,
        isDirectory: Bool,
        uncompressedSize: Int64,
        compressedSize: Int64,
        isEncrypted: Bool,
        modifiedDate: Date? = nil
    ) {
        self.id = path
        self.path = path
        self.name = name
        self.isDirectory = isDirectory
        self.uncompressedSize = uncompressedSize
        self.compressedSize = compressedSize
        self.isEncrypted = isEncrypted
        self.modifiedDate = modifiedDate
    }
}

public enum MacArchiveError: LocalizedError, Equatable, Sendable {
    case passwordRequired(archiveName: String)
    case invalidPassword
    case singleFileOnlyFormat(MacArchiveFormat)
    case zipSlipDetected(entryPath: String)
    case commandFailed(String)
    case unsupportedArchive(String)

    public var errorDescription: String? {
        switch self {
        case .passwordRequired(let name):
            return "Password required to unlock \(name)."
        case .invalidPassword:
            return "Incorrect password or unsupported encrypted header."
        case .singleFileOnlyFormat(let fmt):
            return ".\(fmt.fileExtension) compresses a single file. Choose .tar.\(fmt.fileExtension) or .zip for multiple items or folders."
        case .zipSlipDetected(let path):
            return "Blocked unsafe archive entry path: \(path)"
        case .commandFailed(let msg):
            return msg
        case .unsupportedArchive(let name):
            return "Unsupported archive format: \(name)"
        }
    }
}

// MARK: - Batch Image Studio Models

public enum MacResizeMode: String, CaseIterable, Identifiable, Sendable {
    case percent25
    case percent50
    case percent75
    case customPercent
    case exactPixels

    public var id: String { rawValue }
}

public enum MacImageFormat: String, CaseIterable, Identifiable, Sendable {
    case jpeg
    case png
    case heic
    case webp
    case gif
    case bmp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .jpeg: return "JPG"
        case .png: return "PNG"
        case .heic: return "HEIC"
        case .webp: return "TIFF / WebP"
        case .gif: return "GIF"
        case .bmp: return "BMP"
        }
    }

    public var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png: return "png"
        case .heic: return "heic"
        case .webp: return "webp"
        case .gif: return "gif"
        case .bmp: return "bmp"
        }
    }

    public var supportsLossyQuality: Bool {
        switch self {
        case .jpeg, .heic, .webp: return true
        case .png, .gif, .bmp: return false
        }
    }

    public var supportsExif: Bool {
        switch self {
        case .jpeg, .png, .heic, .webp: return true
        case .gif, .bmp: return false
        }
    }

    public static func isSupportedInput(fileName: String) -> Bool {
        let ext = (fileName as NSString).pathExtension.lowercased()
        return ["jpg", "jpeg", "png", "webp", "gif", "bmp", "heic", "heif", "tif", "tiff"].contains(ext)
    }
}

public struct MacImageProcessConfig: Equatable, Sendable {
    public var resizeMode: MacResizeMode
    public var customPercentage: Int
    public var exactWidth: Int
    public var exactHeight: Int
    public var maintainAspectRatio: Bool
    public var quality: Int
    public var outputFormat: MacImageFormat
    public var preserveExif: Bool

    public init(
        resizeMode: MacResizeMode = .percent50,
        customPercentage: Int = 80,
        exactWidth: Int = 1920,
        exactHeight: Int = 1080,
        maintainAspectRatio: Bool = true,
        quality: Int = 85,
        outputFormat: MacImageFormat = .jpeg,
        preserveExif: Bool = true
    ) {
        self.resizeMode = resizeMode
        self.customPercentage = customPercentage
        self.exactWidth = exactWidth
        self.exactHeight = exactHeight
        self.maintainAspectRatio = maintainAspectRatio
        self.quality = quality
        self.outputFormat = outputFormat
        self.preserveExif = preserveExif
    }

    public func targetDimensions(originalWidth: Int, originalHeight: Int) -> (width: Int, height: Int) {
        let safeW = max(1, originalWidth)
        let safeH = max(1, originalHeight)
        switch resizeMode {
        case .percent25:
            return (max(1, Int((Double(safeW) * 0.25).rounded())), max(1, Int((Double(safeH) * 0.25).rounded())))
        case .percent50:
            return (max(1, Int((Double(safeW) * 0.50).rounded())), max(1, Int((Double(safeH) * 0.50).rounded())))
        case .percent75:
            return (max(1, Int((Double(safeW) * 0.75).rounded())), max(1, Int((Double(safeH) * 0.75).rounded())))
        case .customPercent:
            let scale = Double(max(1, min(500, customPercentage))) / 100.0
            return (max(1, Int((Double(safeW) * scale).rounded())), max(1, Int((Double(safeH) * scale).rounded())))
        case .exactPixels:
            let reqW = max(1, min(16384, exactWidth))
            let reqH = max(1, min(16384, exactHeight))
            if !maintainAspectRatio {
                return (reqW, reqH)
            }
            let aspect = Double(safeW) / Double(safeH)
            let fitH = max(1, Int((Double(reqW) / aspect).rounded()))
            if fitH <= reqH {
                return (reqW, fitH)
            } else {
                let fitW = max(1, Int((Double(reqH) * aspect).rounded()))
                return (fitW, reqH)
            }
        }
    }

    public func estimateOutputBytes(for item: MacImageBatchItem) -> Int64 {
        let (w, h) = targetDimensions(originalWidth: item.originalWidth, originalHeight: item.originalHeight)
        let pixels = Double(w) * Double(h)
        let qFactor = Double(max(1, min(100, quality))) / 100.0
        let rawEstimate: Double
        switch outputFormat {
        case .jpeg:
            rawEstimate = pixels * (0.14 + 0.85 * pow(qFactor, 1.55))
        case .heic:
            rawEstimate = pixels * (0.09 + 0.55 * pow(qFactor, 1.6))
        case .webp:
            rawEstimate = pixels * (0.10 + 0.65 * pow(qFactor, 1.55))
        case .png:
            rawEstimate = pixels * 1.35
        case .gif:
            rawEstimate = pixels * 0.55
        case .bmp:
            rawEstimate = pixels * 4.0 + 54.0
        }
        return max(512, Int64(rawEstimate.rounded()))
    }
}

public struct MacImageBatchItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let originalSizeBytes: Int64
    public let originalWidth: Int
    public let originalHeight: Int
    public let hasExif: Bool
    public var actualOutputURL: URL?
    public var actualOutputBytes: Int64?
    public var outputWidth: Int?
    public var outputHeight: Int?

    public init(
        url: URL,
        name: String,
        originalSizeBytes: Int64,
        originalWidth: Int,
        originalHeight: Int,
        hasExif: Bool,
        actualOutputURL: URL? = nil,
        actualOutputBytes: Int64? = nil,
        outputWidth: Int? = nil,
        outputHeight: Int? = nil
    ) {
        self.id = url.standardizedFileURL.path
        self.url = url.standardizedFileURL
        self.name = name
        self.originalSizeBytes = originalSizeBytes
        self.originalWidth = originalWidth
        self.originalHeight = originalHeight
        self.hasExif = hasExif
        self.actualOutputURL = actualOutputURL
        self.actualOutputBytes = actualOutputBytes
        self.outputWidth = outputWidth
        self.outputHeight = outputHeight
    }
}

// MARK: - Human-Readable Byte & Delta Formatting

public enum MacByteFormatter {
    public static func format(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        if clamped < 1024 { return "\(clamped) B" }
        let units = ["KB", "MB", "GB", "TB"]
        var value = Double(clamped) / 1024.0
        var unitIdx = 0
        while value >= 1024.0 && unitIdx < units.count - 1 {
            value /= 1024.0
            unitIdx += 1
        }
        return value >= 100 ? String(format: "%.0f %@", value, units[unitIdx]) : String(format: "%.1f %@", value, units[unitIdx])
    }

    public static func formatDelta(original: Int64, output: Int64) -> String {
        guard original > 0 else { return "0%" }
        let pct = ((Double(output) - Double(original)) / Double(original)) * 100.0
        let rounded = Int(pct.rounded())
        if rounded > 0 { return "+\(rounded)%" }
        return "\(rounded)%"
    }
}

// MARK: - Archive Manager & Picture Studio Recents Models

public enum MacRecentArchiveAction: String, Codable, Sendable {
    case opened = "Opened"
    case created = "Created"
    case extracted = "Extracted"
}

public struct MacRecentArchiveItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String { standardizedPath }
    public let standardizedPath: String
    public let name: String
    public let formatLabel: String
    public let sizeBytes: Int64
    public let action: MacRecentArchiveAction
    public let lastAccessed: Date

    public init(
        url: URL,
        name: String? = nil,
        formatLabel: String? = nil,
        sizeBytes: Int64,
        action: MacRecentArchiveAction,
        lastAccessed: Date = Date()
    ) {
        let std = url.standardizedFileURL
        self.standardizedPath = std.path
        self.name = name ?? std.lastPathComponent
        self.formatLabel = formatLabel
            ?? MacArchiveFormat.detect(fileName: std.lastPathComponent)?.fileExtension.uppercased()
            ?? "ARCHIVE"
        self.sizeBytes = sizeBytes
        self.action = action
        self.lastAccessed = lastAccessed
    }

    public var url: URL {
        URL(fileURLWithPath: standardizedPath).standardizedFileURL
    }
}

public enum MacRecentImageAction: String, Codable, Sendable {
    case opened = "Opened"
    case converted = "Converted"
}

public struct MacRecentImageItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String { standardizedPath }
    public let standardizedPath: String
    public let name: String
    public let width: Int
    public let height: Int
    public let sizeBytes: Int64
    public let formatLabel: String
    public let action: MacRecentImageAction
    public let lastAccessed: Date

    public init(
        url: URL,
        name: String? = nil,
        width: Int,
        height: Int,
        sizeBytes: Int64,
        formatLabel: String? = nil,
        action: MacRecentImageAction,
        lastAccessed: Date = Date()
    ) {
        let std = url.standardizedFileURL
        self.standardizedPath = std.path
        self.name = name ?? std.lastPathComponent
        self.width = width
        self.height = height
        self.sizeBytes = sizeBytes
        self.formatLabel = formatLabel ?? std.pathExtension.uppercased()
        self.action = action
        self.lastAccessed = lastAccessed
    }

    public var url: URL {
        URL(fileURLWithPath: standardizedPath).standardizedFileURL
    }
}
