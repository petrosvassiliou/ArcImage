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
                .navigationSplitViewColumnWidth(min: 215, ideal: 240, max: 300)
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

                // Quick Look Toolbar Button (Spacebar hint)
                Button {
                    _ = state.toggleQuickLook()
                } label: {
                    Label(state.strings.quickLook, systemImage: "eye")
                }
                .help("\(state.strings.quickLook) (Space)")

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

                SettingsLink {
                    Label("Settings…", systemImage: "gearshape")
                }
                .help("Settings (⌘,)")

                Button {
                    state.showUpdateSheet = true
                    if state.updateStatus == .idle {
                        state.checkForUpdatesManually()
                    }
                } label: {
                    Label(
                        state.updateStatus.hasUpdate ? "Update Available" : "Updates",
                        systemImage: state.updateStatus.hasUpdate
                            ? "arrow.down.circle.dotted"
                            : "arrow.triangle.2.circlepath"
                    )
                    .foregroundStyle(state.updateStatus.hasUpdate ? Color.accentColor : Color.primary)
                }
                .help(state.updateStatus.hasUpdate ? "A new ArcImage update is available!" : "Check for Updates…")

                Button {
                    state.showInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.trailing")
                }
                .help("Toggle Inspector (⌥⌘I)")
            }
        }
        .sheet(isPresented: $state.showUpdateSheet) {
            MacUpdateSheetView(state: state)
        }
        .quickLookPreview($state.quickLookURL, in: state.quickLookCollection)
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

// MARK: - Translucent Sidebar with Editable & Drag-and-Drop Favorites

private struct SidebarView: View {
    @Bindable var state: MacAppState
    @State private var editingFavorite: MacSidebarFavorite?
    @State private var targetedFavoriteID: String?
    @State private var isFavoritesHeaderDropTargeted = false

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

            Section {
                if state.sidebarFavorites.isEmpty {
                    Text("Drop folders here or click + to add Favorites")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .dropDestination(for: URL.self) { urls, _ in
                            state.handleURLDropOnFavorites(urls)
                        }
                } else {
                    ForEach(state.sidebarFavorites) { fav in
                        let isCurrent = state.activeWorkspace == .files &&
                            state.currentDirectory.standardizedFileURL.path == fav.standardizedPath
                        let isDropTarget = targetedFavoriteID == fav.id

                        Button {
                            state.activeWorkspace = .files
                            state.openDirectory(fav.url)
                        } label: {
                            Label(fav.displayTitle(using: state.strings), systemImage: fav.symbolName)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 3)
                        .padding(.horizontal, 6)
                        .background(
                            isDropTarget
                                ? Color.accentColor.opacity(0.28)
                                : (isCurrent ? Color.accentColor.opacity(0.14) : Color.clear),
                            in: .rect(cornerRadius: 8)
                        )
                        .dropDestination(for: URL.self) { urls, _ in
                            state.handleURLDropOnFavorites(urls, onto: fav)
                        } isTargeted: { hovering in
                            targetedFavoriteID = hovering ? fav.id : (targetedFavoriteID == fav.id ? nil : targetedFavoriteID)
                        }
                        .contextMenu {
                            Button("Open") {
                                state.activeWorkspace = .files
                                state.openDirectory(fav.url)
                            }
                            Button(state.strings.revealInFinder) {
                                MacFileService.revealInFinder([fav.url])
                            }
                            Divider()
                            Button("Edit Name & Icon…") {
                                editingFavorite = fav
                            }
                            Button("Move Up") {
                                state.moveFavoriteStep(id: fav.id, delta: -1)
                            }
                            .disabled(state.sidebarFavorites.first?.id == fav.id)
                            Button("Move Down") {
                                state.moveFavoriteStep(id: fav.id, delta: 1)
                            }
                            .disabled(state.sidebarFavorites.last?.id == fav.id)
                            Divider()
                            Button("Remove from Favorites", role: .destructive) {
                                state.removeFavorite(id: fav.id)
                            }
                        }
                    }
                    .onMove { source, destination in
                        state.moveSidebarFavorites(fromOffsets: source, toOffset: destination)
                    }
                    .onInsert(of: [.fileURL]) { insertionIndex, providers in
                        handleInsertedItemProviders(providers, at: insertionIndex)
                    }
                }
            } header: {
                HStack(spacing: 6) {
                    Text("Favorites")
                    Spacer()
                    Menu {
                        Button {
                            pickFolderToAddFavorite()
                        } label: {
                            Label("Add Folder…", systemImage: "folder.badge.plus")
                        }
                        Button {
                            state.addFavoriteFolder(state.currentDirectory)
                        } label: {
                            Label("Add “\(state.currentDirectory.lastPathComponent)”", systemImage: "star")
                        }
                        .disabled(state.isFavorite(state.currentDirectory))
                        Divider()
                        Button("Restore Default Favorites") {
                            state.resetDefaultFavorites()
                        }
                    } label: {
                        Image(systemName: "plus.circle")
                            .font(.caption)
                            .foregroundStyle(isFavoritesHeaderDropTargeted ? Color.accentColor : .secondary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Add or Edit Favorites (or drop folders here)")
                }
                .padding(.vertical, 2)
                .background(
                    isFavoritesHeaderDropTargeted ? Color.accentColor.opacity(0.18) : Color.clear,
                    in: .rect(cornerRadius: 6)
                )
                .dropDestination(for: URL.self) { urls, _ in
                    state.handleURLDropOnFavorites(urls)
                } isTargeted: { hovering in
                    isFavoritesHeaderDropTargeted = hovering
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
        .sheet(item: $editingFavorite) { fav in
            FavoriteEditorSheet(state: state, favorite: fav)
        }
    }

    private func pickFolderToAddFavorite() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Add to Favorites"
        if panel.runModal() == .OK {
            for url in panel.urls {
                state.addFavoriteFolder(url)
            }
        }
    }

    private func handleInsertedItemProviders(_ providers: [NSItemProvider], at index: Int) {
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in
                    _ = state.addFavoriteFolder(url, at: index)
                }
            }
        }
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
                Text("Archives open for inspection • Images open in Studio • Folders drop onto Favorites to pin")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .glassEffect(.regular, in: .rect(cornerRadius: 28))
        }
    }
}
