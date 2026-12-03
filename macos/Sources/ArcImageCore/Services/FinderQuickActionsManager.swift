import AppKit
import Foundation

/// Defines all Finder Right-Click Quick Actions (both image conversion/resize/EXIF and archive actions).
public enum FinderQuickActionKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case convertToJPG
    case convertToPNG
    case convertToHEIC
    case convertToWebP
    case resize50Percent
    case stripExif
    case openInImageStudio
    case compressToZip
    case extractHere

    public var id: String { rawValue }

    public var menuTitle: String {
        switch self {
        case .convertToJPG: return "ArcImage — Convert to JPG"
        case .convertToPNG: return "ArcImage — Convert to PNG"
        case .convertToHEIC: return "ArcImage — Convert to HEIC"
        case .convertToWebP: return "ArcImage — Convert to WebP"
        case .resize50Percent: return "ArcImage — Resize Image (50%)"
        case .stripExif: return "ArcImage — Strip EXIF Metadata"
        case .openInImageStudio: return "ArcImage — Open in Image Studio"
        case .compressToZip: return "ArcImage — Compress to ZIP"
        case .extractHere: return "ArcImage — Extract Archive Here"
        }
    }

    public var subtitle: String {
        switch self {
        case .convertToJPG: return "Converts selected Finder images to high-quality JPG in the same folder"
        case .convertToPNG: return "Converts selected Finder images to lossless PNG in the same folder"
        case .convertToHEIC: return "Converts selected Finder images to compact Apple HEIC in the same folder"
        case .convertToWebP: return "Converts selected Finder images to WebP / TIFF in the same folder"
        case .resize50Percent: return "Creates a 50% scaled copy of selected Finder images"
        case .stripExif: return "Creates a privacy-safe copy with camera & GPS EXIF tags removed"
        case .openInImageStudio: return "Opens selected Finder images in ArcImage Batch Image Studio"
        case .compressToZip: return "Compresses selected Finder files or folders into a .zip archive"
        case .extractHere: return "Extracts the selected archive into a clean subfolder"
        }
    }

    public var symbolName: String {
        switch self {
        case .convertToJPG, .convertToPNG, .convertToHEIC, .convertToWebP:
            return "photo.badge.arrow.down"
        case .resize50Percent:
            return "arrow.down.right.and.arrow.up.left"
        case .stripExif:
            return "eye.slash"
        case .openInImageStudio:
            return "photo.on.rectangle.angled"
        case .compressToZip:
            return "doc.zipper"
        case .extractHere:
            return "tray.and.arrow.down"
        }
    }

    public var isImageAction: Bool {
        switch self {
        case .convertToJPG, .convertToPNG, .convertToHEIC, .convertToWebP, .resize50Percent, .stripExif, .openInImageStudio:
            return true
        case .compressToZip, .extractHere:
            return false
        }
    }

    public var cliArguments: [String] {
        switch self {
        case .convertToJPG: return ["--headless-image", "jpg"]
        case .convertToPNG: return ["--headless-image", "png"]
        case .convertToHEIC: return ["--headless-image", "heic"]
        case .convertToWebP: return ["--headless-image", "webp"]
        case .resize50Percent: return ["--headless-image", "resize50"]
        case .stripExif: return ["--headless-image", "strip-exif"]
        case .openInImageStudio: return ["--edit-images"]
        case .compressToZip: return ["--headless-zip"]
        case .extractHere: return ["--headless-extract"]
        }
    }

    fileprivate var automatorInputType: String {
        switch self {
        case .convertToJPG, .convertToPNG, .convertToHEIC, .convertToWebP, .resize50Percent, .stripExif, .openInImageStudio:
            return "com.apple.Automator.fileSystemObject.image"
        case .compressToZip, .extractHere:
            return "com.apple.Automator.fileSystemObject"
        }
    }

    fileprivate var sendFileTypes: [String] {
        switch self {
        case .convertToJPG, .convertToPNG, .convertToHEIC, .convertToWebP, .resize50Percent, .stripExif, .openInImageStudio:
            return ["public.image"]
        case .extractHere:
            return ["public.archive", "public.zip-archive", "org.gnu.gnu-zip-archive", "public.tar-archive"]
        case .compressToZip:
            return ["public.item"]
        }
    }

    public var workflowFolderName: String {
        "\(menuTitle).workflow"
    }
}

/// Installs, inspects, and removes native Finder Right-Click Quick Action `.workflow` bundles in `~/Library/Services/`
/// and executes headless 1-click image conversions & archive operations invoked from Finder.
public enum FinderQuickActionsManager {

    public static var defaultServicesDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services", isDirectory: true)
    }

    public static func installedActions(in servicesDirectory: URL = defaultServicesDirectory) -> Set<FinderQuickActionKind> {
        let fm = FileManager.default
        var installed: Set<FinderQuickActionKind> = []
        for kind in FinderQuickActionKind.allCases {
            let path = servicesDirectory.appendingPathComponent(kind.workflowFolderName).path
            if fm.fileExists(atPath: path) {
                installed.insert(kind)
            }
        }
        return installed
    }

    /// Installs or updates the enabled Quick Action `.workflow` bundles in `~/Library/Services/`.
    public static func syncQuickActions(
        enabled: Set<FinderQuickActionKind>,
        executablePath: String? = nil,
        servicesDirectory: URL = defaultServicesDirectory
    ) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: servicesDirectory, withIntermediateDirectories: true)

        let resolvedExec = executablePath ?? resolveInstalledExecutablePath()

        for kind in FinderQuickActionKind.allCases {
            let bundleURL = servicesDirectory.appendingPathComponent(kind.workflowFolderName, isDirectory: true)
            if enabled.contains(kind) {
                try writeWorkflowBundle(for: kind, executablePath: resolvedExec, at: bundleURL)
            } else if fm.fileExists(atPath: bundleURL.path) {
                try? fm.removeItem(at: bundleURL)
            }
        }

        refreshMacOSServicesDaemon()
    }

    public static func removeAllQuickActions(in servicesDirectory: URL = defaultServicesDirectory) {
        let fm = FileManager.default
        for kind in FinderQuickActionKind.allCases {
            let bundleURL = servicesDirectory.appendingPathComponent(kind.workflowFolderName, isDirectory: true)
            if fm.fileExists(atPath: bundleURL.path) {
                try? fm.removeItem(at: bundleURL)
            }
        }
        refreshMacOSServicesDaemon()
    }

    public static func refreshMacOSServicesDaemon() {
        NSUpdateDynamicServices()
        let pbs = "/System/Library/CoreServices/pbs"
        if FileManager.default.isExecutableFile(atPath: pbs) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: pbs)
            proc.arguments = ["-update"]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try? proc.run()
        }
    }

    /// Executes headless Finder Quick Actions (`--headless-image`, `--headless-zip`, `--headless-extract`) immediately.
    /// Returns `true` if a headless command was handled so the process can exit without opening a GUI window.
    public static func runHeadlessIfRequested(arguments: [String], revealInFinder: Bool = true) -> Bool {
        let args = Array(arguments.dropFirst())
        guard let flag = args.first else { return false }

        switch flag {
        case "--headless-image":
            guard args.count >= 3 else { return true }
            let mode = args[1]
            let urls = args.dropFirst(2).map { URL(fileURLWithPath: $0) }
            _ = performQuickImageOperation(mode: mode, urls: urls, revealInFinder: revealInFinder)
            return true

        case "--headless-zip":
            let urls = args.dropFirst().map { URL(fileURLWithPath: $0) }
            guard let first = urls.first else { return true }
            let dest = first.deletingLastPathComponent()
            let base = urls.count == 1 ? first.deletingPathExtension().lastPathComponent : "Archive"
            if let out = try? MacArchiveService.compressItems(
                sourceURLs: urls,
                destinationDirectory: dest,
                config: MacCompressionConfig(archiveBaseName: base, format: .zip, level: .normal)
            ), revealInFinder {
                NSWorkspace.shared.activateFileViewerSelecting([out])
            }
            return true

        case "--headless-extract":
            let urls = args.dropFirst().map { URL(fileURLWithPath: $0) }
            var outputs: [URL] = []
            for url in urls {
                if let out = try? MacArchiveService.extractArchive(
                    at: url,
                    to: url.deletingLastPathComponent()
                ) {
                    outputs.append(out)
                }
            }
            if !outputs.isEmpty && revealInFinder {
                NSWorkspace.shared.activateFileViewerSelecting(outputs)
            }
            return true

        default:
            return false
        }
    }

    @discardableResult
    public static func performQuickImageOperation(
        mode: String,
        urls: [URL],
        revealInFinder: Bool = false
    ) -> [URL] {
        let items = MacImageService.loadBatchItems(from: urls)
        var outputs: [URL] = []

        for item in items {
            let originalExt = item.url.pathExtension.lowercased()
            let matchingFmt: MacImageFormat = switch originalExt {
            case "png": .png
            case "heic", "heif": .heic
            case "webp", "tif", "tiff": .webp
            case "gif": .gif
            case "bmp": .bmp
            default: .jpeg
            }

            var cfg = MacImageProcessConfig(
                resizeMode: .customPercent,
                customPercentage: 100,
                quality: 88,
                outputFormat: matchingFmt,
                preserveExif: true
            )

            switch mode {
            case "jpg":
                cfg.outputFormat = .jpeg
            case "png":
                cfg.outputFormat = .png
            case "heic":
                cfg.outputFormat = .heic
            case "webp":
                cfg.outputFormat = .webp
            case "resize50":
                cfg.resizeMode = .percent50
            case "strip-exif":
                cfg.preserveExif = false
            default:
                break
            }

            if let result = try? MacImageService.processSingleImage(
                item: item,
                config: cfg,
                destinationDirectory: item.url.deletingLastPathComponent()
            ), let outURL = result.actualOutputURL {
                outputs.append(outURL)
            }
        }

        if !outputs.isEmpty && revealInFinder {
            NSWorkspace.shared.activateFileViewerSelecting(outputs)
        }
        return outputs
    }

    // MARK: - Private Workflow Bundle Writer

    private static func resolveInstalledExecutablePath() -> String {
        let bundleExec = Bundle.main.executableURL?.standardizedFileURL.path
        let candidates = [
            "/Applications/ArcImage.app/Contents/MacOS/ArcImage",
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications/ArcImage.app/Contents/MacOS/ArcImage").path,
            bundleExec
        ].compactMap { $0 }

        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            // Prefer installed .app bundles over temporary test runners
            if path.contains(".app/Contents/MacOS/") {
                return path
            }
        }
        return bundleExec ?? "/Applications/ArcImage.app/Contents/MacOS/ArcImage"
    }

    private static func writeWorkflowBundle(
        for kind: FinderQuickActionKind,
        executablePath: String,
        at bundleURL: URL
    ) throws {
        let fm = FileManager.default
        let contentsDir = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let resourcesDir = contentsDir.appendingPathComponent("Resources", isDirectory: true)
        try fm.createDirectory(at: resourcesDir, withIntermediateDirectories: true)

        let escapedExec = executablePath.replacingOccurrences(of: "\"", with: "\\\"")
        let cliJoined = kind.cliArguments.joined(separator: " ")

        let shellCommand: String
        if kind == .openInImageStudio {
            shellCommand = """
            BIN="\(escapedExec)"
            if [ ! -x "$BIN" ] && [ -x "/Applications/ArcImage.app/Contents/MacOS/ArcImage" ]; then
              BIN="/Applications/ArcImage.app/Contents/MacOS/ArcImage"
            elif [ ! -x "$BIN" ] && [ -x "$HOME/Applications/ArcImage.app/Contents/MacOS/ArcImage" ]; then
              BIN="$HOME/Applications/ArcImage.app/Contents/MacOS/ArcImage"
            fi
            "$BIN" \(cliJoined) "$@" >/dev/null 2>&1 &
            """
        } else {
            shellCommand = """
            BIN="\(escapedExec)"
            if [ ! -x "$BIN" ] && [ -x "/Applications/ArcImage.app/Contents/MacOS/ArcImage" ]; then
              BIN="/Applications/ArcImage.app/Contents/MacOS/ArcImage"
            elif [ ! -x "$BIN" ] && [ -x "$HOME/Applications/ArcImage.app/Contents/MacOS/ArcImage" ]; then
              BIN="$HOME/Applications/ArcImage.app/Contents/MacOS/ArcImage"
            fi
            "$BIN" \(cliJoined) "$@"
            """
        }

        let infoPlist: [String: Any] = [
            "CFBundleDevelopmentRegion": "en_US",
            "CFBundleIdentifier": "com.arcimage.macos.quickaction.\(kind.rawValue)",
            "CFBundleName": kind.menuTitle,
            "CFBundleShortVersionString": "2.0",
            "NSServices": [
                [
                    "NSMenuItem": ["default": kind.menuTitle],
                    "NSMessage": "runWorkflowAsService",
                    "NSIconName": "NSActionTemplate",
                    "NSRequiredContext": ["NSApplicationIdentifier": "com.apple.finder"],
                    "NSSendFileTypes": kind.sendFileTypes
                ] as [String: Any]
            ]
        ]

        let actionUUID = UUID().uuidString
        let inputUUID = UUID().uuidString
        let outputUUID = UUID().uuidString

        let documentWflow: [String: Any] = [
            "AMApplicationBuild": "523",
            "AMApplicationVersion": "2.10",
            "AMDocumentVersion": "2",
            "actions": [
                [
                    "action": [
                        "AMAccepts": [
                            "Container": "List",
                            "Optional": true,
                            "Types": ["com.apple.cocoa.string"]
                        ] as [String: Any],
                        "AMActionVersion": "2.0.3",
                        "AMApplication": ["Automator"],
                        "AMParameterProperties": [
                            "COMMAND_STRING": [:] as [String: Any],
                            "CheckedForUserDefaultShell": [:] as [String: Any],
                            "inputMethod": [:] as [String: Any],
                            "shell": [:] as [String: Any],
                            "source": [:] as [String: Any]
                        ] as [String: Any],
                        "AMProvides": [
                            "Container": "List",
                            "Types": ["com.apple.cocoa.string"]
                        ] as [String: Any],
                        "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
                        "ActionName": "Run Shell Script",
                        "ActionParameters": [
                            "COMMAND_STRING": shellCommand,
                            "CheckedForUserDefaultShell": true,
                            "inputMethod": 1,
                            "shell": "/bin/zsh",
                            "source": ""
                        ] as [String: Any],
                        "BundleIdentifier": "com.apple.RunShellScript",
                        "CFBundleVersion": "2.0.3",
                        "CanShowSelectedItemsWhenRun": false,
                        "CanShowWhenRun": true,
                        "Category": ["AMCategoryUtilities"],
                        "Class Name": "RunShellScriptAction",
                        "InputUUID": inputUUID,
                        "Keywords": ["Shell", "Script", "ArcImage"],
                        "OutputUUID": outputUUID,
                        "UUID": actionUUID,
                        "UnlocalizedApplications": ["Automator"],
                        "arguments": [
                            "0": ["default value": 1, "name": "inputMethod", "required": "0", "type": "0", "uuid": "0"],
                            "1": ["default value": "", "name": "source", "required": "0", "type": "0", "uuid": "1"],
                            "2": ["default value": false, "name": "CheckedForUserDefaultShell", "required": "0", "type": "0", "uuid": "2"],
                            "3": ["default value": "", "name": "COMMAND_STRING", "required": "0", "type": "0", "uuid": "3"],
                            "4": ["default value": "/bin/zsh", "name": "shell", "required": "0", "type": "0", "uuid": "4"]
                        ]
                    ] as [String: Any],
                    "isViewVisible": 1
                ] as [String: Any]
            ],
            "connectors": [:] as [String: Any],
            "workflowMetaData": [
                "applicationBundleID": "com.apple.finder",
                "applicationBundleIDsByPath": ["/System/Library/CoreServices/Finder.app": "com.apple.finder"],
                "applicationPath": "/System/Library/CoreServices/Finder.app",
                "applicationPaths": ["/System/Library/CoreServices/Finder.app"],
                "inputTypeIdentifier": kind.automatorInputType,
                "outputTypeIdentifier": "com.apple.Automator.nothing",
                "presentationMode": 15,
                "processesInput": 0,
                "serviceApplicationBundleID": "com.apple.finder",
                "serviceApplicationPath": "/System/Library/CoreServices/Finder.app",
                "serviceInputTypeIdentifier": kind.automatorInputType,
                "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
                "serviceProcessesInput": 0,
                "systemImageName": kind.symbolName,
                "useAutomaticInputType": 0,
                "workflowTypeIdentifier": "com.apple.Automator.servicesMenu"
            ] as [String: Any]
        ]

        let infoData = try PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0)
        try infoData.write(to: contentsDir.appendingPathComponent("Info.plist"), options: .atomic)

        let wflowData = try PropertyListSerialization.data(fromPropertyList: documentWflow, format: .xml, options: 0)
        try wflowData.write(to: contentsDir.appendingPathComponent("document.wflow"), options: .atomic)
        try wflowData.write(to: resourcesDir.appendingPathComponent("document.wflow"), options: .atomic)
    }
}
