import Foundation
import Observation

@MainActor
@Observable
public final class NotchStore {
    public private(set) var machineState: NotchMachineState
    public private(set) var trackState: SpotifyTrackState = .inactive
    public private(set) var artwork: CachedArtwork?
    public private(set) var metrics: SystemMetricsSnapshot = .empty
    public private(set) var cpuHistory: [Double] = []
    public private(set) var notifications: [NotchNotification] = []
    public private(set) var spotifyPermission: PermissionState = .unknown
    public private(set) var accessibilityPermission: PermissionState = .unknown
    public private(set) var isScreenAsleep: Bool = false

    public var onModeChanged: ((NotchMode) -> Void)?

    private let mediaProvider: any MediaProviding
    private let telemetryProvider: any SystemTelemetryProviding
    private let notificationProvider: any NotificationCapturing
    private let artworkCache: ArtworkCacheService

    private var cpuBuffer = MetricRingBuffer<Double>(capacity: 60)
    private var serviceTasks: [Task<Void, Never>] = []
    private var hoverEnterTask: Task<Void, Never>?
    private var hoverExitTask: Task<Void, Never>?
    private var liveActivityExpiryTask: Task<Void, Never>?
    private var artworkLoadTask: Task<Void, Never>?
    private var telemetrySyncTask: Task<Void, Never>?

    private var hasHydratedInitialTrack = false
    private var lastAnnouncedTrackID: String = ""
    private var isStarted = false

    private static let maxStoredNotifications = 15

    public init(
        mediaProvider: any MediaProviding,
        telemetryProvider: any SystemTelemetryProviding,
        notificationProvider: any NotificationCapturing,
        artworkCache: ArtworkCacheService = ArtworkCacheService(),
        idleBehavior: IdleBehavior = .alcoveExact
    ) {
        self.mediaProvider = mediaProvider
        self.telemetryProvider = telemetryProvider
        self.notificationProvider = notificationProvider
        self.artworkCache = artworkCache
        self.machineState = NotchMachineState(
            mode: idleBehavior == .alwaysShowMetrics ? .ambient : .dormant,
            idleBehavior: idleBehavior
        )
    }

    public var mode: NotchMode { machineState.mode }
    public var activeTab: ExpandedTab { machineState.activeTab }
    public var isPinned: Bool { machineState.isPinned }
    public var idleBehavior: IdleBehavior { machineState.idleBehavior }
    public var unreadCount: Int { machineState.unreadNotifications }

    // MARK: - Lifecycle

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        accessibilityPermission = notificationProvider.accessibilityPermissionState()

        let mediaTask = Task { [weak self] in
            guard let self else { return }
            for await state in self.mediaProvider.stateStream() {
                self.handleMediaUpdate(state)
            }
        }

        let telemetryTask = Task { [weak self] in
            guard let self else { return }
            for await snapshot in self.telemetryProvider.metricsStream() {
                self.handleTelemetryUpdate(snapshot)
            }
        }

        let notificationTask = Task { [weak self] in
            guard let self else { return }
            for await incoming in self.notificationProvider.notificationStream() {
                self.handleIncomingNotification(incoming)
            }
        }

        serviceTasks = [mediaTask, telemetryTask, notificationTask]
        syncTelemetrySampling()
    }

    public func stop() {
        for task in serviceTasks { task.cancel() }
        serviceTasks.removeAll()
        hoverEnterTask?.cancel()
        hoverExitTask?.cancel()
        liveActivityExpiryTask?.cancel()
        artworkLoadTask?.cancel()
        telemetrySyncTask?.cancel()
        isStarted = false
    }

    public func setScreenAsleep(_ asleep: Bool) {
        guard isScreenAsleep != asleep else { return }
        isScreenAsleep = asleep
        if asleep && mode.isExpanded && !isPinned {
            dispatch(.escapePressed)
        }
        syncTelemetrySampling()
    }

    // MARK: - User Intents

    public func handlePointerHover(isInside: Bool) {
        if isInside {
            hoverExitTask?.cancel()
            hoverExitTask = nil
            guard !mode.isExpanded else { return }
            guard hoverEnterTask == nil else { return }

            let delayMs = mode.isLiveActivity ? 60 : 120
            hoverEnterTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(delayMs))
                guard !Task.isCancelled else { return }
                self?.hoverEnterTask = nil
                self?.dispatch(.hoverEntered)
            }
        } else {
            hoverEnterTask?.cancel()
            hoverEnterTask = nil
            guard mode.isExpanded && !isPinned else { return }
            guard hoverExitTask == nil else { return }

            hoverExitTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(240))
                guard !Task.isCancelled else { return }
                self?.hoverExitTask = nil
                self?.dispatch(.hoverExited)
            }
        }
    }

    public func handleAmbientClick() {
        hoverEnterTask?.cancel()
        hoverEnterTask = nil
        dispatch(.clickedAmbient)
    }

    public func toggleFromShortcut() {
        hoverEnterTask?.cancel()
        hoverExitTask?.cancel()
        dispatch(.toggleShortcut)
    }

    public func togglePin() {
        dispatch(.togglePin)
    }

    public func selectTab(_ tab: ExpandedTab) {
        dispatch(.selectTab(tab))
    }

    public func cycleTab(delta: Int) {
        dispatch(.cycleTab(delta: delta))
    }

    public func dismissWithEscape() {
        dispatch(.escapePressed)
    }

    public func setIdleBehavior(_ behavior: IdleBehavior) {
        dispatch(.idleBehaviorChanged(behavior))
    }

    // MARK: - Media Controls

    public func togglePlayPause() {
        Task { await mediaProvider.togglePlayPause() }
    }

    public func nextTrack() {
        Task { await mediaProvider.nextTrack() }
    }

    public func previousTrack() {
        Task { await mediaProvider.previousTrack() }
    }

    public func seek(to seconds: TimeInterval) {
        Task { await mediaProvider.seek(to: seconds) }
    }

    public func refreshMediaPermission() {
        Task {
            await mediaProvider.refreshNow()
            spotifyPermission = await mediaProvider.permissionState()
        }
    }

    // MARK: - Notifications

    public func markAllNotificationsRead() {
        var changed = false
        for index in notifications.indices where !notifications[index].isRead {
            notifications[index].isRead = true
            changed = true
        }
        if changed || machineState.unreadNotifications > 0 {
            dispatch(.unreadCountChanged(0))
        }
    }

    public func dismissNotification(id: UUID) {
        notifications.removeAll { $0.id == id }
        let unread = notifications.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
        dispatch(.unreadCountChanged(unread))
    }

    public func clearAllNotifications() {
        notifications.removeAll()
        dispatch(.unreadCountChanged(0))
    }

    public func refreshAccessibilityPermission() {
        accessibilityPermission = notificationProvider.accessibilityPermissionState()
    }

    public func requestAccessibilityPermission() {
        notificationProvider.requestAccessibilityPrompt()
        Task {
            try? await Task.sleep(for: .seconds(1))
            accessibilityPermission = notificationProvider.accessibilityPermissionState()
        }
    }

    public func sendTestNotification() {
        notificationProvider.sendTestNotification()
    }

    // MARK: - Internal Pipeline

    private func dispatch(_ event: NotchMachineEvent) {
        let previousMode = machineState.mode
        let (nextState, effects) = NotchStateMachine.reduce(state: machineState, event: event)
        machineState = nextState

        for effect in effects {
            switch effect {
            case .scheduleLiveActivityExpiry(let seconds):
                liveActivityExpiryTask?.cancel()
                liveActivityExpiryTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(seconds))
                    guard !Task.isCancelled else { return }
                    self?.dispatch(.liveActivityExpired)
                }
            case .cancelLiveActivityExpiry:
                liveActivityExpiryTask?.cancel()
                liveActivityExpiryTask = nil
            case .markNotificationsRead:
                for idx in notifications.indices {
                    notifications[idx].isRead = true
                }
                machineState.unreadNotifications = 0
            }
        }

        if previousMode != machineState.mode {
            syncTelemetrySampling()
            onModeChanged?(machineState.mode)
        }
    }

    private func handleMediaUpdate(_ newState: SpotifyTrackState) {
        let previousTrackID = trackState.trackID
        trackState = newState
        dispatch(.mediaActivityChanged(hasActiveMedia: newState.hasActiveTrack))

        Task {
            spotifyPermission = await mediaProvider.permissionState()
        }

        // Load downsampled artwork only when URL changes
        if let url = newState.artworkURL, url != artwork?.url {
            artworkLoadTask?.cancel()
            artworkLoadTask = Task { [weak self] in
                guard let self else { return }
                let loaded = await self.artworkCache.artwork(for: url)
                guard !Task.isCancelled else { return }
                if self.trackState.artworkURL == url {
                    self.artwork = loaded
                }
            }
        } else if !newState.hasActiveTrack {
            artworkLoadTask?.cancel()
            artwork = nil
        }

        // Trigger a subtle Live Activity toast only on real track switches while playing
        if hasHydratedInitialTrack,
           newState.hasActiveTrack,
           newState.isPlaying,
           !newState.trackID.isEmpty,
           newState.trackID != previousTrackID,
           newState.trackID != lastAnnouncedTrackID
        {
            lastAnnouncedTrackID = newState.trackID
            dispatch(.liveActivityTriggered(
                .trackChanged(
                    title: newState.title,
                    artist: newState.artist,
                    artworkURL: newState.artworkURL
                )
            ))
        } else if !hasHydratedInitialTrack {
            hasHydratedInitialTrack = true
            lastAnnouncedTrackID = newState.trackID
        }
    }

    private func handleTelemetryUpdate(_ snapshot: SystemMetricsSnapshot) {
        metrics = snapshot
        cpuBuffer.append(snapshot.cpuPercent)
        cpuHistory = cpuBuffer.orderedElements
    }

    private func handleIncomingNotification(_ notification: NotchNotification) {
        var entry = notification
        let viewingInbox = (mode == .expanded(.notifications))
        if viewingInbox {
            entry.isRead = true
        }

        notifications.insert(entry, at: 0)
        if notifications.count > Self.maxStoredNotifications {
            notifications.removeLast(notifications.count - Self.maxStoredNotifications)
        }

        let unread = notifications.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
        dispatch(.unreadCountChanged(unread))
        dispatch(.liveActivityTriggered(.notification(entry)))
    }

    private func syncTelemetrySampling() {
        let targetMode: TelemetrySamplingMode
        if isScreenAsleep {
            targetMode = .paused
        } else {
            switch machineState.mode {
            case .dormant:
                // Keep telemetry paused when resting in exact hardware-size mode (0% CPU)
                targetMode = .paused
            case .ambient, .liveActivity:
                targetMode = (idleBehavior == .alwaysShowMetrics) ? .ambient : .paused
            case .expanded:
                targetMode = .expanded
            }
        }
        telemetrySyncTask?.cancel()
        telemetrySyncTask = Task { [telemetryProvider] in
            guard !Task.isCancelled else { return }
            await telemetryProvider.setSamplingMode(targetMode)
        }
    }
}
