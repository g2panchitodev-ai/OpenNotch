import AppKit
import NotchCore
import SwiftUI

/// Alcove-inspired pure-obsidian Now Playing view.
/// Playback controls sit mathematically centered on their own pure row,
/// paired with a whisper-clean, unboxed M4 telemetry footer below.
struct SpotifyCardView: View {
    let track: SpotifyTrackState
    let artwork: CachedArtwork?
    let metrics: SystemMetricsSnapshot
    let unreadCount: Int
    let permission: PermissionState
    let isScreenAsleep: Bool

    let onTogglePlayPause: () -> Void
    let onNext: () -> Void
    let onPrevious: () -> Void
    let onSeek: (TimeInterval) -> Void
    let onReconnect: () -> Void
    let onOpenSystem: () -> Void
    let onOpenNotifications: () -> Void

    @State private var scrubbingProgress: Double?
    @State private var isHoveringTrack = false
    @State private var isHoveringTelemetry = false

    private var accentColor: Color {
        guard let tint = artwork?.tint else { return Color.white.opacity(0.92) }
        return Color(red: tint.red, green: tint.green, blue: tint.blue)
    }

    var body: some View {
        if track.hasActiveTrack {
            activeNowPlaying
        } else {
            idleM4Glance
        }
    }

    private var activeNowPlaying: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            // Centered 2-column architectural grid:
            // Left: sculptural 68×68pt album cover vertically centered with the entire player stack
            // Right: metadata + waveform, aligned scrubber, and centered transport controls
            HStack(alignment: .center, spacing: 16) {
                ExpandedArtworkHeroView(
                    artwork: artwork,
                    isPlaying: track.isPlaying,
                    accentColor: accentColor,
                    size: 68,
                    cornerRadius: 15.5,
                    onTap: openSpotifyApp
                )

                VStack(alignment: .leading, spacing: 9) {
                    // Metadata + 5-bar live waveform aligned cleanly on top rail
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(NotchTokens.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.tail)

                            Text(track.artist)
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(NotchTokens.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        DynamicWaveformView(
                            isPlaying: track.isPlaying,
                            tint: accentColor,
                            isPausedForSystem: isScreenAsleep,
                            barCount: 5,
                            height: 15
                        )
                    }

                    // Scrubber spanning exact right-column width
                    progressScrubber

                    // Mathematically centered transport controls beneath the scrubber
                    HStack(spacing: 22) {
                        Button(action: onPrevious) {
                            Image(systemName: "backward.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(NotchTokens.textPrimary.opacity(0.86))
                        }
                        .buttonStyle(TactileIconButtonStyle(diameter: 28))
                        .accessibilityLabel("Canción anterior")

                        Button(action: onTogglePlayPause) {
                            Image(systemName: track.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(NotchTokens.textPrimary)
                                .offset(x: track.isPlaying ? 0 : 1)
                        }
                        .buttonStyle(TactileIconButtonStyle(diameter: 32))
                        .accessibilityLabel(track.isPlaying ? "Pausar" : "Reproducir")

                        Button(action: onNext) {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(NotchTokens.textPrimary.opacity(0.86))
                        }
                        .buttonStyle(TactileIconButtonStyle(diameter: 28))
                        .accessibilityLabel("Siguiente canción")
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .frame(maxWidth: .infinity)
            }

            Spacer(minLength: 8)

            // Whisper-subtle M4 micro-pill mathematically centered across the full notch width
            minimalTelemetryWhisperBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func openSpotifyApp() {
        if let spotifyURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
            NSWorkspace.shared.openApplication(at: spotifyURL, configuration: .init())
        }
    }

    private var cpuMicroIconColor: Color {
        if metrics.cpuPercent >= 65 {
            return NotchTokens.resourceColor(percent: metrics.cpuPercent)
        }
        return isHoveringTelemetry ? NotchTokens.textSecondary : Color.white.opacity(0.42)
    }

    private var ramMicroIconColor: Color {
        if metrics.memoryPressure != .normal {
            return NotchTokens.pressureColor(metrics.memoryPressure)
        }
        return isHoveringTelemetry ? NotchTokens.textSecondary : Color.white.opacity(0.42)
    }

    private var minimalTelemetryWhisperBar: some View {
        HStack(spacing: 8) {
            Button(action: onOpenSystem) {
                HStack(spacing: 7) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "cpu")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(cpuMicroIconColor)
                            .accessibilityHidden(true)
                        Text(String(format: "%.0f%%", metrics.cpuPercent))
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 0.5, height: 8)

                    HStack(spacing: 3.5) {
                        Image(systemName: "memorychip")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(ramMicroIconColor)
                            .accessibilityHidden(true)
                        Text(String(format: "%.1fG", metrics.memoryUsedGB))
                    }
                }
                .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(isHoveringTelemetry ? NotchTokens.textSecondary : Color.white.opacity(0.46))
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isHoveringTelemetry ? 0.07 : 0.035))
                )
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.14)) {
                    isHoveringTelemetry = hovering
                }
            }
            .help("CPU \(Int(metrics.cpuPercent.rounded()))% · RAM \(String(format: "%.1f", metrics.memoryUsedGB)) GB · Red ↓ \(SystemMetricsSnapshot.formatByteRate(metrics.netDownBytesPerSec))")
            .accessibilityLabel("CPU al \(Int(metrics.cpuPercent.rounded())) por ciento, Memoria \(String(format: "%.1f", metrics.memoryUsedGB)) gigabytes")

            if unreadCount > 0 {
                Button(action: onOpenNotifications) {
                    HStack(spacing: 3.5) {
                        Circle()
                            .fill(NotchTokens.systemBlue)
                            .frame(width: 4.5, height: 4.5)
                        Text("\(unreadCount)")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(NotchTokens.textSecondary)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule(style: .continuous).fill(Color.white.opacity(0.045)))
                }
                .buttonStyle(.plain)
                .help("Ver \(unreadCount) alerta\(unreadCount == 1 ? "" : "s") sin leer")
                .accessibilityLabel("\(unreadCount) alertas sin leer")
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var progressScrubber: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let now = (track.isPlaying && !isScreenAsleep) ? context.date : track.updatedAt
            let liveProgress = track.progress(at: now)
            let displayedProgress = scrubbingProgress ?? liveProgress
            let displayedSeconds = displayedProgress * track.duration

            HStack(spacing: 7) {
                Text(SpotifyTrackState.formatTime(displayedSeconds))
                    .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                    .foregroundStyle(NotchTokens.textTertiary)
                    .frame(width: 28, alignment: .leading)

                GeometryReader { proxy in
                    let barHeight: CGFloat = (isHoveringTrack || scrubbingProgress != nil) ? 4.5 : 3.0
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.16))
                            .frame(height: barHeight)

                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.92))
                            .frame(width: max(4, proxy.size.width * displayedProgress), height: barHeight)
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard track.duration > 0, proxy.size.width > 0 else { return }
                                let ratio = min(max(value.location.x / proxy.size.width, 0), 1)
                                scrubbingProgress = ratio
                            }
                            .onEnded { value in
                                guard track.duration > 0, proxy.size.width > 0 else {
                                    scrubbingProgress = nil
                                    return
                                }
                                let ratio = min(max(value.location.x / proxy.size.width, 0), 1)
                                scrubbingProgress = nil
                                onSeek(ratio * track.duration)
                            }
                    )
                    .onHover { hovering in
                        withAnimation(.easeOut(duration: 0.14)) {
                            isHoveringTrack = hovering
                        }
                    }
                }
                .frame(height: 12)

                Text("-" + SpotifyTrackState.formatTime(max(0, track.duration - displayedSeconds)))
                    .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                    .foregroundStyle(NotchTokens.textTertiary)
                    .frame(width: 32, alignment: .trailing)
            }
        }
    }

    /// Subtle, minimal Alcove M4 Glance when Spotify is closed or idle.
    private var idleM4Glance: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: permission == .denied ? "lock.shield" : "music.note")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotchTokens.textSecondary)

                Text(permission == .denied ? "Permiso de Spotify pendiente" : "Spotify en espera")
                    .font(NotchTokens.captionFont)
                    .foregroundStyle(NotchTokens.textSecondary)

                Spacer()

                Button {
                    if permission == .denied {
                        onReconnect()
                    } else if let spotifyURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
                        NSWorkspace.shared.openApplication(at: spotifyURL, configuration: .init())
                    } else {
                        onReconnect()
                    }
                } label: {
                    Text(permission == .denied ? "Reintentar" : "Abrir Spotify")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(NotchTokens.pillWash))
                }
                .buttonStyle(.plain)
            }

            Rectangle()
                .fill(NotchTokens.subtleSeparator)
                .frame(height: 0.5)

            // Compact, centered subtle telemetry strip
            HStack(spacing: 14) {
                compactIdleMetric(
                    symbol: "cpu",
                    value: String(format: "%.0f%%", metrics.cpuPercent),
                    tint: metrics.cpuPercent >= 65 ? NotchTokens.resourceColor(percent: metrics.cpuPercent) : Color.white.opacity(0.48)
                )

                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 0.5, height: 10)

                compactIdleMetric(
                    symbol: "memorychip",
                    value: String(format: "%.1fG", metrics.memoryUsedGB),
                    tint: metrics.memoryPressure != .normal ? NotchTokens.pressureColor(metrics.memoryPressure) : Color.white.opacity(0.48)
                )

                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 0.5, height: 10)

                compactIdleMetric(
                    symbol: "arrow.down",
                    value: SystemMetricsSnapshot.formatByteRate(metrics.netDownBytesPerSec),
                    tint: Color.white.opacity(0.45)
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.035)))
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpenSystem)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func compactIdleMetric(symbol: String, value: String, tint: Color) -> some View {
        HStack(spacing: 4.5) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(NotchTokens.textSecondary)
        }
    }
}
