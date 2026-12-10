import Foundation

public struct NotchMachineState: Sendable, Equatable {
    public var mode: NotchMode
    public var activeTab: ExpandedTab
    public var isPinned: Bool
    public var isHovering: Bool
    public var idleBehavior: IdleBehavior
    public var hasActiveMedia: Bool
    public var unreadNotifications: Int

    public init(
        mode: NotchMode = .dormant,
        activeTab: ExpandedTab = .nowPlaying,
        isPinned: Bool = false,
        isHovering: Bool = false,
        idleBehavior: IdleBehavior = .alcoveExact,
        hasActiveMedia: Bool = false,
        unreadNotifications: Int = 0
    ) {
        self.mode = mode
        self.activeTab = activeTab
        self.isPinned = isPinned
        self.isHovering = isHovering
        self.idleBehavior = idleBehavior
        self.hasActiveMedia = hasActiveMedia
        self.unreadNotifications = max(0, unreadNotifications)
    }

    /// True when the resting notch should smoothly extend subtle Dynamic Island wings.
    public var hasRestingActivity: Bool {
        hasActiveMedia || unreadNotifications > 0 || idleBehavior == .alwaysShowMetrics
    }

    public var restingMode: NotchMode {
        hasRestingActivity ? .ambient : .dormant
    }
}

public enum NotchMachineEvent: Sendable, Equatable {
    case hoverEntered
    case hoverExited
    case clickedAmbient
    case toggleShortcut
    case togglePin
    case selectTab(ExpandedTab)
    case cycleTab(delta: Int)
    case escapePressed
    case idleBehaviorChanged(IdleBehavior)
    case mediaActivityChanged(hasActiveMedia: Bool)
    case liveActivityTriggered(LiveActivityPayload)
    case liveActivityExpired
    case unreadCountChanged(Int)
}

public enum NotchMachineEffect: Sendable, Equatable {
    case scheduleLiveActivityExpiry(seconds: TimeInterval)
    case cancelLiveActivityExpiry
    case markNotificationsRead
}

public enum NotchStateMachine {
    public static let notificationLiveActivityDuration: TimeInterval = 3.8
    public static let trackChangePulseDuration: TimeInterval = 1.8

    public static func liveActivityDuration(for payload: LiveActivityPayload) -> TimeInterval {
        switch payload {
        case .trackChanged:
            return trackChangePulseDuration
        case .notification:
            return notificationLiveActivityDuration
        }
    }

    public static func reduce(
        state: NotchMachineState,
        event: NotchMachineEvent
    ) -> (NotchMachineState, [NotchMachineEffect]) {
        var next = state
        var effects: [NotchMachineEffect] = []

        switch event {
        case .hoverEntered:
            next.isHovering = true
            switch next.mode {
            case .dormant, .ambient:
                next.mode = .expanded(next.activeTab)
            case .liveActivity(let payload):
                effects.append(.cancelLiveActivityExpiry)
                if case .notification = payload {
                    next.activeTab = .notifications
                    effects.append(.markNotificationsRead)
                } else {
                    next.activeTab = .nowPlaying
                }
                next.mode = .expanded(next.activeTab)
            case .expanded:
                break
            }

        case .hoverExited:
            next.isHovering = false
            if next.mode.isExpanded && !next.isPinned {
                next.mode = next.restingMode
            }

        case .clickedAmbient:
            effects.append(.cancelLiveActivityExpiry)
            if case .liveActivity(.notification) = next.mode {
                next.activeTab = .notifications
                effects.append(.markNotificationsRead)
            } else if case .liveActivity(.trackChanged) = next.mode {
                next.activeTab = .nowPlaying
            }
            next.isPinned = true
            next.mode = .expanded(next.activeTab)

        case .toggleShortcut:
            effects.append(.cancelLiveActivityExpiry)
            if next.mode.isExpanded {
                next.isPinned = false
                next.mode = next.restingMode
            } else {
                next.isPinned = true
                next.mode = .expanded(next.activeTab)
            }

        case .togglePin:
            guard next.mode.isExpanded else { break }
            next.isPinned.toggle()
            if !next.isPinned && !next.isHovering {
                next.mode = next.restingMode
            }

        case .selectTab(let tab):
            next.activeTab = tab
            if next.mode.isExpanded {
                next.mode = .expanded(tab)
            }
            if tab == .notifications {
                next.unreadNotifications = 0
                effects.append(.markNotificationsRead)
            }

        case .cycleTab(let delta):
            let target = next.activeTab.stepped(by: delta)
            next.activeTab = target
            if next.mode.isExpanded {
                next.mode = .expanded(target)
            }
            if target == .notifications {
                next.unreadNotifications = 0
                effects.append(.markNotificationsRead)
            }

        case .escapePressed:
            effects.append(.cancelLiveActivityExpiry)
            next.isPinned = false
            next.mode = next.restingMode

        case .idleBehaviorChanged(let behavior):
            next.idleBehavior = behavior
            if !next.mode.isExpanded && !next.mode.isLiveActivity {
                next.mode = next.restingMode
            }

        case .mediaActivityChanged(let hasActiveMedia):
            next.hasActiveMedia = hasActiveMedia
            if !next.mode.isExpanded && !next.mode.isLiveActivity {
                next.mode = next.restingMode
            }

        case .liveActivityTriggered(let payload):
            if !next.mode.isExpanded {
                next.mode = .liveActivity(payload)
                effects.append(.scheduleLiveActivityExpiry(seconds: liveActivityDuration(for: payload)))
            }

        case .liveActivityExpired:
            if next.mode.isLiveActivity {
                next.mode = next.restingMode
            }

        case .unreadCountChanged(let count):
            next.unreadNotifications = max(0, count)
            if !next.mode.isExpanded && !next.mode.isLiveActivity {
                next.mode = next.restingMode
            }
        }

        return (next, effects)
    }
}
