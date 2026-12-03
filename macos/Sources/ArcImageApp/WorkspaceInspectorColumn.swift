import AppKit
import ArcImageCore
import SwiftUI

struct WorkspaceInspectorColumn: View {
    @Bindable var state: MacAppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch state.activeWorkspace {
                case .files:
                    FilesInspectorContent(state: state)
                case .archiveManager:
                    ArchiveInspectorContent(state: state)
                case .imageStudio:
                    ImageStudioInspectorContent(state: state)
                }
            }
            .padding(16)
        }
    }
}

// MARK: - Files Inspector

private struct FilesInspectorContent: View {
    @Bindable var state: MacAppState

    var body: some View {
        Text("Finder Inspector")
            .font(.headline)

        if let entry = state.selectedFileEntries.first {
            VStack(alignment: .leading, spacing: 12) {
                MacThumbnailView(url: entry.url, kind: entry.kind, size: 120)
                    .frame(maxWidth: .infinity)
                    .frame(height: 136)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 16))

                Text(entry.name)
                    .font(.title3.weight(.bold))
                    .lineLimit(2)

                LabeledContent("Kind", value: entry.kind.rawValue.capitalized)
                LabeledContent(
                    "Size",
                    value: entry.isDirectory
                        ? "\(entry.childCount) items"
                        : MacByteFormatter.format(entry.sizeBytes)
                )
                LabeledContent(
                    "Modified",
                    value: entry.modifiedDate.formatted(date: .abbreviated, time: .shortened)
                )

                Text(entry.url.path)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)

                Divider()

                Button {
                    state.activateFileEntry(entry)
                } label: {
                    Label("Open", systemImage: "arrow.up.right.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)

                HStack(spacing: 8) {
                    Button {
                        state.quickLookURL = entry.url
                    } label: {
                        Label(state.strings.quickLook, systemImage: "eye")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)

                    Button {
                        MacFileService.revealInFinder([entry.url])
                    } label: {
                        Label("Finder", systemImage: "folder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }

                Button {
                    state.prepareCompression(from: state.selectedFileEntries.map(\.url))
                } label: {
                    Label(state.strings.compressAction, systemImage: "doc.zipper")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(state.currentDirectory.lastPathComponent, systemImage: "folder.fill")
                    .font(.title3.weight(.semibold))
                Text("\(state.filteredFileEntries.count) visible items")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(state.currentDirectory.path)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Button {
                    MacFileService.revealInFinder([state.currentDirectory])
                } label: {
                    Label(state.strings.revealInFinder, systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.glass)
                .padding(.top, 4)
            }
        }
    }
}

// MARK: - Archive Inspector

private struct ArchiveInspectorContent: View {
    @Bindable var state: MacAppState

    var body: some View {
        Text("Archive Info")
            .font(.headline)

        if state.archiveMode == .explore, let url = state.currentArchiveURL {
            let unpacked = state.archiveEntries.reduce(Int64(0)) { $0 + max(0, $1.uncompressedSize) }
            let packed = MacFileService.recursiveFileSize(at: url)
            let encrypted = state.archiveEntries.contains(where: \.isEncrypted)

            VStack(alignment: .leading, spacing: 12) {
                Label(url.lastPathComponent, systemImage: "doc.zipper")
                    .font(.title3.weight(.bold))

                LabeledContent("Archive Size", value: MacByteFormatter.format(packed))
                LabeledContent("Unpacked Total", value: MacByteFormatter.format(unpacked))
                LabeledContent("Entries", value: "\(state.archiveEntries.count)")
                LabeledContent("Encryption", value: encrypted ? "Password Protected" : "None")

                Button {
                    MacFileService.revealInFinder([url])
                } label: {
                    Label(state.strings.revealInFinder, systemImage: "folder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)

                if let entry = state.selectedArchiveEntry {
                    Divider()

                    Text("Selected Entry")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text(entry.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(2)

                    Text(entry.path)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)

                    if !entry.isDirectory {
                        LabeledContent("Entry Size", value: MacByteFormatter.format(entry.uncompressedSize))
                    }

                    Button {
                        _ = state.previewArchiveEntry(entry.path)
                    } label: {
                        Label("\(state.strings.quickLook) (Space)", systemImage: "eye")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)

                    Button {
                        state.extractCurrentArchive(onlySelected: true)
                    } label: {
                        Label("Extract Selected", systemImage: "tray.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }
            }
        } else if state.archiveMode == .compress, !state.sourceURLsToCompress.isEmpty {
            let total = state.sourceURLsToCompress.reduce(Int64(0)) {
                $0 + MacFileService.recursiveFileSize(at: $1)
            }
            VStack(alignment: .leading, spacing: 10) {
                LabeledContent("Queued Items", value: "\(state.sourceURLsToCompress.count)")
                LabeledContent("Original Size", value: MacByteFormatter.format(total))
                LabeledContent("Format", value: ".\(state.compressionConfig.format.fileExtension)")
                LabeledContent("Destination", value: state.archiveDestinationDirectory.lastPathComponent)
            }
        } else {
            Text("Open an archive or add files to inspect compression metrics and encryption status.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Image Studio Native Controls Inspector

private struct ImageStudioInspectorContent: View {
    @Bindable var state: MacAppState

    var body: some View {
        Text("Transformation Controls")
            .font(.headline)

        if !state.imageBatchItems.isEmpty {
            let orig = state.imageBatchItems.reduce(Int64(0)) { $0 + $1.originalSizeBytes }
            let est = state.imageBatchItems.reduce(Int64(0)) {
                $0 + ($1.actualOutputBytes ?? state.imageConfig.estimateOutputBytes(for: $1))
            }

            LiquidGlassCard(cornerRadius: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Before / After Estimate")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(MacByteFormatter.format(orig))
                            .font(.callout)
                        Image(systemName: "arrow.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(MacByteFormatter.format(est))
                            .font(.callout.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                        Spacer()
                        Text(MacByteFormatter.formatDelta(original: orig, output: est))
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.15), in: .capsule)
                    }
                }
            }
        }

        GroupBox("Resize Mode") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Scale", selection: $state.imageConfig.resizeMode) {
                    Text("25%").tag(MacResizeMode.percent25)
                    Text("50%").tag(MacResizeMode.percent50)
                    Text("75%").tag(MacResizeMode.percent75)
                    Text("Custom %").tag(MacResizeMode.customPercent)
                    Text("Width × Height").tag(MacResizeMode.exactPixels)
                }

                if state.imageConfig.resizeMode == .customPercent {
                    Stepper(
                        "Scale: \(state.imageConfig.customPercentage)%",
                        value: $state.imageConfig.customPercentage,
                        in: 5...400,
                        step: 5
                    )
                } else if state.imageConfig.resizeMode == .exactPixels {
                    HStack {
                        TextField(
                            "Width",
                            value: Binding(
                                get: { state.imageConfig.exactWidth },
                                set: { state.setExactWidthMaintainingAspect($0) }
                            ),
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                        Text("×")
                        TextField(
                            "Height",
                            value: Binding(
                                get: { state.imageConfig.exactHeight },
                                set: { state.setExactHeightMaintainingAspect($0) }
                            ),
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                    }

                    Toggle("Maintain Aspect Ratio", isOn: $state.imageConfig.maintainAspectRatio)
                        .toggleStyle(.switch)
                }
            }
            .padding(.top, 4)
        }

        GroupBox("Format & Quality") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Format", selection: $state.imageConfig.outputFormat) {
                    ForEach(MacImageFormat.allCases) { fmt in
                        Text(fmt.displayName).tag(fmt)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Quality")
                        Spacer()
                        Text("\(state.imageConfig.quality)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(state.imageConfig.quality) },
                            set: { state.imageConfig.quality = Int($0.rounded()) }
                        ),
                        in: 1...100
                    )
                    .disabled(!state.imageConfig.outputFormat.supportsLossyQuality)
                }
            }
            .padding(.top, 4)
        }

        GroupBox("Privacy & EXIF") {
            Toggle("Preserve EXIF Metadata", isOn: $state.imageConfig.preserveExif)
                .toggleStyle(.switch)
                .disabled(!state.imageConfig.outputFormat.supportsExif)
                .padding(.top, 4)
        }

        if !state.imageBatchItems.isEmpty {
            Button {
                state.runImageBatch()
            } label: {
                Label(
                    state.strings.convertImagesButton(state.imageBatchItems.count),
                    systemImage: "wand.and.stars"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
    }
}
