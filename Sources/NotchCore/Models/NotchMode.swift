import Foundation

public enum ExpandedTab: String, CaseIterable, Sendable, Equatable, Hashable {
    case nowPlaying
    case system
    case notifications

    public var label: String {
        switch self {
        case .nowPlaying: "Música"
        case .system: "Sistema"
        case .notifications: "Alertas"
        }
    }

    public var symbolName: String {
        switch self {
        case .nowPlaying: "waveform"
        case .system: "cpu"
        case .notifications: "bell"
        }
    }

    public func stepped(by delta: Int) -> ExpandedTab {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return self }
        let next = (idx + delta + all.count) % all.count
        return all[next]
    }
}

public enum LiveActivityPayload: Sendable, Equatable {
    case trackChanged(title: String, artist: String, artworkURL: String?)
    case notification(NotchNotification)
}

public enum NotchMode: Sendable, Equatable {
    case dormant
    case ambient
    case liveActivity(LiveActivityPayload)
    case expanded(ExpandedTab)

    public var isExpanded: Bool {
        if case .expanded = self { return true }
        return false
    }

    public var isLiveActivity: Bool {
        if case .liveActivity = self { return true }
        return false
    }
}

/// Controls resting silhouette behavior when no media or unread alert is active.
/// `.alcoveExact` keeps the resting notch 100% identical to the MacBook's physical notch (179×32pt).
/// `.alwaysShowMetrics` displays a subtle right CPU wing even while idle.
public enum IdleBehavior: String, Sendable, Equatable {
    case alcoveExact
    case alwaysShowMetrics
}

public enum PermissionState: Sendable, Equatable {
    case unknown
    case granted
    case denied
}

public enum TelemetrySamplingMode: Sendable, Equatable {
    case paused
    case ambient
    case expanded

    public var intervalSeconds: Double {
        switch self {
        case .paused: 0
        case .ambient: 3.0
        case .expanded: 1.0
        }
    }

    public var leewayMilliseconds: Int {
        switch self {
        case .paused: 0
        case .ambient: 500
        case .expanded: 120
        }
    }
}
