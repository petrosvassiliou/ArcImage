import Foundation

/// Canonical path & symlink escape verifier protecting all macOS archive extractions against Zip-Slip (`../`) attacks.
public enum MacZipSlipGuard {
    public static func verifiedTargetURL(destinationRoot: URL, entryPath: String) throws -> URL {
        let cleaned = entryPath.replacingOccurrences(of: "\\", with: "/")
        let components = cleaned.split(separator: "/", omittingEmptySubsequences: true)
        if cleaned.hasPrefix("/") || components.contains("..") {
            throw MacArchiveError.zipSlipDetected(entryPath: entryPath)
        }
        let canonicalRoot = destinationRoot.standardizedFileURL.resolvingSymlinksInPath()
        var candidate = canonicalRoot
        for part in components {
            candidate.appendPathComponent(String(part))
        }
        let resolvedCandidate = candidate.standardizedFileURL
        let rootPrefix = canonicalRoot.path.hasSuffix("/") ? canonicalRoot.path : canonicalRoot.path + "/"
        guard resolvedCandidate.path == canonicalRoot.path || resolvedCandidate.path.hasPrefix(rootPrefix) else {
            throw MacArchiveError.zipSlipDetected(entryPath: entryPath)
        }
        return resolvedCandidate
    }
}

public enum MacArchiveService {

    // MARK: - Inspect Archive Contents

    public static func inspectArchive(at archiveURL: URL, password: String? = nil) throws -> [MacArchiveEntry] {
        let fileURL = archiveURL.standardizedFileURL
        guard let format = MacArchiveFormat.detect(fileName: fileURL.lastPathComponent) else {
            throw MacArchiveError.unsupportedArchive(fileURL.lastPathComponent)
        }

        if format.isSingleStream {
            let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            let packedSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let modDate = attrs?[.modificationDate] as? Date
            let outputName = singleStreamDecodedFileName(for: fileURL.lastPathComponent, format: format)
            return [
                MacArchiveEntry(
                    path: outputName,
                    name: outputName,
                    isDirectory: false,
                    uncompressedSize: packedSize,
                    compressedSize: packedSize,
                    isEncrypted: false,
                    modifiedDate: modDate
                )
            ]
        }

        if format == .zip {
            return try inspectZipArchive(at: fileURL)
        }

        return try inspectViaBsdtar(at: fileURL, password: password)
    }

    private static func inspectZipArchive(at fileURL: URL) throws -> [MacArchiveEntry] {
        // `zipinfo -l -T` prints detailed per-entry metadata including encryption flag (uppercase 'B'/'T' in 5th field)
        let result = try runProcess(executable: "/usr/bin/zipinfo", arguments: ["-l", fileURL.path])
        if result.exitCode != 0 && result.stdout.isEmpty {
            return try inspectViaBsdtar(at: fileURL, password: nil)
        }

        var entries: [MacArchiveEntry] = []
        for rawLine in result.stdout.split(separator: "\n") {
            let line = String(rawLine)
            // Skip header ("Archive: ...") and summary footer ("N files, ...")
            guard line.first == "-" || line.first == "d" || line.first == "l" else { continue }
            let tokens = line.split(whereSeparator: \.isWhitespace)
            // Format: perms version os uncompSize attribs compSize method date time filename...
            guard tokens.count >= 10 else { continue }
            let perms = String(tokens[0])
            let isDir = perms.hasPrefix("d")
            let uncomp = Int64(tokens[3]) ?? 0
            let attribs = String(tokens[4])
            let isEncrypted = attribs.contains("B") || attribs.contains("T")
            let comp = Int64(tokens[5]) ?? uncomp

            // Extract filename after the 9th whitespace-separated token
            var tokenIndex = 0
            var inToken = false
            var nameStart = line.startIndex
            for idx in line.indices {
                let ch = line[idx]
                if ch.isWhitespace {
                    if inToken {
                        inToken = false
                    }
                } else {
                    if !inToken {
                        tokenIndex += 1
                        inToken = true
                        if tokenIndex == 10 {
                            nameStart = idx
                            break
                        }
                    }
                }
            }
            let entryPath = String(line[nameStart...])
            guard !entryPath.isEmpty else { continue }
            let cleanName = URL(fileURLWithPath: entryPath).lastPathComponent
            entries.append(
                MacArchiveEntry(
                    path: entryPath,
                    name: cleanName.isEmpty ? entryPath : cleanName,
                    isDirectory: isDir || entryPath.hasSuffix("/"),
                    uncompressedSize: uncomp,
                    compressedSize: comp,
                    isEncrypted: isEncrypted
                )
            )
        }

        return entries
    }

    private static func inspectViaBsdtar(at fileURL: URL, password: String?) throws -> [MacArchiveEntry] {
        var args = ["-tvf", fileURL.path]
        if let password, !password.isEmpty {
            args.insert(contentsOf: ["--passphrase", password], at: 0)
        }
        let result = try runProcess(executable: "/usr/bin/bsdtar", arguments: args)
        let combinedLower = (result.stderr + "\n" + result.stdout).lowercased()
        if result.exitCode != 0 {
            if combinedLower.contains("passphrase") || combinedLower.contains("encrypted") || combinedLower.contains("password") {
                if password != nil && !(password?.isEmpty ?? true) {
                    throw MacArchiveError.invalidPassword
                }
                throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
            }
            throw MacArchiveError.commandFailed(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        var entries: [MacArchiveEntry] = []
        for rawLine in result.stdout.split(separator: "\n") {
            let line = String(rawLine)
            let tokens = line.split(whereSeparator: \.isWhitespace)
            // bsdtar -tvf format: drwxr-xr-x  0 user group       0 Dec  3 20:00 folder/file
            guard tokens.count >= 9 else { continue }
            let perms = String(tokens[0])
            let isDir = perms.hasPrefix("d")
            let size = Int64(tokens[4]) ?? 0

            var tokenIndex = 0
            var inToken = false
            var nameStart = line.startIndex
            for idx in line.indices {
                let ch = line[idx]
                if ch.isWhitespace {
                    inToken = false
                } else if !inToken {
                    tokenIndex += 1
                    inToken = true
                    if tokenIndex == 9 {
                        nameStart = idx
                        break
                    }
                }
            }
            let entryPath = String(line[nameStart...])
            guard !entryPath.isEmpty else { continue }
            let cleanName = URL(fileURLWithPath: entryPath).lastPathComponent
            entries.append(
                MacArchiveEntry(
                    path: entryPath,
                    name: cleanName.isEmpty ? entryPath : cleanName,
                    isDirectory: isDir || entryPath.hasSuffix("/"),
                    uncompressedSize: size,
                    compressedSize: size,
                    isEncrypted: false
                )
            )
        }
        return entries
    }

    // MARK: - Create Archive

    public static func compressItems(
        sourceURLs: [URL],
        destinationDirectory: URL,
        config: MacCompressionConfig
    ) throws -> URL {
        guard !sourceURLs.isEmpty else {
            throw MacArchiveError.commandFailed("No source files selected.")
        }
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        let baseName = config.archiveBaseName.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeBase = baseName.isEmpty ? "ArcImage_Archive" : baseName
        let outputURL = uniqueOutputURL(
            directory: destinationDirectory,
            baseName: safeBase,
            ext: config.format.fileExtension
        )

        if config.format.isSingleStream {
            guard sourceURLs.count == 1 else {
                throw MacArchiveError.singleFileOnlyFormat(config.format)
            }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: sourceURLs[0].path, isDirectory: &isDir), !isDir.boolValue else {
                throw MacArchiveError.singleFileOnlyFormat(config.format)
            }
            try compressSingleStream(sourceFile: sourceURLs[0], outputURL: outputURL, format: config.format)
            return outputURL
        }

        // Stage symlinks/copies in a clean temporary directory when sources span different parent directories
        let tempStaging = fm.temporaryDirectory.appendingPathComponent("arcimage_stage_\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempStaging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempStaging) }

        var stagedNames: [String] = []
        for src in sourceURLs {
            let stdSrc = src.standardizedFileURL
            var candidateName = stdSrc.lastPathComponent
            var counter = 2
            while fm.fileExists(atPath: tempStaging.appendingPathComponent(candidateName).path) {
                let stem = stdSrc.deletingPathExtension().lastPathComponent
                let ext = stdSrc.pathExtension
                candidateName = ext.isEmpty ? "\(stem)_\(counter)" : "\(stem)_\(counter).\(ext)"
                counter += 1
            }
            try fm.copyItem(at: stdSrc, to: tempStaging.appendingPathComponent(candidateName))
            stagedNames.append(candidateName)
        }

        switch config.format {
        case .zip:
            var args = ["-r", config.level.zipFlag, "-q"]
            if !config.password.isEmpty {
                args += ["-P", config.password]
            }
            args.append(outputURL.path)
            args.append(contentsOf: stagedNames)
            let res = try runProcess(executable: "/usr/bin/zip", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr.isEmpty ? "ZIP compression failed." : res.stderr)
            }

        case .sevenZ:
            let args = ["-a", "--format=7zip", "-cf", outputURL.path] + stagedNames
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr.isEmpty ? "7z compression failed." : res.stderr)
            }

        case .tar:
            let args = ["-cf", outputURL.path] + stagedNames
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr)
            }

        case .tarGz:
            let args = ["-czf", outputURL.path] + stagedNames
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr)
            }

        case .tarBz2:
            let args = ["-cjf", outputURL.path] + stagedNames
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr)
            }

        case .tarXz:
            let args = ["-cJf", outputURL.path] + stagedNames
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args, currentDirectory: tempStaging)
            guard res.exitCode == 0 else {
                throw MacArchiveError.commandFailed(res.stderr)
            }

        case .gz, .bz2, .xz, .rar:
            throw MacArchiveError.unsupportedArchive(config.format.displayName)
        }

        return outputURL
    }

    // MARK: - Extract Archive (Zip-Slip Guarded)

    public static func extractArchive(
        at archiveURL: URL,
        to destinationDirectory: URL,
        selectedPaths: Set<String>? = nil,
        password: String? = nil
    ) throws -> URL {
        let fileURL = archiveURL.standardizedFileURL
        guard let format = MacArchiveFormat.detect(fileName: fileURL.lastPathComponent) else {
            throw MacArchiveError.unsupportedArchive(fileURL.lastPathComponent)
        }

        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        if format.isSingleStream {
            let targetName = singleStreamDecodedFileName(for: fileURL.lastPathComponent, format: format)
            let safeTarget = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: destinationDirectory, entryPath: targetName)
            try decompressSingleStream(archiveFile: fileURL, outputURL: safeTarget, format: format)
            return safeTarget
        }

        // Verify all archive entries with MacZipSlipGuard BEFORE extracting anything
        let entries = try inspectArchive(at: fileURL, password: password)
        if entries.contains(where: \.isEncrypted) && (password == nil || password?.isEmpty == true) {
            throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
        }
        for entry in entries {
            _ = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: destinationDirectory, entryPath: entry.path)
        }

        // Create clean subfolder named after the archive when extracting all items
        let stem = stripArchiveExtension(fileName: fileURL.lastPathComponent, format: format)
        let targetDir = uniqueDirectoryURL(parent: destinationDirectory, folderName: stem)
        try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

        let filterList = selectedPaths?.filter { !$0.isEmpty } ?? []

        if format == .zip {
            var args = ["-o"]
            if let password, !password.isEmpty {
                args += ["-P", password]
            } else {
                // Non-interactive fail if encrypted
                args += ["-P", ""]
            }
            args.append(fileURL.path)
            if !filterList.isEmpty {
                for selected in filterList {
                    let escaped = escapeUnzipGlob(selected)
                    if selected.hasSuffix("/") {
                        args.append(escaped + "*")
                    } else {
                        args.append(escaped)
                    }
                }
            }
            args += ["-d", targetDir.path]
            let res = try runProcess(executable: "/usr/bin/unzip", arguments: args)
            if res.exitCode != 0 {
                let lower = (res.stderr + " " + res.stdout).lowercased()
                try? fm.removeItem(at: targetDir)
                if lower.contains("incorrect password") || lower.contains("skipping:") && lower.contains("password") {
                    if password == nil || password?.isEmpty == true {
                        throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
                    } else {
                        throw MacArchiveError.invalidPassword
                    }
                }
                throw MacArchiveError.commandFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
            }
            return targetDir
        }

        var args = ["-xf", fileURL.path, "-C", targetDir.path]
        if let password, !password.isEmpty {
            args.insert(contentsOf: ["--passphrase", password], at: 0)
        }
        if !filterList.isEmpty {
            args.append(contentsOf: filterList)
        }
        let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args)
        if res.exitCode != 0 {
            try? fm.removeItem(at: targetDir)
            let lower = res.stderr.lowercased()
            if lower.contains("passphrase") || lower.contains("password") || lower.contains("encrypted") {
                if password == nil || password?.isEmpty == true {
                    throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
                } else {
                    throw MacArchiveError.invalidPassword
                }
            }
            throw MacArchiveError.commandFailed(res.stderr)
        }

        return targetDir
    }

    /// Extracts a single archive entry into `cacheRoot` (Zip-Slip guarded) and returns the extracted file URL for Quick Look.
    public static func extractEntryForQuickLook(
        at archiveURL: URL,
        entryPath: String,
        password: String? = nil,
        cacheRoot: URL
    ) throws -> URL {
        let fileURL = archiveURL.standardizedFileURL
        guard let format = MacArchiveFormat.detect(fileName: fileURL.lastPathComponent) else {
            throw MacArchiveError.unsupportedArchive(fileURL.lastPathComponent)
        }

        let fm = FileManager.default
        let slotDir = cacheRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: slotDir, withIntermediateDirectories: true)

        if format.isSingleStream {
            let targetName = singleStreamDecodedFileName(for: fileURL.lastPathComponent, format: format)
            let safeTarget = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: slotDir, entryPath: targetName)
            try decompressSingleStream(archiveFile: fileURL, outputURL: safeTarget, format: format)
            return safeTarget
        }

        let safeTarget = try MacZipSlipGuard.verifiedTargetURL(destinationRoot: slotDir, entryPath: entryPath)

        if format == .zip {
            var args = ["-o"]
            if let password, !password.isEmpty {
                args += ["-P", password]
            } else {
                args += ["-P", ""]
            }
            args.append(fileURL.path)
            args.append(escapeUnzipGlob(entryPath))
            args += ["-d", slotDir.path]
            let res = try runProcess(executable: "/usr/bin/unzip", arguments: args)
            if res.exitCode != 0 {
                let lower = (res.stderr + " " + res.stdout).lowercased()
                try? fm.removeItem(at: slotDir)
                if lower.contains("incorrect password") || (lower.contains("skipping:") && lower.contains("password")) {
                    if password == nil || password?.isEmpty == true {
                        throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
                    } else {
                        throw MacArchiveError.invalidPassword
                    }
                }
                throw MacArchiveError.commandFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
            }
        } else {
            var args = ["-xf", fileURL.path, "-C", slotDir.path, entryPath]
            if let password, !password.isEmpty {
                args.insert(contentsOf: ["--passphrase", password], at: 0)
            }
            let res = try runProcess(executable: "/usr/bin/bsdtar", arguments: args)
            if res.exitCode != 0 {
                try? fm.removeItem(at: slotDir)
                let lower = res.stderr.lowercased()
                if lower.contains("passphrase") || lower.contains("password") || lower.contains("encrypted") {
                    if password == nil || password?.isEmpty == true {
                        throw MacArchiveError.passwordRequired(archiveName: fileURL.lastPathComponent)
                    } else {
                        throw MacArchiveError.invalidPassword
                    }
                }
                throw MacArchiveError.commandFailed(res.stderr)
            }
        }

        if fm.fileExists(atPath: safeTarget.path) {
            return safeTarget
        }
        if let enumerator = fm.enumerator(at: slotDir, includingPropertiesForKeys: [.isDirectoryKey]) {
            for case let url as URL in enumerator {
                if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true {
                    return url
                }
            }
        }
        throw MacArchiveError.commandFailed("Unable to preview \(entryPath).")
    }

    private static func escapeUnzipGlob(_ path: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(path.count + 4)
        for ch in path {
            if ch == "[" || ch == "]" || ch == "*" || ch == "?" || ch == "\\" {
                escaped.append("\\")
            }
            escaped.append(ch)
        }
        return escaped
    }

    // MARK: - Single Stream Helpers

    private static func compressSingleStream(sourceFile: URL, outputURL: URL, format: MacArchiveFormat) throws {
        switch format {
        case .gz:
            let data = try runBinaryStdoutProcess(executable: "/usr/bin/gzip", arguments: ["-c", sourceFile.path])
            try data.write(to: outputURL, options: .atomic)
        case .bz2:
            let data = try runBinaryStdoutProcess(executable: "/usr/bin/bzip2", arguments: ["-c", sourceFile.path])
            try data.write(to: outputURL, options: .atomic)
        case .xz:
            if let xzBin = resolveXzBinary() {
                let data = try runBinaryStdoutProcess(executable: xzBin, arguments: ["-c", sourceFile.path])
                try data.write(to: outputURL, options: .atomic)
            } else {
                // Fallback to bsdtar raw lzma/xz filter if standalone xz binary is absent
                let res = try runProcess(
                    executable: "/usr/bin/bsdtar",
                    arguments: ["-cJf", outputURL.path, "-C", sourceFile.deletingLastPathComponent().path, sourceFile.lastPathComponent]
                )
                guard res.exitCode == 0 else { throw MacArchiveError.commandFailed(res.stderr) }
            }
        default:
            break
        }
    }

    private static func decompressSingleStream(archiveFile: URL, outputURL: URL, format: MacArchiveFormat) throws {
        switch format {
        case .gz:
            let data = try runBinaryStdoutProcess(executable: "/usr/bin/gzip", arguments: ["-dc", archiveFile.path])
            try data.write(to: outputURL, options: .atomic)
        case .bz2:
            let data = try runBinaryStdoutProcess(executable: "/usr/bin/bzip2", arguments: ["-dc", archiveFile.path])
            try data.write(to: outputURL, options: .atomic)
        case .xz:
            if let xzBin = resolveXzBinary() {
                let data = try runBinaryStdoutProcess(executable: xzBin, arguments: ["-dc", archiveFile.path])
                try data.write(to: outputURL, options: .atomic)
            } else {
                throw MacArchiveError.commandFailed("xz binary not found on PATH.")
            }
        default:
            break
        }
    }

    private static func resolveXzBinary() -> String? {
        for candidate in ["/opt/homebrew/bin/xz", "/usr/local/bin/xz", "/usr/bin/xz"] {
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private static func singleStreamDecodedFileName(for fileName: String, format: MacArchiveFormat) -> String {
        let suffix = "." + format.fileExtension
        if fileName.lowercased().hasSuffix(suffix) {
            let trimmed = String(fileName.dropLast(suffix.count))
            return trimmed.isEmpty ? "extracted_file" : trimmed
        }
        return fileName + ".out"
    }

    private static func stripArchiveExtension(fileName: String, format: MacArchiveFormat) -> String {
        let lower = fileName.lowercased()
        let candidates = [".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tbz", ".tar.xz", ".txz", ".\(format.fileExtension)"]
        for ext in candidates where lower.hasSuffix(ext) {
            let stem = String(fileName.dropLast(ext.count))
            if !stem.isEmpty { return stem }
        }
        return (fileName as NSString).deletingPathExtension
    }

    private static func uniqueOutputURL(directory: URL, baseName: String, ext: String) -> URL {
        let fm = FileManager.default
        var candidate = directory.appendingPathComponent("\(baseName).\(ext)")
        var index = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(baseName)_\(index).\(ext)")
            index += 1
        }
        return candidate
    }

    private static func uniqueDirectoryURL(parent: URL, folderName: String) -> URL {
        let fm = FileManager.default
        let clean = folderName.isEmpty ? "Extracted" : folderName
        var candidate = parent.appendingPathComponent(clean, isDirectory: true)
        var index = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = parent.appendingPathComponent("\(clean)_\(index)", isDirectory: true)
            index += 1
        }
        return candidate
    }

    // MARK: - Subprocess Execution

    private struct ProcessOutput {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    private static func runProcess(
        executable: String,
        arguments: [String],
        currentDirectory: URL? = nil
    ) throws -> ProcessOutput {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        if let currentDirectory {
            proc.currentDirectoryURL = currentDirectory
        }
        var env = ProcessInfo.processInfo.environment
        env["LC_ALL"] = "C"
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        proc.standardInput = FileHandle.nullDevice

        try proc.run()
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        return ProcessOutput(
            exitCode: proc.terminationStatus,
            stdout: String(decoding: outData, as: UTF8.self),
            stderr: String(decoding: errData, as: UTF8.self)
        )
    }

    private static func runBinaryStdoutProcess(executable: String, arguments: [String]) throws -> Data {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        proc.standardInput = FileHandle.nullDevice

        try proc.run()
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        if proc.terminationStatus != 0 {
            throw MacArchiveError.commandFailed(String(decoding: errData, as: UTF8.self))
        }
        return outData
    }
}
