import AppKit
import ArcImageCore
import ImageIO
import SwiftUI

struct FilesWorkspaceView: View {
    @Bindable var state: MacAppState

    private let gridColumns = [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 14)]

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 12) {
                BreadcrumbGlassBar(
                    directory: state.currentDirectory,
                    itemCount: state.filteredFileEntries.count,
                    onSelectURL: { state.openDirectory($0) },
                    onRefresh: { state.reloadCurrentDirectory() }
                )
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if state.filteredFileEntries.isEmpty {
                    EmptyDirectoryGlassState(
                        isSearching: !state.fileSearchQuery.isEmpty,
                        onClearSearch: { state.fileSearchQuery = "" }
                    )
                } else if state.filesGridView {
                    ScrollView {
                        LazyVGrid(columns: gridColumns, spacing: 14) {
                            ForEach(state.filteredFileEntries) { entry in
                                MacFileGridTile(
                                    entry: entry,
                                    isSelected: state.selectedFileIDs.contains(entry.id),
                                    strings: state.strings,
                                    onSelect: { cmdPressed in
                                        if cmdPressed {
                                            if state.selectedFileIDs.contains(entry.id) {
                                                state.selectedFileIDs.remove(entry.id)
                                            } else {
                                                state.selectedFileIDs.insert(entry.id)
                                            }
                                        } else {
                                            state.selectedFileIDs = [entry.id]
                                        }
                                    },
                                    onDoubleClick: { state.activateFileEntry(entry) },
                                    onQuickLook: { state.quickLookURL = entry.url },
                                    onCompress: { state.prepareCompression(from: [entry.url]) },
                                    onEditImage: { state.routeImagesToStudio([entry.url]) },
                                    onTrash: {
                                        state.selectedFileIDs = [entry.id]
                                        state.moveSelectedFilesToTrash()
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, state.selectedFileIDs.isEmpty ? 24 : 88)
                    }
                } else {
                    Table(state.filteredFileEntries, selection: $state.selectedFileIDs) {
                        TableColumn("Name") { entry in
                            HStack(spacing: 10) {
                                MacThumbnailView(url: entry.url, kind: entry.kind, size: 24)
                                Text(entry.name)
                                    .lineLimit(1)
                            }
                            .contextMenu {
                                FileEntryContextMenu(
                                    entry: entry,
                                    strings: state.strings,
                                    onOpen: { state.activateFileEntry(entry) },
                                    onQuickLook: { state.quickLookURL = entry.url },
                                    onCompress: { state.prepareCompression(from: [entry.url]) },
                                    onEditImage: { state.routeImagesToStudio([entry.url]) },
                                    onTrash: {
                                        state.selectedFileIDs = [entry.id]
                                        state.moveSelectedFilesToTrash()
                                    }
                                )
                            }
                        }
                        .width(min: 220, ideal: 320)

                        TableColumn("Size") { entry in
                            Text(entry.isDirectory ? "\(entry.childCount) items" : MacByteFormatter.format(entry.sizeBytes))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .width(min: 90, ideal: 110)

                        TableColumn("Date Modified") { entry in
                            Text(entry.modifiedDate.formatted(date: .abbreviated, time: .shortened))
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 140, ideal: 170)

                        TableColumn("Kind") { entry in
                            Text(entry.kind.rawValue.capitalized)
                                .foregroundStyle(.secondary)
                        }
                        .width(min: 80, ideal: 100)
                    }
                    .contextMenu(forSelectionType: MacFileEntry.ID.self) { ids in
                        let entries = state.fileEntries.filter { ids.contains($0.id) }
                        if let first = entries.first {
                            Button("Open") { state.activateFileEntry(first) }
                            Button(state.strings.quickLook) { state.quickLookURL = first.url }
                            Button(state.strings.revealInFinder) {
                                MacFileService.revealInFinder(entries.map(\.url))
                            }
                            Divider()
                            Button(state.strings.compressAction) {
                                state.prepareCompression(from: entries.map(\.url))
                            }
                            if entries.contains(where: { $0.kind == .image }) {
                                Button(state.strings.editImagesAction) {
                                    state.routeImagesToStudio(entries.filter { $0.kind == .image }.map(\.url))
                                }
                            }
                            Divider()
                            Button(state.strings.moveToTrash, role: .destructive) {
                                state.selectedFileIDs = ids
                                state.moveSelectedFilesToTrash()
                            }
                        }
                    } primaryAction: { ids in
                        if let id = ids.first, let entry = state.fileEntries.first(where: { $0.id == id }) {
                            state.activateFileEntry(entry)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 16)
                    .padding(.bottom, state.selectedFileIDs.isEmpty ? 12 : 76)
                }
            }

            if !state.selectedFileIDs.isEmpty {
                let selectedEntries = state.selectedFileEntries
                LiquidGlassFloatingBar {
                    Text("\(selectedEntries.count) selected")
                        .font(.callout.weight(.semibold))

                    Button("Clear") {
                        state.selectedFileIDs.removeAll()
                    }
                    .buttonStyle(.glass)

                    Button {
                        MacFileService.revealInFinder(selectedEntries.map(\.url))
                    } label: {
                        Label(state.strings.revealInFinder, systemImage: "folder")
                    }
                    .buttonStyle(.glass)

                    if let first = selectedEntries.first {
                        Button {
                            state.quickLookURL = first.url
                        } label: {
                            Label(state.strings.quickLook, systemImage: "eye")
                        }
                        .buttonStyle(.glass)
                    }

                    if selectedEntries.contains(where: { $0.kind == .image }) {
                        Button {
                            state.routeImagesToStudio(
                                selectedEntries.filter { $0.kind == .image }.map(\.url)
                            )
                        } label: {
                            Label(state.strings.editImagesAction, systemImage: "photo.on.rectangle.angled")
                        }
                        .buttonStyle(.glass)
                    }

                    Button {
                        state.prepareCompression(from: selectedEntries.map(\.url))
                    } label: {
                        Label(state.strings.compressAction, systemImage: "doc.zipper")
                    }
                    .buttonStyle(.glassProminent)
                }
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

// MARK: - Breadcrumb Liquid Glass Bar

private struct BreadcrumbGlassBar: View {
    let directory: URL
    let itemCount: Int
    let onSelectURL: (URL) -> Void
    let onRefresh: () -> Void

    var body: some View {
        let crumbs = MacFileService.breadcrumbs(for: directory)
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(crumbs.enumerated()), id: \.element.url.path) { index, crumb in
                            if index > 0 {
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            Button {
                                onSelectURL(crumb.url)
                            } label: {
                                Text(crumb.name)
                                    .font(.callout.weight(index == crumbs.count - 1 ? .semibold : .regular))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            .background(
                                index == crumbs.count - 1
                                    ? Color.accentColor.opacity(0.14)
                                    : Color.clear,
                                in: .capsule
                            )
                        }
                    }
                }

                Spacer(minLength: 8)

                Text("\(itemCount) items")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
                .help("Refresh Folder")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .glassEffect(.regular, in: .capsule)
        }
    }
}

// MARK: - Grid Tile & Thumbnail

private struct MacFileGridTile: View {
    let entry: MacFileEntry
    let isSelected: Bool
    let strings: ArcStrings
    let onSelect: (Bool) -> Void
    let onDoubleClick: () -> Void
    let onQuickLook: () -> Void
    let onCompress: () -> Void
    let onEditImage: () -> Void
    let onTrash: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                MacThumbnailView(url: entry.url, kind: entry.kind, size: 88)
                    .frame(maxWidth: .infinity)
                    .frame(height: 98)
                    .background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 14))

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .background(.white, in: .circle)
                        .padding(6)
                }
            }

            Text(entry.name)
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)

            Text(entry.isDirectory ? "\(entry.childCount) items" : MacByteFormatter.format(entry.sizeBytes))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(10)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
        )
        .onTapGesture(count: 2) {
            onDoubleClick()
        }
        .simultaneousGesture(
            TapGesture(count: 1).onEnded {
                let cmd = NSEvent.modifierFlags.contains(.command)
                onSelect(cmd)
            }
        )
        .contextMenu {
            FileEntryContextMenu(
                entry: entry,
                strings: strings,
                onOpen: onDoubleClick,
                onQuickLook: onQuickLook,
                onCompress: onCompress,
                onEditImage: onEditImage,
                onTrash: onTrash
            )
        }
    }
}

private struct FileEntryContextMenu: View {
    let entry: MacFileEntry
    let strings: ArcStrings
    let onOpen: () -> Void
    let onQuickLook: () -> Void
    let onCompress: () -> Void
    let onEditImage: () -> Void
    let onTrash: () -> Void

    var body: some View {
        Button("Open", action: onOpen)
        Button(strings.quickLook, action: onQuickLook)
        Button(strings.revealInFinder) {
            MacFileService.revealInFinder([entry.url])
        }
        if !entry.isDirectory {
            ShareLink(item: entry.url) {
                Label("Share…", systemImage: "square.and.arrow.up")
            }
        }
        Divider()
        Button(strings.compressAction, action: onCompress)
        if entry.kind == .image {
            Button(strings.editImagesAction, action: onEditImage)
        }
        Divider()
        Button(strings.moveToTrash, role: .destructive, action: onTrash)
    }
}

struct MacThumbnailView: View {
    let url: URL
    let kind: MacFileKind
    let size: CGFloat
    @State private var thumbnail: NSImage?

    var body: some View {
        Group {
            if let thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: min(10, size * 0.18)))
            } else {
                FileKindIconBadge(kind: kind, size: size)
            }
        }
        .frame(width: size, height: size)
        .task(id: url.path) {
            if kind == .image {
                let targetPx = Int(max(96, size * 2))
                let loaded = await Task.detached { () -> NSImage? in
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceThumbnailMaxPixelSize: targetPx,
                        kCGImageSourceCreateThumbnailWithTransform: true
                    ]
                    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                          let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
                        return nil
                    }
                    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                }.value
                self.thumbnail = loaded
            } else {
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                icon.size = NSSize(width: size, height: size)
                self.thumbnail = icon
            }
        }
    }
}

private struct EmptyDirectoryGlassState: View {
    let isSearching: Bool
    let onClearSearch: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: isSearching ? "magnifyingglass" : "folder")
                .font(.system(size: 40, weight: .medium))
                .foregroundStyle(.secondary)
            Text(isSearching ? "No matching files" : "This folder is empty")
                .font(.title3.weight(.semibold))
            if isSearching {
                Button("Clear Search", action: onClearSearch)
                    .buttonStyle(.glass)
            }
        }
        .padding(32)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
