import AppKit
import ArcImageCore
import SwiftUI

struct ArchiveWorkspaceView: View {
    @Bindable var state: MacAppState

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 14) {
                // Top Liquid Glass Mode & Action Bar
                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        Picker("Mode", selection: $state.archiveMode) {
                            Text(state.strings.createArchiveTab).tag(MacArchiveWorkspaceMode.compress)
                            Text(state.strings.exploreArchiveTab).tag(MacArchiveWorkspaceMode.explore)
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 300)

                        Spacer()

                        if state.archiveMode == .compress {
                            Button {
                                pickFilesOrFolders(chooseDirs: false)
                            } label: {
                                Label("Add Files…", systemImage: "doc.badge.plus")
                            }
                            .buttonStyle(.glass)

                            Button {
                                pickFilesOrFolders(chooseDirs: true)
                            } label: {
                                Label("Add Folder…", systemImage: "folder.badge.plus")
                            }
                            .buttonStyle(.glass)
                        } else {
                            Button {
                                pickArchiveToOpen()
                            } label: {
                                Label("Open Archive…", systemImage: "doc.zipper")
                            }
                            .buttonStyle(.glassProminent)
                        }

                        Button {
                            pickDestinationFolder()
                        } label: {
                            Label(state.archiveDestinationDirectory.lastPathComponent, systemImage: "folder")
                        }
                        .buttonStyle(.glass)
                        .help("Destination: \(state.archiveDestinationDirectory.path)")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if !state.recentArchives.isEmpty && !state.isArchiveBusy {
                    RecentArchivesGlassStrip(state: state)
                        .padding(.horizontal, 20)
                }

                if state.isArchiveBusy {
                    ProgressView("Processing archive…")
                        .padding(24)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if state.archiveMode == .compress {
                    CompressQueueTable(state: state, onAddFiles: { pickFilesOrFolders(chooseDirs: false) })
                } else {
                    ExploreArchiveTable(state: state, onOpenArchive: pickArchiveToOpen)
                }
            }

            // Floating Liquid Glass Action Bar
            if !state.isArchiveBusy {
                if state.archiveMode == .compress && !state.sourceURLsToCompress.isEmpty {
                    let totalBytes = state.sourceURLsToCompress.reduce(Int64(0)) {
                        $0 + MacFileService.recursiveFileSize(at: $1)
                    }
                    LiquidGlassFloatingBar {
                        Text("\(state.sourceURLsToCompress.count) item(s) • \(MacByteFormatter.format(totalBytes))")
                            .font(.callout.weight(.semibold))

                        Button("Clear Queue") {
                            state.sourceURLsToCompress.removeAll()
                            state.selectedCompressPaths.removeAll()
                        }
                        .buttonStyle(.glass)

                        Button {
                            state.showCompressionSheet = true
                        } label: {
                            Label("\(state.strings.compressAction)…", systemImage: "archivebox.fill")
                        }
                        .buttonStyle(.glassProminent)
                    }
                    .padding(.bottom, 16)
                } else if state.archiveMode == .explore && !state.archiveEntries.isEmpty {
                    LiquidGlassFloatingBar {
                        Text("\(state.filteredArchiveEntries.count) entries")
                            .font(.callout.weight(.semibold))

                        Button {
                            _ = state.previewArchiveEntry()
                        } label: {
                            Label("\(state.strings.quickLook) (Space)", systemImage: "eye")
                        }
                        .buttonStyle(.glass)

                        if !state.selectedArchiveEntryPaths.isEmpty {
                            Button {
                                state.extractCurrentArchive(onlySelected: true)
                            } label: {
                                Label(
                                    "Extract Selected (\(state.selectedArchiveEntryPaths.count))",
                                    systemImage: "tray.and.arrow.down"
                                )
                            }
                            .buttonStyle(.glass)
                        }

                        Button {
                            state.extractCurrentArchive(onlySelected: false)
                        } label: {
                            Label(state.strings.extractAllAction, systemImage: "archivebox.circle.fill")
                        }
                        .buttonStyle(.glassProminent)
                    }
                    .padding(.bottom, 16)
                }
            }
        }
        .sheet(isPresented: $state.showCompressionSheet) {
            CompressionSettingsSheet(state: state, onPickDestination: pickDestinationFolder)
        }
        .sheet(
            isPresented: Binding(
                get: { state.pendingPasswordArchiveURL != nil },
                set: { if !$0 { state.pendingPasswordArchiveURL = nil } }
            )
        ) {
            ArchivePasswordSheet(state: state)
        }
        .onAppear {
            state.pruneMissingRecents()
        }
    }

    private func pickFilesOrFolders(chooseDirs: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !chooseDirs
        panel.canChooseDirectories = chooseDirs
        panel.allowsMultipleSelection = true
        panel.prompt = "Add to Archive"
        if panel.runModal() == .OK {
            state.addSourcesToCompress(panel.urls)
        }
    }

    private func pickArchiveToOpen() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Inspect Archive"
        if panel.runModal() == .OK, let url = panel.url {
            state.openArchiveForExploration(url)
        }
    }

    private func pickDestinationFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Destination"
        if panel.runModal() == .OK, let url = panel.url {
            state.archiveDestinationDirectory = url
        }
    }
}

private struct CompressQueueTable: View {
    @Bindable var state: MacAppState
    let onAddFiles: () -> Void

    var body: some View {
        if state.sourceURLsToCompress.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "doc.zipper")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(state.strings.createArchiveTab)
                    .font(.title3.weight(.bold))
                Text("Add files or folders, use Finder Quick Actions, or drag items directly into this window.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
                Button("Add Files…", action: onAddFiles)
                    .buttonStyle(.glassProminent)
            }
            .padding(34)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(selection: $state.selectedCompressPaths) {
                ForEach(state.sourceURLsToCompress, id: \.path) { url in
                    let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    let size = MacFileService.recursiveFileSize(at: url)
                    HStack(spacing: 12) {
                        MacThumbnailView(
                            url: url,
                            kind: MacFileKind.classify(url: url, isDirectory: isDir),
                            size: 28
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(url.lastPathComponent)
                                .font(.body.weight(.medium))
                            Text(url.deletingLastPathComponent().path)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(MacByteFormatter.format(size))
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)

                        Button {
                            state.sourceURLsToCompress.removeAll { $0.path == url.path }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                    .tag(url.path)
                }
            }
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 16)
            .padding(.bottom, 78)
        }
    }
}

private struct ExploreArchiveTable: View {
    @Bindable var state: MacAppState
    let onOpenArchive: () -> Void

    var body: some View {
        if state.archiveEntries.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "archivebox")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(state.strings.exploreArchiveTab)
                    .font(.title3.weight(.bold))
                Text("Inspect .zip, .7z, .rar, .tar.gz, .tar.bz2, .tar.xz, .gz, .bz2, and .xz archives without full extraction.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                Button("Open Archive…", action: onOpenArchive)
                    .buttonStyle(.glassProminent)
            }
            .padding(34)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Table(state.filteredArchiveEntries, selection: $state.selectedArchiveEntryPaths) {
                TableColumn("Entry") { entry in
                    HStack(spacing: 8) {
                        Image(systemName: entry.isDirectory ? "folder.fill" : "doc.fill")
                            .foregroundStyle(entry.isDirectory ? .blue : .secondary)
                        Text(entry.name)
                            .lineLimit(1)
                        if entry.isEncrypted {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .width(min: 180, ideal: 250)

                TableColumn("Internal Path") { entry in
                    Text(entry.path)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .width(min: 180, ideal: 260)

                TableColumn("Unpacked") { entry in
                    Text(entry.isDirectory ? "—" : MacByteFormatter.format(entry.uncompressedSize))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .width(min: 90, ideal: 110)
            }
            .contextMenu(forSelectionType: MacArchiveEntry.ID.self) { ids in
                if let firstPath = ids.first {
                    Button("\(state.strings.quickLook) (Space)") {
                        state.selectedArchiveEntryPaths = ids
                        _ = state.previewArchiveEntry(firstPath)
                    }
                    Button("Extract Selected (\(ids.count))") {
                        state.selectedArchiveEntryPaths = ids
                        state.extractCurrentArchive(onlySelected: true)
                    }
                }
            } primaryAction: { ids in
                if let firstPath = ids.first {
                    state.selectedArchiveEntryPaths = ids
                    _ = state.previewArchiveEntry(firstPath)
                }
            }
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 16)
            .padding(.bottom, 78)
        }
    }
}

// MARK: - Compression Settings & Password Sheets

private struct CompressionSettingsSheet: View {
    @Bindable var state: MacAppState
    let onPickDestination: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "archivebox.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("Compression Settings")
                    .font(.title3.weight(.bold))
                Spacer()
            }

            Form {
                LabeledContent("Archive Name") {
                    HStack {
                        TextField("Archive Name", text: $state.compressionConfig.archiveBaseName)
                            .textFieldStyle(.roundedBorder)
                        Text(".\(state.compressionConfig.format.fileExtension)")
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent("Destination") {
                    HStack {
                        Text(state.archiveDestinationDirectory.path)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Choose…", action: onPickDestination)
                    }
                }

                Picker("Archive Format", selection: $state.compressionConfig.format) {
                    ForEach(MacArchiveFormat.compressibleFormats) { fmt in
                        Text(fmt.displayName).tag(fmt)
                    }
                }

                Picker("Compression Level", selection: $state.compressionConfig.level) {
                    Text("Store").tag(MacCompressionLevel.store)
                    Text("Fast").tag(MacCompressionLevel.fast)
                    Text("Normal").tag(MacCompressionLevel.normal)
                    Text("Maximum").tag(MacCompressionLevel.maximum)
                }
                .pickerStyle(.segmented)

                if state.compressionConfig.format.supportsPasswordEncryption {
                    SecureField("Password (Optional)", text: $state.compressionConfig.password)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") {
                    state.showCompressionSheet = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Compress Now") {
                    state.runCompression()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 480)
    }
}

private struct ArchivePasswordSheet: View {
    @Bindable var state: MacAppState
    @State private var enteredPassword = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Encrypted Archive", systemImage: "lock.shield.fill")
                .font(.title3.weight(.bold))

            if let url = state.pendingPasswordArchiveURL {
                Text("Enter the password required to unlock “\(url.lastPathComponent)”.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            SecureField("Archive Password", text: $enteredPassword)
                .textFieldStyle(.roundedBorder)

            if let err = state.passwordErrorText {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    state.pendingPasswordArchiveURL = nil
                }
                .keyboardShortcut(.cancelAction)

                Button("Unlock") {
                    state.submitArchivePassword(enteredPassword)
                }
                .buttonStyle(.borderedProminent)
                .disabled(enteredPassword.isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 400)
    }
}

// MARK: - Recent Archives Liquid Glass Strip

private struct RecentArchivesGlassStrip: View {
    @Bindable var state: MacAppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Recent Archives", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("\(state.recentArchives.count)")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: .capsule)

                Spacer()

                Button("Clear") {
                    withAnimation(.snappy) {
                        state.clearRecentArchives()
                    }
                }
                .font(.caption.weight(.medium))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(state.recentArchives) { item in
                        let isActive = state.archiveMode == .explore && state.currentArchiveURL == item.url
                        HStack(spacing: 10) {
                            Image(systemName: "doc.zipper")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 30, height: 30)
                                .background(Color.accentColor.opacity(0.14), in: .rect(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.callout.weight(.semibold))
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                HStack(spacing: 5) {
                                    Text(item.formatLabel)
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.accentColor.opacity(0.16), in: .capsule)

                                    Text(item.action.rawValue)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)

                                    Text("• \(MacByteFormatter.format(item.sizeBytes))")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: 195, alignment: .leading)

                            Button {
                                withAnimation(.snappy) {
                                    state.removeRecentArchive(id: item.id)
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove from Recents")
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isActive ? Color.accentColor : Color.clear, lineWidth: 1.5)
                        )
                        .contentShape(.rect)
                        .onTapGesture {
                            state.openArchiveForExploration(item.url)
                        }
                        .contextMenu {
                            Button("Inspect in Archive Manager") {
                                state.openArchiveForExploration(item.url)
                            }
                            Button("Extract All") {
                                state.openArchiveForExploration(item.url, autoExtractAll: true)
                            }
                            Button(state.strings.quickLook) {
                                state.quickLookURL = item.url
                            }
                            Button(state.strings.revealInFinder) {
                                MacFileService.revealInFinder([item.url])
                            }
                            Divider()
                            Button("Remove from Recents", role: .destructive) {
                                state.removeRecentArchive(id: item.id)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}
