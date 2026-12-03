import AppKit
import ArcImageCore
import SwiftUI
import UniformTypeIdentifiers

struct ImageStudioWorkspaceView: View {
    @Bindable var state: MacAppState

    private let gridColumns = [GridItem(.adaptive(minimum: 195, maximum: 245), spacing: 16)]

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 14) {
                // Top Liquid Glass Action Bar
                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        Button {
                            pickImages()
                        } label: {
                            Label("Add Images…", systemImage: "photo.badge.plus")
                        }
                        .buttonStyle(.glassProminent)

                        Button {
                            pickOutputFolder()
                        } label: {
                            Label(state.imageDestinationDirectory.lastPathComponent, systemImage: "folder")
                        }
                        .buttonStyle(.glass)
                        .help("Output Folder: \(state.imageDestinationDirectory.path)")

                        Spacer()

                        if !state.imageBatchItems.isEmpty {
                            Button("Select All") {
                                state.selectedImageIDs = Set(state.imageBatchItems.map(\.id))
                            }
                            .buttonStyle(.glass)

                            Button("Clear Batch") {
                                state.imageBatchItems.removeAll()
                                state.selectedImageIDs.removeAll()
                            }
                            .buttonStyle(.glass)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if !state.recentImages.isEmpty && !state.isImageBatchBusy {
                    RecentImagesGlassStrip(state: state)
                        .padding(.horizontal, 20)
                }

                if state.isImageBatchBusy {
                    VStack(spacing: 12) {
                        ProgressView(value: state.imageProgressFraction)
                            .frame(width: 280)
                        Text("Processing batch (\(Int(state.imageProgressFraction * 100))%)…")
                            .font(.callout.weight(.medium))
                    }
                    .padding(28)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if state.imageBatchItems.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                        Text("Batch Resize & Convert Images")
                            .font(.title3.weight(.bold))
                        Text("Drop JPG, PNG, HEIC, WebP, GIF, TIFF, or BMP images here, or use Finder Quick Actions.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 420)
                        Button("Choose Images…", action: pickImages)
                            .buttonStyle(.glassProminent)
                    }
                    .padding(36)
                    .glassEffect(.regular, in: .rect(cornerRadius: 26))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: gridColumns, spacing: 16) {
                            ForEach(state.imageBatchItems) { item in
                                MacImageBatchCard(
                                    item: item,
                                    config: state.imageConfig,
                                    isSelected: state.selectedImageIDs.contains(item.id),
                                    revealLabel: state.strings.revealInFinder,
                                    quickLookLabel: state.strings.quickLook,
                                    onSelectSingle: { cmdPressed in
                                        if cmdPressed {
                                            if state.selectedImageIDs.contains(item.id) {
                                                state.selectedImageIDs.remove(item.id)
                                            } else {
                                                state.selectedImageIDs.insert(item.id)
                                            }
                                        } else {
                                            state.selectedImageIDs = [item.id]
                                        }
                                    },
                                    onToggleSelect: {
                                        if state.selectedImageIDs.contains(item.id) {
                                            state.selectedImageIDs.remove(item.id)
                                        } else {
                                            state.selectedImageIDs.insert(item.id)
                                        }
                                    },
                                    onQuickLook: {
                                        state.quickLookURL = item.actualOutputURL ?? item.url
                                    },
                                    onRemove: {
                                        state.imageBatchItems.removeAll { $0.id == item.id }
                                        state.selectedImageIDs.remove(item.id)
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 92)
                    }
                }
            }

            if !state.isImageBatchBusy && !state.imageBatchItems.isEmpty {
                let active = state.selectedImageIDs.isEmpty
                    ? state.imageBatchItems
                    : state.imageBatchItems.filter { state.selectedImageIDs.contains($0.id) }
                let origTotal = active.reduce(Int64(0)) { $0 + $1.originalSizeBytes }
                let outTotal = active.reduce(Int64(0)) {
                    $0 + ($1.actualOutputBytes ?? state.imageConfig.estimateOutputBytes(for: $1))
                }

                LiquidGlassFloatingBar {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            "\(MacByteFormatter.format(origTotal)) → \(MacByteFormatter.format(outTotal)) (\(MacByteFormatter.formatDelta(original: origTotal, output: outTotal)))"
                        )
                        .font(.callout.weight(.semibold))
                        Text("\(state.imageConfig.outputFormat.displayName) • \(state.imageConfig.quality)% quality")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        state.runImageBatch()
                    } label: {
                        Label(state.strings.convertImagesButton(active.count), systemImage: "wand.and.stars")
                    }
                    .buttonStyle(.glassProminent)
                }
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            state.pruneMissingRecents()
        }
    }

    private func pickImages() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.prompt = "Add Images"
        if panel.runModal() == .OK {
            state.routeImagesToStudio(panel.urls)
        }
    }

    private func pickOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Output Folder"
        if panel.runModal() == .OK, let url = panel.url {
            state.imageDestinationDirectory = url
        }
    }
}

private struct MacImageBatchCard: View {
    let item: MacImageBatchItem
    let config: MacImageProcessConfig
    let isSelected: Bool
    let revealLabel: String
    let quickLookLabel: String
    let onSelectSingle: (Bool) -> Void
    let onToggleSelect: () -> Void
    let onQuickLook: () -> Void
    let onRemove: () -> Void

    var body: some View {
        let (targetW, targetH) = config.targetDimensions(
            originalWidth: item.originalWidth,
            originalHeight: item.originalHeight
        )
        let outW = item.outputWidth ?? targetW
        let outH = item.outputHeight ?? targetH
        let comparedBytes = item.actualOutputBytes ?? config.estimateOutputBytes(for: item)

        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                MacThumbnailView(url: item.actualOutputURL ?? item.url, kind: .image, size: 124)
                    .frame(maxWidth: .infinity)
                    .frame(height: 132)
                    .background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 14))

                HStack {
                    Button(action: onToggleSelect) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.accentColor : .white)
                            .shadow(radius: 2)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(config.outputFormat.displayName)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: .capsule)
                }
                .padding(8)
            }

            Text(item.name)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)

            Text("\(item.originalWidth)×\(item.originalHeight) → \(outW)×\(outH)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)

            HStack {
                Text(
                    "\(MacByteFormatter.format(item.originalSizeBytes)) → \(MacByteFormatter.format(comparedBytes)) (\(MacByteFormatter.formatDelta(original: item.originalSizeBytes, output: comparedBytes)))"
                )
                .font(.caption2.weight(.semibold))
                .foregroundStyle(item.actualOutputBytes != nil ? .green : Color.accentColor)
                .lineLimit(1)

                Spacer()

                if let outURL = item.actualOutputURL {
                    Button {
                        MacFileService.revealInFinder([outURL])
                    } label: {
                        Image(systemName: "folder")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .help(revealLabel)
                }
            }
        }
        .padding(10)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
        )
        .onTapGesture(count: 2) {
            onQuickLook()
        }
        .simultaneousGesture(
            TapGesture(count: 1).onEnded {
                let cmd = NSEvent.modifierFlags.contains(.command)
                onSelectSingle(cmd)
            }
        )
        .contextMenu {
            Button(quickLookLabel, action: onQuickLook)
            Button(revealLabel) {
                MacFileService.revealInFinder([item.actualOutputURL ?? item.url])
            }
            ShareLink(item: item.actualOutputURL ?? item.url) {
                Label("Share…", systemImage: "square.and.arrow.up")
            }
            Divider()
            Button("Remove from Batch", role: .destructive, action: onRemove)
        }
    }
}

// MARK: - Recent Pictures Liquid Glass Strip

private struct RecentImagesGlassStrip: View {
    @Bindable var state: MacAppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Label("Recent Pictures", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("\(state.recentImages.count)")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: .capsule)

                Spacer()

                Button {
                    state.loadAllRecentImagesIntoBatch()
                } label: {
                    Label("Add All", systemImage: "plus.rectangle.on.rectangle")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.glass)

                Button("Clear") {
                    withAnimation(.snappy) {
                        state.clearRecentImages()
                    }
                }
                .font(.caption.weight(.medium))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(state.recentImages) { item in
                        let inBatch = state.imageBatchItems.contains { $0.id == item.standardizedPath }
                        HStack(spacing: 9) {
                            MacThumbnailView(url: item.url, kind: .image, size: 38)
                                .frame(width: 40, height: 40)
                                .background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 9))
                                .clipShape(.rect(cornerRadius: 9))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.callout.weight(.semibold))
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                HStack(spacing: 5) {
                                    Text(item.action.rawValue)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(item.action == .converted ? .green : Color.accentColor)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(
                                            (item.action == .converted ? Color.green : Color.accentColor).opacity(0.14),
                                            in: .capsule
                                        )

                                    if item.width > 0 && item.height > 0 {
                                        Text("\(item.width)×\(item.height)")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }

                                    Text("• \(MacByteFormatter.format(item.sizeBytes))")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: 195, alignment: .leading)

                            Button {
                                withAnimation(.snappy) {
                                    state.removeRecentImage(id: item.id)
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove from Recents")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(inBatch ? Color.accentColor : Color.clear, lineWidth: 1.5)
                        )
                        .contentShape(.rect)
                        .onTapGesture(count: 2) {
                            state.quickLookURL = item.url
                        }
                        .simultaneousGesture(
                            TapGesture(count: 1).onEnded {
                                state.routeImagesToStudio([item.url])
                            }
                        )
                        .contextMenu {
                            Button("Add to Batch") {
                                state.routeImagesToStudio([item.url])
                            }
                            Button(state.strings.quickLook) {
                                state.quickLookURL = item.url
                            }
                            Button(state.strings.revealInFinder) {
                                MacFileService.revealInFinder([item.url])
                            }
                            Divider()
                            Button("Remove from Recents", role: .destructive) {
                                state.removeRecentImage(id: item.id)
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
