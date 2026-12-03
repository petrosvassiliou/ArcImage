import AppKit
import ArcImageCore
import SwiftUI
import UniformTypeIdentifiers

@main
struct ArcImageMacApp: App {
    @NSApplicationDelegateAdaptor(ArcImageAppDelegate.self) private var appDelegate
    @State private var appState = MacAppState()

    var body: some Scene {
        WindowGroup("ArcImage") {
            MacMainWindowView(state: appState)
                .preferredColorScheme(appState.appearanceMode.colorScheme)
                .onAppear {
                    appDelegate.bind(state: appState)
                    appState.applyNSAppearance()
                }
        }
        .defaultSize(width: 1240, height: 800)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Files or Archive…") {
                    presentUniversalOpenPanel(state: appState)
                }
                .keyboardShortcut("o", modifiers: [.command])

                Divider()

                Button(appState.strings.revealInFinder) {
                    let selected = appState.selectedFileEntries.map(\.url)
                    if !selected.isEmpty {
                        MacFileService.revealInFinder(selected)
                    } else {
                        MacFileService.revealInFinder([appState.currentDirectory])
                    }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button(appState.strings.quickLook) {
                    if let first = appState.selectedFileEntries.first {
                        appState.quickLookURL = first.url
                    } else if let firstImg = appState.imageBatchItems.first {
                        appState.quickLookURL = firstImg.actualOutputURL ?? firstImg.url
                    }
                }
                .keyboardShortcut("y", modifiers: [.command])
            }

            CommandMenu("Workspace") {
                ForEach(Array(AppWorkspace.allCases.enumerated()), id: \.element.id) { idx, ws in
                    Button(appState.strings.workspaceTitle(ws)) {
                        appState.activeWorkspace = ws
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: [.command])
                }

                Divider()

                Button(appState.showInspector ? "Hide Inspector" : "Show Inspector") {
                    appState.showInspector.toggle()
                }
                .keyboardShortcut("i", modifiers: [.command, .option])

                Divider()

                Menu("Appearance") {
                    ForEach(MacAppearanceMode.allCases) { mode in
                        Button {
                            appState.appearanceMode = mode
                        } label: {
                            HStack {
                                Text(appState.strings.appearanceLabel(mode))
                                if appState.appearanceMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }

            CommandMenu("Actions") {
                Button("Compress Selected…") {
                    let urls = appState.selectedFileEntries.map(\.url)
                    if !urls.isEmpty {
                        appState.prepareCompression(from: urls)
                    } else {
                        appState.activeWorkspace = .archiveManager
                        appState.archiveMode = .compress
                        appState.showCompressionSheet = true
                    }
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Button("Extract Current Archive") {
                    appState.extractCurrentArchive(onlySelected: false)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(appState.currentArchiveURL == nil)

                Button(appState.strings.editImagesAction) {
                    let imgs = appState.selectedFileEntries.filter { $0.kind == .image }.map(\.url)
                    if !imgs.isEmpty {
                        appState.routeImagesToStudio(imgs)
                    } else {
                        appState.activeWorkspace = .imageStudio
                    }
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }
    }

    @MainActor
    private func presentUniversalOpenPanel(state: MacAppState) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Open in ArcImage"
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            state.handleFinderAction(.autoRoute(panel.urls))
        }
    }
}

// MARK: - AppKit Delegate & Finder Services Integration

@MainActor
final class ArcImageAppDelegate: NSObject, NSApplicationDelegate {
    private weak var boundState: MacAppState?
    private var pendingActions: [FinderIncomingAction] = []
    private var servicesProvider: ArcImageServicesProvider?

    func bind(state: MacAppState) {
        self.boundState = state
        for action in pendingActions {
            state.handleFinderAction(action)
        }
        pendingActions.removeAll()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Default appearance to crisp Light Mode (.aqua) unless user previously chose Dark/System
        let savedRaw = UserDefaults.standard.string(forKey: MacAppState.appearanceDefaultsKey)
        let initialMode = savedRaw.flatMap(MacAppearanceMode.init(rawValue:)) ?? .light
        switch initialMode {
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system:
            NSApp.appearance = nil
        }

        let provider = ArcImageServicesProvider { [weak self] action in
            Task { @MainActor in
                self?.enqueueOrDispatch(action)
            }
        }
        self.servicesProvider = provider
        NSApp.servicesProvider = provider
        NSUpdateDynamicServices()

        parseLaunchArguments()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard !urls.isEmpty else { return }
        enqueueOrDispatch(.autoRoute(urls))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func enqueueOrDispatch(_ action: FinderIncomingAction) {
        NSApp.activate(ignoringOtherApps: true)
        if let state = boundState {
            state.handleFinderAction(action)
        } else {
            pendingActions.append(action)
        }
    }

    private func parseLaunchArguments() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard !args.isEmpty else { return }

        if let flag = args.first, flag.hasPrefix("--") {
            let paths = args.dropFirst().filter { !$0.hasPrefix("-") }
            let urls = paths.map { URL(fileURLWithPath: $0) }
            guard !urls.isEmpty else { return }
            switch flag {
            case "--compress":
                enqueueOrDispatch(.compress(urls))
            case "--extract":
                enqueueOrDispatch(.extract(urls))
            case "--edit-images", "--resize":
                enqueueOrDispatch(.editImages(urls))
            default:
                enqueueOrDispatch(.autoRoute(urls))
            }
        } else {
            let urls = args.filter { !$0.hasPrefix("-") && FileManager.default.fileExists(atPath: $0) }
                .map { URL(fileURLWithPath: $0) }
            if !urls.isEmpty {
                enqueueOrDispatch(.autoRoute(urls))
            }
        }
    }
}

/// Registers macOS Finder Services ("Compress with ArcImage", "Extract with ArcImage", "Resize & Convert Images with ArcImage").
final class ArcImageServicesProvider: NSObject, @unchecked Sendable {
    private let onAction: @Sendable (FinderIncomingAction) -> Void

    init(onAction: @escaping @Sendable (FinderIncomingAction) -> Void) {
        self.onAction = onAction
    }

    @objc func compressWithArcImage(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = Self.readFileURLs(from: pboard)
        guard !urls.isEmpty else { return }
        onAction(.compress(urls))
    }

    @objc func extractWithArcImage(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = Self.readFileURLs(from: pboard)
        guard !urls.isEmpty else { return }
        onAction(.extract(urls))
    }

    @objc func editImagesWithArcImage(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = Self.readFileURLs(from: pboard)
        guard !urls.isEmpty else { return }
        onAction(.editImages(urls))
    }

    private static func readFileURLs(from pboard: NSPasteboard) -> [URL] {
        if let urls = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            return urls
        }
        return []
    }
}
