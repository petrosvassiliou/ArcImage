import AppKit
import ArcImageCore
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct MacMainWindowView: View {
    @Bindable var state: MacAppState
    @State private var isDropTargeted = false

    var body: some View {
        NavigationSplitView {
            SidebarView(state: state)
                .navigationSplitViewColumnWidth(min: 210, ideal: 235, max: 290)
        } detail: {
            ZStack(alignment: .top) {
                LiquidGlassBackdrop()

                VStack(spacing: 0) {
                    if let msg = state.statusMessage {
                        LiquidGlassStatusBanner(
                            message: msg,
                            isError: state.isStatusError,
                            revealURL: state.statusRevealURL,
                            revealLabel: state.strings.revealInFinder,
                            onDismiss: { state.statusMessage = nil }
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    Group {
                        switch state.activeWorkspace {
                        case .files:
                            FilesWorkspaceView(state: state)
                        case .archiveManager:
                            ArchiveWorkspaceView(state: state)
                        case .imageStudio:
                            ImageStudioWorkspaceView(state: state)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if isDropTargeted {
                    DropTargetGlassOverlay()
                }
            }
            .inspector(isPresented: $state.showInspector) {
                WorkspaceInspectorColumn(state: state)
                    .inspectorColumnWidth(min: 270, ideal: 310, max: 380)
            }
        }
        .searchable(
            text: activeSearchBinding,
            placement: .toolbar,
            prompt: Text(state.strings.searchPlaceholder)
        )
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                if state.activeWorkspace == .files {
                    Button {
                        state.navigateBackDirectory()
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(!state.canNavigateBackDirectory)
                    .help("Back")

                    Button {
                        state.navigateUpDirectory()
                    } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(!state.canNavigateUpDirectory)
                    .help("Enclosing Folder")
                }
            }

            ToolbarItem(placement: .principal) {
                Picker("Workspace", selection: $state.activeWorkspace) {
                    ForEach(AppWorkspace.allCases) { ws in
                        Label(state.strings.workspaceTitle(ws), systemImage: ws.systemImage)
                            .tag(ws)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if state.activeWorkspace == .files {
                    Picker("View", selection: $state.filesGridView) {
                        Image(systemName: "square.grid.2x2").tag(true)
                        Image(systemName: "list.bullet").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 76)
                    .help("Icon Grid or List View")

                    Menu {
                        Picker("Sort By", selection: $state.fileSortOrder) {
                            Text("Name").tag(MacSortOrder.name)
                            Text("Date Modified").tag(MacSortOrder.date)
                            Text("Size").tag(MacSortOrder.size)
                            Text("Kind").tag(MacSortOrder.kind)
                        }
                        Divider()
                        Toggle("Show Hidden Files", isOn: $state.showHiddenFiles)
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                    .help("Sort & Filter Options")

                    Button {
                        MacFileService.revealInFinder([state.currentDirectory])
                    } label: {
                        Label(state.strings.revealInFinder, systemImage: "arrow.up.forward.app")
                    }
                    .help(state.strings.revealInFinder)
                }

                // Light / Dark / System Appearance Menu (Light is default)
                Menu {
                    ForEach(MacAppearanceMode.allCases) { mode in
                        Button {
                            state.appearanceMode = mode
                        } label: {
                            Label(state.strings.appearanceLabel(mode), systemImage: mode.symbolName)
                        }
                    }
                } label: {
                    Label(
                        state.strings.appearanceLabel(state.appearanceMode),
                        systemImage: state.appearanceMode.symbolName
                    )
                }
                .help("Appearance (Light / Dark / System)")

                // 6-Language Switcher Menu
                Menu {
                    ForEach(MacLanguage.allCases) { lang in
                        Button {
                            state.language = lang
                        } label: {
                            Text("\(lang.flagEmoji)  \(lang.nativeName)")
                        }
                    }
                } label: {
                    Text(state.language.flagEmoji)
                }
                .help("Application Language")

                Button {
                    state.showInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.trailing")
                }
                .help("Toggle Inspector")
            }
        }
        .quickLookPreview($state.quickLookURL)
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            state.handleFinderAction(.autoRoute(urls))
            return true
        } isTargeted: { hovering in
            withAnimation(.snappy) {
                isDropTargeted = hovering
            }
        }
    }

    private var activeSearchBinding: Binding<String> {
        switch state.activeWorkspace {
        case .files:
            return $state.fileSearchQuery
        case .archiveManager:
            return $state.archiveSearchQuery
        case .imageStudio:
            return .constant("")
        }
    }
}

// MARK: - Translucent Sidebar

private struct SidebarView: View {
    @Bindable var state: MacAppState

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    MacBrandEmblem(size: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ArcImage")
                            .font(.headline.weight(.bold))
                        Text("macOS Studio")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Workspaces") {
                ForEach(AppWorkspace.allCases) { ws in
                    Button {
                        state.activeWorkspace = ws
                    } label: {
                        HStack {
                            Label(state.strings.workspaceTitle(ws), systemImage: ws.systemImage)
                            Spacer()
                            if ws == .archiveManager && !state.archiveEntries.isEmpty {
                                Text("\(state.archiveEntries.count)")
                                    .font(.caption2.monospacedDigit())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.quaternary, in: .capsule)
                            } else if ws == .imageStudio && !state.imageBatchItems.isEmpty {
                                Text("\(state.imageBatchItems.count)")
                                    .font(.caption2.monospacedDigit())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.quaternary, in: .capsule)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(
                        state.activeWorkspace == ws
                            ? Color.accentColor.opacity(0.16)
                            : Color.clear,
                        in: .rect(cornerRadius: 8)
                    )
                }
            }

            Section("Favorites") {
                ForEach(MacQuickLocation.allCases) { loc in
                    let isCurrent = state.activeWorkspace == .files &&
                        state.currentDirectory.standardizedFileURL == loc.url.standardizedFileURL
                    Button {
                        state.activeWorkspace = .files
                        state.openDirectory(loc.url)
                    } label: {
                        Label(state.strings.quickLocationTitle(loc), systemImage: loc.symbolName)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(
                        isCurrent ? Color.accentColor.opacity(0.14) : Color.clear,
                        in: .rect(cornerRadius: 8)
                    )
                }
            }

            Section("Locations") {
                ForEach(state.volumes) { vol in
                    Button {
                        state.activeWorkspace = .files
                        state.openDirectory(vol.url)
                    } label: {
                        Label(
                            vol.name,
                            systemImage: vol.isInternal ? "internaldrive" : "externaldrive.fill"
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                }
            }
        }
        .listStyle(.sidebar)
    }
}

private struct DropTargetGlassOverlay: View {
    var body: some View {
        ZStack {
            Color.accentColor.opacity(0.10)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Image(systemName: "square.and.arrow.down.on.square.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Drop files, folders, archives, or images into ArcImage")
                    .font(.title3.weight(.semibold))
                Text("Archives open for inspection • Images open in Studio • Files queue for compression")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .glassEffect(.regular, in: .rect(cornerRadius: 28))
        }
    }
}
