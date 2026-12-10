import Foundation
import Testing
@testable import NotchCore

private final class FakeMediaProvider: MediaProviding, @unchecked Sendable {
    private var continuation: AsyncStream<SpotifyTrackState>.Continuation?
    var toggleCalls = 0
    var nextCalls = 0
    var seekSeconds: TimeInterval?

    func stateStream() -> AsyncStream<SpotifyTrackState> {
        AsyncStream { cont in
            self.continuation = cont
        }
    }

    func emit(_ state: SpotifyTrackState) {
        continuation?.yield(state)
    }

    func togglePlayPause() async { toggleCalls += 1 }
    func nextTrack() async { nextCalls += 1 }
    func previousTrack() async {}
    func seek(to seconds: TimeInterval) async { seekSeconds = seconds }
    func permissionState() async -> PermissionState { .granted }
    func refreshNow() async {}
}

private final class FakeTelemetryProvider: SystemTelemetryProviding, @unchecked Sendable {
    private var continuation: AsyncStream<SystemMetricsSnapshot>.Continuation?
    private let lock = NSLock()
    private var _modes: [TelemetrySamplingMode] = []

    var recordedModes: [TelemetrySamplingMode] {
        lock.lock()
        defer { lock.unlock() }
        return _modes
    }

    func metricsStream() -> AsyncStream<SystemMetricsSnapshot> {
        AsyncStream { cont in
            self.continuation = cont
        }
    }

    func emit(_ snapshot: SystemMetricsSnapshot) {
        continuation?.yield(snapshot)
    }

    func setSamplingMode(_ mode: TelemetrySamplingMode) async {
        lock.withLock {
            _modes.append(mode)
        }
    }
}

private final class FakeNotificationProvider: NotificationCapturing, @unchecked Sendable {
    private var continuation: AsyncStream<NotchNotification>.Continuation?

    func notificationStream() -> AsyncStream<NotchNotification> {
        AsyncStream { cont in
            self.continuation = cont
        }
    }

    func emit(_ notification: NotchNotification) {
        continuation?.yield(notification)
    }

    func accessibilityPermissionState() -> PermissionState { .granted }
    func requestAccessibilityPrompt() {}
    func sendTestNotification() {
        emit(NotchNotification(appName: "Test", title: "Ping", body: "Pong", source: .test))
    }
}

@Suite("NotchStore Integration (Real Seams)")
struct NotchStoreIntegrationTests {
    @Test("Store pauses telemetry when dormant in Alcove mode and ramps to expanded on open")
    @MainActor
    func adaptiveSamplingTracksLifecycle() async throws {
        let media = FakeMediaProvider()
        let telemetry = FakeTelemetryProvider()
        let notifications = FakeNotificationProvider()

        let store = NotchStore(
            mediaProvider: media,
            telemetryProvider: telemetry,
            notificationProvider: notifications,
            idleBehavior: .alcoveExact
        )
        store.start()
        defer { store.stop() }

        try await Task.sleep(for: .milliseconds(30))
        #expect(store.mode == .dormant)
        #expect(telemetry.recordedModes.last == .paused)

        store.toggleFromShortcut()
        try await Task.sleep(for: .milliseconds(30))
        #expect(store.mode == .expanded(.nowPlaying))
        #expect(telemetry.recordedModes.last == .expanded)

        store.setScreenAsleep(true)
        try await Task.sleep(for: .milliseconds(30))
        #expect(telemetry.recordedModes.last == .paused)

        store.setScreenAsleep(false)
        store.dismissWithEscape()
        try await Task.sleep(for: .milliseconds(30))
        #expect(store.mode == .dormant)
        #expect(telemetry.recordedModes.last == .paused)
    }

    @Test("Incoming notification triggers LiveActivity, increments unread, and caps history at 15")
    @MainActor
    func notificationInboxAndCap() async throws {
        let media = FakeMediaProvider()
        let telemetry = FakeTelemetryProvider()
        let notifications = FakeNotificationProvider()

        let store = NotchStore(
            mediaProvider: media,
            telemetryProvider: telemetry,
            notificationProvider: notifications,
            idleBehavior: .alcoveExact
        )
        store.start()
        defer { store.stop() }

        try await Task.sleep(for: .milliseconds(25))

        for i in 1...18 {
            notifications.emit(NotchNotification(appName: "CLI", title: "Alerta \(i)", body: "OK", source: .localChannel))
        }
        try await Task.sleep(for: .milliseconds(60))

        #expect(store.notifications.count == 15)
        #expect(store.notifications.first?.title == "Alerta 18")
        #expect(store.unreadCount == 15)
        #expect(store.mode.isLiveActivity == true)

        store.selectTab(.notifications)
        #expect(store.unreadCount == 0)
    }
}
