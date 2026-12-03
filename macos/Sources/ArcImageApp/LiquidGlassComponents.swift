import ArcImageCore
import SwiftUI

// MARK: - Ambient Canvas & Brand Mark for Liquid Glass Refraction

struct LiquidGlassBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.07, green: 0.08, blue: 0.12),
                        Color(red: 0.09, green: 0.09, blue: 0.15),
                        Color(red: 0.06, green: 0.10, blue: 0.14)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.965, green: 0.972, blue: 0.995),
                        Color(red: 0.945, green: 0.960, blue: 0.992),
                        Color(red: 0.935, green: 0.975, blue: 0.988)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            // Soft ambient specular orbs so Liquid Glass elements refract subtle chroma
            Circle()
                .fill(Color.indigo.opacity(colorScheme == .dark ? 0.18 : 0.10))
                .frame(width: 420, height: 420)
                .blur(radius: 90)
                .offset(x: -240, y: -180)

            Circle()
                .fill(Color.cyan.opacity(colorScheme == .dark ? 0.14 : 0.09))
                .frame(width: 380, height: 380)
                .blur(radius: 85)
                .offset(x: 260, y: 190)
        }
        .ignoresSafeArea()
    }
}

/// Native vector rendering of the ArcImage brand emblem (arched aperture + landscape + sun).
struct MacBrandEmblem: View {
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.31, green: 0.27, blue: 0.90),
                            Color(red: 0.48, green: 0.23, blue: 0.93),
                            Color(red: 0.03, green: 0.71, blue: 0.83)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)

            Image(systemName: "photo.stack.fill")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(.white)
        }
        .shadow(color: .indigo.opacity(0.22), radius: 6, y: 2)
    }
}

// MARK: - Reusable Liquid Glass Containers & Bars

struct LiquidGlassFloatingBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GlassEffectContainer(spacing: 14) {
            HStack(spacing: 12) {
                content()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .shadow(color: .black.opacity(0.08), radius: 14, y: 5)
    }
}

struct LiquidGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 20
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}

struct LiquidGlassStatusBanner: View {
    let message: String
    let isError: Bool
    let revealURL: URL?
    let revealLabel: String
    let onDismiss: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(isError ? .red : .green)
                    .font(.system(size: 16, weight: .semibold))

                Text(message)
                    .font(.callout.weight(.medium))
                    .lineLimit(2)

                Spacer(minLength: 8)

                if let revealURL {
                    Button {
                        MacFileService.revealInFinder([revealURL])
                    } label: {
                        Label(revealLabel, systemImage: "folder.badge.gearshape")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                }

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
    }
}

struct FileKindIconBadge: View {
    let kind: MacFileKind
    var size: CGFloat = 38

    private var tint: Color {
        switch kind {
        case .folder: return .blue
        case .archive: return .orange
        case .image: return .purple
        case .other: return .secondary
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tint.opacity(0.15))
                .frame(width: size, height: size)

            Image(systemName: kind.symbolName)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}
