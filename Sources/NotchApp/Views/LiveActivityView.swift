import NotchCore
import SwiftUI

/// Ephemeral Live Activity view:
/// - `.trackChanged`: Ultra-minimal, artwork-only horizontal breath at exact 32pt notch height (no text, no downward drop).
/// - `.notification`: Clean Alcove Dynamic Island notification toast.
struct LiveActivityView: View {
    let payload: LiveActivityPayload
    let artwork: CachedArtwork?
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let isScreenAsleep: Bool
    let earInset: CGFloat
    let onTap: () -> Void

    private var accentColor: Color {
        guard let tint = artwork?.tint else { return Color.white.opacity(0.88) }
        return Color(red: tint.red, green: tint.green, blue: tint.blue)
    }

    var body: some View {
        Group {
            switch payload {
            case .trackChanged:
                minimalTrackPulse
            case .notification(let note):
                notificationBanner(note)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    /// Subtle artwork-only micro-pulse flanking the exact 179×32pt MacBook Air M4 hardware notch.
    private var minimalTrackPulse: some View {
        HStack(spacing: 0) {
            ZStack {
                ArtworkThumbnailView(artwork: artwork, size: 23, cornerRadius: 6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(accentColor.opacity(0.38), lineWidth: 0.75)
                    )
                    .id(artwork?.url ?? "placeholder")
                    .transition(.opacity.combined(with: .scale(scale: 0.88)))
            }
            .frame(width: NotchTokens.trackPulseWingWidth, height: notchHeight, alignment: .center)

            // Exact MacBook Air M4 physical camera notch clearance (179pt)
            Color.clear
                .frame(width: notchWidth, height: notchHeight)

            ZStack {
                DynamicWaveformView(
                    isPlaying: true,
                    tint: accentColor,
                    isPausedForSystem: isScreenAsleep,
                    barCount: 5,
                    height: 13.5
                )
            }
            .frame(width: NotchTokens.trackPulseWingWidth, height: notchHeight, alignment: .center)
        }
        .padding(.horizontal, earInset)
        .frame(height: notchHeight)
        .animation(NotchTokens.contentReveal, value: artwork?.url)
    }

    private func notificationBanner(_ note: NotchNotification) -> some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(NotchTokens.systemBlue.opacity(0.22))
                Image(systemName: "bell.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(NotchTokens.systemBlue)
            }
            .frame(width: 32, height: 32)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 6) {
                    Text(note.appName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchTokens.systemBlue)
                        .lineLimit(1)

                    Text(note.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textPrimary)
                        .lineLimit(1)
                }

                if !note.body.isEmpty {
                    Text(note.body)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(NotchTokens.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, earInset + 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
