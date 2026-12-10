import Foundation

public struct SpotifyTrackState: Sendable, Equatable {
    public let isRunning: Bool
    public let isPlaying: Bool
    public let trackID: String
    public let title: String
    public let artist: String
    public let album: String
    public let artworkURL: String?
    public let duration: TimeInterval
    public let position: TimeInterval
    public let updatedAt: Date

    public init(
        isRunning: Bool,
        isPlaying: Bool,
        trackID: String,
        title: String,
        artist: String,
        album: String,
        artworkURL: String?,
        duration: TimeInterval,
        position: TimeInterval,
        updatedAt: Date = Date()
    ) {
        self.isRunning = isRunning
        self.isPlaying = isPlaying
        self.trackID = trackID
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkURL = artworkURL
        self.duration = max(0, duration)
        self.position = max(0, position)
        self.updatedAt = updatedAt
    }

    public static let inactive = SpotifyTrackState(
        isRunning: false,
        isPlaying: false,
        trackID: "",
        title: "",
        artist: "",
        album: "",
        artworkURL: nil,
        duration: 0,
        position: 0,
        updatedAt: .distantPast
    )

    public var hasActiveTrack: Bool {
        isRunning && !title.isEmpty
    }

    public func interpolatedPosition(at now: Date) -> TimeInterval {
        guard duration > 0 else { return 0 }
        guard isPlaying else { return min(max(0, position), duration) }
        let elapsed = max(0, now.timeIntervalSince(updatedAt))
        return min(max(0, position + elapsed), duration)
    }

    public func progress(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(max(0, interpolatedPosition(at: now) / duration), 1.0)
    }

    public static func formatTime(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        let minutes = clamped / 60
        let remaining = clamped % 60
        return String(format: "%d:%02d", minutes, remaining)
    }
}
