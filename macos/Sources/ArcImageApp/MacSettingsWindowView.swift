import AppKit
import ArcImageCore
import SwiftUI

struct MacSettingsWindowView: View {
    @Bindable var state: MacAppState

    var body: some View {
        TabView {
            GeneralSettingsTab(state: state)
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            SidebarFavoritesSettingsTab(state: state)
                .tabItem {
                    Label("Sidebar", systemImage: "sidebar.left")
                }

            ArchivesSettingsTab(state: state)
                .tabItem {
                    Label("Archives", systemImage: "doc.zipper")
                }

            ImageStudioSettingsTab(state: state)
                .tabItem {
                    Label("Image Studio", systemImage: "photo.on.rectangle.angled")
                }

            FinderMenuSettingsTab(state: state)
                .tabItem {
                    Label("Finder Menu", systemImage: "contextualmenu.and.cursorarrow")
                }
        }
        .frame(width: 600, height: 500)
        .preferredColorScheme(state.appearanceMode.colorScheme)
    }
}

// MARK: - 1. General Tab

private struct GeneralSettingsTab: View {
    @Bindable var state: MacAppState

    var body: some View {
        Form {
            Section("Appearance & Language") {
                Picker("Appearance", selection: $state.appearanceMode) {
                    ForEach(MacAppearanceMode.allCases) { mode in
                        Label(
                            mode == .light ? "\(state.strings.appearanceLabel(mode)) (Default)" : state.strings.appearanceLabel(mode),
                            systemImage: mode.symbolName
                        )
                        .tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Application Language", selection: $state.language) {
                    ForEach(MacLanguage.allCases) { lang in
                        Text("\(lang.flagEmoji)  \(lang.nativeName)").tag(lang)
                    }
                }
            }

            Section("Files Browser Defaults") {
                Picker("Startup Folder", selection: $state.defaultStartupLocation) {
                    ForEach(MacQuickLocation.allCases) { loc in
                        Label(state.strings.quickLocationTitle(loc), systemImage: loc.symbolName)
                            .tag(loc)
                    }
                }

                Picker("Default View Style", selection: $state.filesGridView) {
                    Text("Icon Grid").tag(true)
                    Text("Table List").tag(false)
                }
                .pickerStyle(.segmented)

                Picker("Default Sort Order", selection: $state.fileSortOrder) {
                    Text("Name").tag(MacSortOrder.name)
                    Text("Date Modified").tag(MacSortOrder.date)
                    Text("Size").tag(MacSortOrder.size)
                    Text("Kind").tag(MacSortOrder.kind)
                }

                Toggle("Show hidden files (.dotfiles)", isOn: $state.showHiddenFiles)
                Toggle("Show Inspector sidebar", isOn: $state.showInspector)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 2. Sidebar Favorites Tab (Finder-Style Checkboxes + Custom Folders)

private struct SidebarFavoritesSettingsTab: View {
    @Bindable var state: MacAppState
    @State private var selectedFavoriteID: String?
    @State private var renamingFavorite: MacSidebarFavorite?

    var body: some View {
        Form {
            Section("Show These Standard Folders in Favorites") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                    ForEach(MacQuickLocation.allCases) { loc in
                        Toggle(
                            isOn: Binding(
                                get: { state.isBuiltInLocationPinned(loc) },
                                set: { state.setBuiltInLocationPinned(loc, pinned: $0) }
                            )
                        ) {
                            Label(state.strings.quickLocationTitle(loc), systemImage: loc.symbolName)
                        }
                        .toggleStyle(.checkbox)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Active Favorites Order (Drag to Reorder or Drop Folders)") {
                List(selection: $selectedFavoriteID) {
                    ForEach(state.sidebarFavorites) { fav in
                        HStack(spacing: 10) {
                            Image(systemName: fav.symbolName)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(fav.displayTitle(using: state.strings))
                                    .font(.body.weight(.medium))
                                Text(fav.standardizedPath)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button {
                                renamingFavorite = fav
                            } label: {
                                Image(systemName: "pencil")
                            }
                            .buttonStyle(.borderless)
                            .help("Rename Favorite")

                            Button {
                                state.removeFavorite(id: fav.id)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Remove from Favorites")
                        }
                        .tag(fav.id)
                    }
                    .onMove { source, destination in
                        state.moveSidebarFavorites(fromOffsets: source, toOffset: destination)
                    }
                }
                .frame(minHeight: 145)
                .dropDestination(for: URL.self) { urls, _ in
                    state.handleURLDropOnFavorites(urls)
                }

                HStack {
                    Button {
                        pickFolderForFavorites()
                    } label: {
                        Label("Add Folder…", systemImage: "plus")
                    }

                    if let sel = selectedFavoriteID {
                        Button("Remove") {
                            state.removeFavorite(id: sel)
                            selectedFavoriteID = nil
                        }
                    }

                    Spacer()

                    Button("Restore Defaults") {
                        state.resetDefaultFavorites()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $renamingFavorite) { fav in
            FavoriteEditorSheet(state: state, favorite: fav)
        }
    }

    private func pickFolderForFavorites() {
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
}

// MARK: - 3. Archives & Quick Look Cache Tab

private struct ArchivesSettingsTab: View {
    @Bindable var state: MacAppState
    @State private var cacheSizeBytes: Int64 = 0

    var body: some View {
        Form {
            Section("Compression Defaults") {
                Picker("Default Archive Format", selection: $state.defaultArchiveFormat) {
                    ForEach(MacArchiveFormat.compressibleFormats) { fmt in
                        Text(fmt.displayName).tag(fmt)
                    }
                }

                Picker("Default Compression Level", selection: $state.defaultCompressionLevel) {
                    Text("Store").tag(MacCompressionLevel.store)
                    Text("Fast").tag(MacCompressionLevel.fast)
                    Text("Normal").tag(MacCompressionLevel.normal)
                    Text("Maximum").tag(MacCompressionLevel.maximum)
                }
                .pickerStyle(.segmented)
            }

            Section("Extraction & Quick Look Inside Archives") {
                Toggle("Reveal extracted items in Finder automatically", isOn: $state.revealAfterExtraction)

                LabeledContent("Quick Look Preview Cache") {
                    HStack(spacing: 10) {
                        Text(MacByteFormatter.format(cacheSizeBytes))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Button("Clear Cache") {
                            state.clearQuickLookCache()
                            cacheSizeBytes = state.quickLookCacheSizeBytes()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            cacheSizeBytes = state.quickLookCacheSizeBytes()
        }
    }
}

// MARK: - 4. Image Studio Tab

private struct ImageStudioSettingsTab: View {
    @Bindable var state: MacAppState

    var body: some View {
        Form {
            Section("Default Batch Output") {
                Picker("Default Output Format", selection: $state.defaultImageFormat) {
                    ForEach(MacImageFormat.allCases) { fmt in
                        Text(fmt.displayName).tag(fmt)
                    }
                }

                Picker("Default Resize Mode", selection: $state.defaultResizeMode) {
                    Text("25%").tag(MacResizeMode.percent25)
                    Text("50%").tag(MacResizeMode.percent50)
                    Text("75%").tag(MacResizeMode.percent75)
                    Text("Custom %").tag(MacResizeMode.customPercent)
                    Text("Width × Height").tag(MacResizeMode.exactPixels)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Default Compression Quality")
                        Spacer()
                        Text("\(state.defaultImageQuality)%")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(
                        value: Binding(
                            get: { Double(state.defaultImageQuality) },
                            set: { state.defaultImageQuality = Int($0.rounded()) }
                        ),
                        in: 1...100
                    )
                }
            }

            Section("Metadata & Privacy") {
                Toggle("Preserve EXIF camera & GPS metadata by default", isOn: $state.defaultPreserveExif)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 5. Finder Right-Click Context Menu & Shortcuts Tab

private struct FinderMenuSettingsTab: View {
    @Bindable var state: MacAppState
    @State private var syncConfirmation: String?

    var body: some View {
        Form {
            Section("Finder Right-Click Quick Actions — Image Conversion & Resize") {
                ForEach(FinderQuickActionKind.allCases.filter(\.isImageAction)) { action in
                    Toggle(
                        isOn: Binding(
                            get: { state.enabledFinderQuickActions.contains(action) },
                            set: { state.setFinderQuickActionEnabled(action, enabled: $0) }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(action.menuTitle, systemImage: action.symbolName)
                                .font(.body.weight(.medium))
                            Text(action.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Finder Right-Click Quick Actions — Archives") {
                ForEach(FinderQuickActionKind.allCases.filter { !$0.isImageAction }) { action in
                    Toggle(
                        isOn: Binding(
                            get: { state.enabledFinderQuickActions.contains(action) },
                            set: { state.setFinderQuickActionEnabled(action, enabled: $0) }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(action.menuTitle, systemImage: action.symbolName)
                                .font(.body.weight(.medium))
                            Text(action.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Finder Integration Maintenance & Shortcuts") {
                HStack(spacing: 10) {
                    Button {
                        state.syncFinderQuickActions()
                        syncConfirmation = "Synced \(state.enabledFinderQuickActions.count) Quick Actions to ~/Library/Services"
                    } label: {
                        Label("Install / Refresh Finder Menu", systemImage: "arrow.clockwise")
                    }

                    Button("Show ~/Library/Services") {
                        MacFileService.revealInFinder([FinderQuickActionsManager.defaultServicesDirectory])
                    }

                    Spacer()

                    if let syncConfirmation {
                        Text(syncConfirmation)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                LabeledContent("Quick Look (Files, Images & Inside Archives)", value: "Space  or  ⌘Y")
                LabeledContent("Settings", value: "⌘,")
                LabeledContent("Show in Finder", value: "⇧⌘R")
                LabeledContent("Compress / Extract / Image Studio", value: "⇧⌘K  •  ⇧⌘E  •  ⇧⌘M")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Shared Favorite Rename & Icon Picker Sheet

struct FavoriteEditorSheet: View {
    @Bindable var state: MacAppState
    let favorite: MacSidebarFavorite
    @Environment(\.dismiss) private var dismiss
    @State private var titleText: String = ""
    @State private var selectedSymbol: String = "folder"

    private let symbolChoices = [
        "folder", "star", "house", "menubar.dock.rectangle", "arrow.down.circle",
        "doc.text", "photo.on.rectangle", "film", "music.note", "hammer",
        "briefcase", "externaldrive", "archivebox", "icloud"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Edit Sidebar Favorite", systemImage: selectedSymbol)
                .font(.title3.weight(.bold))

            Form {
                TextField("Display Name", text: $titleText)
                    .textFieldStyle(.roundedBorder)

                LabeledContent("Folder Path") {
                    Text(favorite.standardizedPath)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                LabeledContent("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 7), spacing: 6) {
                        ForEach(symbolChoices, id: \.self) { sym in
                            Button {
                                selectedSymbol = sym
                            } label: {
                                Image(systemName: sym)
                                    .frame(width: 28, height: 28)
                                    .background(
                                        selectedSymbol == sym
                                            ? Color.accentColor.opacity(0.22)
                                            : Color.clear,
                                        in: .rect(cornerRadius: 6)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    state.renameFavorite(id: favorite.id, newTitle: titleText, newSymbol: selectedSymbol)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
        .onAppear {
            titleText = favorite.displayTitle(using: state.strings)
            selectedSymbol = favorite.symbolName
        }
    }
}
