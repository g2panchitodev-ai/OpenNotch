import NotchCore
import SwiftUI

/// Alcove-faithful resting wings at the exact height (32pt) of the MacBook Air M4 notch.
/// Only visible when media is active, unread alerts exist, or the user enables idle CPU display;
/// otherwise `.dormant` matches the exact physical notch (179×32pt) with zero extra width.
struct AmbientNotchView: View {
    let store: NotchStore
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let earInset: CGFloat
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            AmbientLeftEar(store: store, height: notchHeight)

            // Exact physical MacBook Air M4 camera notch clearance (179pt)
            Color.clear
                .frame(width: notchWidth, height: notchHeight)

            AmbientRightEar(store: store, height: notchHeight)
        }
        .padding(.horizontal, earInset)
        .frame(height: notchHeight)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}

private struct AmbientLeftEar: View {
    let store: NotchStore
    let height: CGFloat

    var body: some View {
        ZStack {
            if store.trackState.hasActiveTrack {
                ArtworkThumbnailView(artwork: store.artwork, size: 20, cornerRadius: 5.5)
            } else if store.unreadCount > 0 {
                Image(systemName: "bell.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NotchTokens.systemBlue)
            } else {
                Image(systemName: "cpu")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(NotchTokens.textSecondary)
            }
        }
        .frame(width: NotchTokens.ambientWingWidth, height: height, alignment: .center)
    }
}

private struct AmbientRightEar: View {
    let store: NotchStore
    let height: CGFloat

    private var waveTint: Color {
        guard let tint = store.artwork?.tint else { return Color.white.opacity(0.88) }
        return Color(red: tint.red, green: tint.green, blue: tint.blue)
    }

    private var cpuTextColor: Color {
        if store.metrics.cpuPercent >= 65 {
            return NotchTokens.resourceColor(percent: store.metrics.cpuPercent)
        }
        return NotchTokens.textSecondary
    }

    var body: some View {
        ZStack {
            if store.trackState.hasActiveTrack {
                ZStack(alignment: .topTrailing) {
                    DynamicWaveformView(
                        isPlaying: store.trackState.isPlaying,
                        tint: waveTint,
                        isPausedForSystem: store.isScreenAsleep,
                        barCount: 5,
                        height: 12
                    )

                    if store.unreadCount > 0 {
                        Circle()
                            .fill(NotchTokens.systemBlue)
                            .frame(width: 5, height: 5)
                            .offset(x: 4, y: -3)
                    }
                }
            } else if store.unreadCount > 0 {
                Text("\(min(store.unreadCount, 99))")
                    .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(NotchTokens.textPrimary)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(NotchTokens.systemBlue))
            } else {
                Text(String(format: "%.0f%%", store.metrics.cpuPercent))
                    .font(NotchTokens.ambientMetricFont)
                    .foregroundStyle(cpuTextColor)
            }
        }
        .frame(width: NotchTokens.ambientWingWidth, height: height, alignment: .center)
    }
}
