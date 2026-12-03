import AppKit
import Foundation

public enum MacFileService {
    public struct VolumeRoot: Identifiable, Hashable, Sendable {
        public let id: String
        public let url: URL
        public let name: String
        public let isInternal: Bool

        public init(url: URL, name: String, isInternal: Bool) {
            self.id = url.standardizedFileURL.path
            self.url = url.standardizedFileURL
            self.name = name
            self.isInternal = isInternal
        }
    }

    public static func mountedVolumes() -> [VolumeRoot] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsBrowsableKey]
        let urls = fm.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        var result: [VolumeRoot] = []
        for url in urls {
            let values = try? url.resourceValues(forKeys: Set(keys))
            let name = values?.volumeName ?? url.lastPathComponent
            let isInternal = values?.volumeIsInternal ?? (url.path == "/")
            result.append(VolumeRoot(url: url, name: name.isEmpty ? "Macintosh HD" : name, isInternal: isInternal))
        }
        if result.isEmpty {
            result.append(VolumeRoot(url: URL(fileURLWithPath: "/"), name: "Macintosh HD", isInternal: true))
        }
        return result
    }

    public static func listDirectory(
        at directoryURL: URL,
        showHidden: Bool = false,
        sortOrder: MacSortOrder = .name
    ) throws -> [MacFileEntry] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .nameKey,
            .isDirectoryKey,
            .isPackageKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey,
            .isHiddenKey
        ]
        let options: FileManager.DirectoryEnumerationOptions = showHidden ? [] : [.skipsHiddenFiles]
        let urls = try fm.contentsOfDirectory(
            at: directoryURL.standardizedFileURL,
            includingPropertiesForKeys: keys,
            options: options
        )

        var entries: [MacFileEntry] = []
        entries.reserveCapacity(urls.count)

        for url in urls {
            let values = try? url.resourceValues(forKeys: Set(keys))
            let isDir = (values?.isDirectory == true) && (values?.isPackage != true)
            let name = values?.name ?? url.lastPathComponent
            let size = Int64(values?.fileSize ?? values?.totalFileAllocatedSize ?? 0)
            let modified = values?.contentModificationDate ?? .distantPast
            let childCount: Int
            if isDir {
                childCount = (try? fm.contentsOfDirectory(atPath: url.path).filter { showHidden || !$0.hasPrefix(".") }.count) ?? 0
            } else {
                childCount = 0
            }
            let kind = MacFileKind.classify(url: url, isDirectory: isDir)
            entries.append(
                MacFileEntry(
                    url: url,
                    name: name,
                    isDirectory: isDir,
                    sizeBytes: size,
                    childCount: childCount,
                    modifiedDate: modified,
                    kind: kind
                )
            )
        }

        return sortEntries(entries, by: sortOrder)
    }

    public static func sortEntries(_ entries: [MacFileEntry], by order: MacSortOrder) -> [MacFileEntry] {
        entries.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            switch order {
            case .name:
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .date:
                if lhs.modifiedDate != rhs.modifiedDate {
                    return lhs.modifiedDate > rhs.modifiedDate
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .size:
                if lhs.sizeBytes != rhs.sizeBytes {
                    return lhs.sizeBytes > rhs.sizeBytes
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .kind:
                if lhs.kind.rawValue != rhs.kind.rawValue {
                    return lhs.kind.rawValue < rhs.kind.rawValue
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        }
    }

    public static func breadcrumbs(for directoryURL: URL) -> [(name: String, url: URL)] {
        let standardized = directoryURL.standardizedFileURL
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL
        if standardized.path == home.path || standardized.path.hasPrefix(home.path + "/") {
            var crumbs: [(String, URL)] = [(home.lastPathComponent, home)]
            let suffix = standardized.path.dropFirst(home.path.count)
            var running = home
            for component in suffix.split(separator: "/") {
                let part = String(component)
                running = running.appendingPathComponent(part)
                crumbs.append((part, running))
            }
            return crumbs
        }

        var crumbs: [(String, URL)] = [("Macintosh HD", URL(fileURLWithPath: "/"))]
        var running = URL(fileURLWithPath: "/")
        for component in standardized.pathComponents where component != "/" {
            running = running.appendingPathComponent(component)
            crumbs.append((component, running))
        }
        return crumbs
    }

    @MainActor
    public static func revealInFinder(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls.map(\.standardizedFileURL))
    }

    @MainActor
    public static func openInFinderOrDefaultApp(_ url: URL) {
        NSWorkspace.shared.open(url.standardizedFileURL)
    }

    public static func moveToTrash(_ urls: [URL]) throws {
        let fm = FileManager.default
        for url in urls {
            try fm.trashItem(at: url.standardizedFileURL, resultingItemURL: nil)
        }
    }

    /// Copies files into a destination folder (e.g., when dropping files onto a Sidebar Favorite) without overwriting existing files.
    public static func copyItems(_ sourceURLs: [URL], into destinationFolder: URL) throws -> [URL] {
        let fm = FileManager.default
        let destDir = destinationFolder.standardizedFileURL
        try fm.createDirectory(at: destDir, withIntermediateDirectories: true)

        var written: [URL] = []
        for rawSrc in sourceURLs {
            let src = rawSrc.standardizedFileURL
            if src.deletingLastPathComponent() == destDir {
                continue
            }
            let stem = src.deletingPathExtension().lastPathComponent
            let ext = src.pathExtension
            var candidate = destDir.appendingPathComponent(src.lastPathComponent)
            var counter = 2
            while fm.fileExists(atPath: candidate.path) {
                let nextName = ext.isEmpty ? "\(stem)_\(counter)" : "\(stem)_\(counter).\(ext)"
                candidate = destDir.appendingPathComponent(nextName)
                counter += 1
            }
            try fm.copyItem(at: src, to: candidate)
            written.append(candidate)
        }
        return written
    }

    public static func recursiveFileSize(at url: URL) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        }
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values?.isDirectory != true {
                total += Int64(values?.fileSize ?? 0)
            }
        }
        return total
    }
}
