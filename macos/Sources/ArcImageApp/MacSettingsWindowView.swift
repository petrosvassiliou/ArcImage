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

            UpdatesSettingsTab(state: state)
                .tabItem {
                    Label("Updates", systemImage: "arrow.triangle.2.circlepath.circle")
                }
        }
        .frame(width: 620, height: 510)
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

// MARK: - 6. Apple-Compliant Updates Tab & Modal Update Sheet

private struct UpdatesSettingsTab: View {
    @Bindable var state: MacAppState

    var body: some View {
        Form {
            Section("Software Update Status") {
                LabeledContent("Installed Version") {
                    Text("v\(state.currentVersionName)")
                        .font(.body.monospacedDigit().weight(.medium))
                }

                MacUpdateStatusRow(state: state)
            }

            Section("Automatic Update Preferences") {
                Toggle("Check for updates automatically on launch", isOn: $state.autoCheckUpdates)
                Toggle("Include Beta pre-releases", isOn: $state.includeBetaUpdates)
                    .onChange(of: state.includeBetaUpdates) { _, _ in
                        if state.updateStatus != .idle {
                            state.checkForUpdatesManually()
                        }
                    }
            }

            Section("macOS Security & App Store Compliance") {
                Label {
                    Text(
                        MacUpdateService.isMacAppStoreBuild()
                            ? "This build is managed exclusively by the Mac App Store (Apple Review Guideline 2.5.2)."
                            : "Direct downloads open verified GitHub Release .dmg packages so macOS Gatekeeper & XProtect validate signatures before installation."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.green)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct MacUpdateSheetView: View {
    @Bindable var state: MacAppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                MacBrandEmblem(size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text("ArcImage Software Update")
                        .font(.title3.weight(.bold))
                    Text("Installed version: v\(state.currentVersionName)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            MacUpdateStatusRow(state: state)
                .padding(14)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Check for updates automatically", isOn: $state.autoCheckUpdates)
                Toggle("Include Beta pre-releases", isOn: $state.includeBetaUpdates)
                    .onChange(of: state.includeBetaUpdates) { _, _ in
                        state.checkForUpdatesManually()
                    }
            }
            .font(.callout)

            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(.green)
                Text(
                    MacUpdateService.isMacAppStoreBuild()
                        ? "Managed exclusively via Mac App Store."
                        : "Verified via macOS Gatekeeper & XProtect — no background self-patching."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            HStack {
                Button("Check Again") {
                    state.checkForUpdatesManually()
                }
                .disabled(state.updateStatus == .checking)

                Spacer()

                if case .updateAvailable(let info) = state.updateStatus {
                    Button {
                        MacUpdateService.openVerifiedUpdate(info)
                        dismiss()
                    } label: {
                        Label(
                            info.dmgDownloadURL != nil ? "Download Verified .DMG" : "Open Release Page",
                            systemImage: "arrow.down.circle.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                } else if case .managedByMacAppStore = state.updateStatus {
                    Button("Open Mac App Store") {
                        MacUpdateService.openMacAppStoreUpdates()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }

                Button("Close") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 480)
        .onAppear {
            if state.updateStatus == .idle {
                state.checkForUpdatesManually()
            }
        }
    }
}

private struct MacUpdateStatusRow: View {
    @Bindable var state: MacAppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch state.updateStatus {
            case .idle:
                HStack {
                    Label("Ready to check for updates", systemImage: "arrow.triangle.2.circlepath")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Check Now") {
                        state.checkForUpdatesManually()
                    }
                }

            case .checking:
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Checking GitHub Releases…")
                        .foregroundStyle(.secondary)
                }

            case .upToDate(let current):
                HStack {
                    Label("ArcImage v\(current) is up to date", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.body.weight(.medium))
                    Spacer()
                    Button("Check Again") {
                        state.checkForUpdatesManually()
                    }
                }

            case .managedByMacAppStore:
                HStack {
                    Label("Updates are delivered through the Mac App Store", systemImage: "bag.fill")
                        .font(.body.weight(.medium))
                    Spacer()
                    Button("Open App Store") {
                        MacUpdateService.openMacAppStoreUpdates()
                    }
                }

            case .updateAvailable(let info):
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(
                            "New \(info.isPrerelease ? "Beta " : "")Release Available: v\(info.latestVersion)",
                            systemImage: "sparkles"
                        )
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        Spacer()
                        Button {
                            MacUpdateService.openVerifiedUpdate(info)
                        } label: {
                            Text(info.dmgDownloadURL != nil ? "Download .DMG" : "View Release")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if !info.releaseNotes.isEmpty {
                        ScrollView {
                            Text(info.releaseNotes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 90)
                    }
                }

            case .failed(let message):
                HStack {
                    Label("Update check failed: \(message)", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.callout)
                    Spacer()
                    Button("Retry") {
                        state.checkForUpdatesManually()
                    }
                }
            }
        }
    }
}
