import Foundation

/// Deep-module seam for Spotify playback observation and control.
public protocol MediaProviding: Sendable {
    func stateStream() -> AsyncStream<SpotifyTrackState>
    func togglePlayPause() async
    func nextTrack() async
    func previousTrack() async
    func seek(to seconds: TimeInterval) async
    func permissionState() async -> PermissionState
    func refreshNow() async
}

/// Deep-module seam for Apple Silicon M4 system telemetry with adaptive sampling.
public protocol SystemTelemetryProviding: Sendable {
    func metricsStream() -> AsyncStream<SystemMetricsSnapshot>
    func setSamplingMode(_ mode: TelemetrySamplingMode) async
}

/// Deep-module seam for unified macOS banner + local-channel notifications.
public protocol NotificationCapturing: Sendable {
    func notificationStream() -> AsyncStream<NotchNotification>
    func accessibilityPermissionState() -> PermissionState
    func requestAccessibilityPrompt()
    func sendTestNotification()
}
