import Foundation

public enum NotificationSource: String, Sendable, Equatable {
    case macOSBanner
    case localChannel
    case test
}

public struct NotchNotification: Sendable, Identifiable, Equatable {
    public let id: UUID
    public let appName: String
    public let title: String
    public let body: String
    public let receivedAt: Date
    public let source: NotificationSource
    public var isRead: Bool

    public init(
        id: UUID = UUID(),
        appName: String,
        title: String,
        body: String,
        receivedAt: Date = Date(),
        source: NotificationSource,
        isRead: Bool = false
    ) {
        self.id = id
        self.appName = appName
        self.title = title
        self.body = body
        self.receivedAt = receivedAt
        self.source = source
        self.isRead = isRead
    }

    public var fingerprint: String {
        "\(appName.lowercased())|\(title.lowercased())|\(body.lowercased())"
    }
}

public enum NotificationSanitizer {
    public static let maxAppNameLength = 32
    public static let maxTitleLength = 80
    public static let maxBodyLength = 180

    public static func sanitize(
        appName: String?,
        title: String?,
        body: String?,
        source: NotificationSource,
        receivedAt: Date = Date()
    ) -> NotchNotification? {
        let cleanTitle = cleanField(title, limit: maxTitleLength)
        let cleanBody = cleanField(body, limit: maxBodyLength)

        guard !cleanTitle.isEmpty || !cleanBody.isEmpty else {
            return nil
        }

        let cleanApp = cleanField(appName, limit: maxAppNameLength)
        let resolvedApp = cleanApp.isEmpty ? "macOS" : cleanApp
        let resolvedTitle = cleanTitle.isEmpty ? resolvedApp : cleanTitle
        let resolvedBody = cleanTitle.isEmpty ? cleanBody : cleanBody

        return NotchNotification(
            appName: resolvedApp,
            title: resolvedTitle,
            body: resolvedBody,
            receivedAt: receivedAt,
            source: source,
            isRead: false
        )
    }

    private static func cleanField(_ raw: String?, limit: Int) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        let scalars = raw.unicodeScalars.map { scalar -> Character in
            if CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar) {
                return " "
            }
            return Character(scalar)
        }
        let collapsed = String(scalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        guard collapsed.count > limit else { return collapsed }
        let endIndex = collapsed.index(collapsed.startIndex, offsetBy: max(1, limit - 1))
        return String(collapsed[..<endIndex]) + "…"
    }
}

public struct NotificationDeduplicator: Sendable {
    private var recentFingerprints: [String: Date] = [:]
    private let windowSeconds: TimeInterval
    private let maxEntries: Int

    public init(windowSeconds: TimeInterval = 8.0, maxEntries: Int = 24) {
        self.windowSeconds = max(0, windowSeconds)
        self.maxEntries = max(4, maxEntries)
    }

    public mutating func shouldAccept(_ notification: NotchNotification, now: Date = Date()) -> Bool {
        pruneExpired(now: now)
        let key = notification.fingerprint
        if let lastSeen = recentFingerprints[key], now.timeIntervalSince(lastSeen) < windowSeconds {
            return false
        }
        recentFingerprints[key] = now
        if recentFingerprints.count > maxEntries {
            let sorted = recentFingerprints.sorted { $0.value < $1.value }
            for entry in sorted.prefix(recentFingerprints.count - maxEntries) {
                recentFingerprints.removeValue(forKey: entry.key)
            }
        }
        return true
    }

    private mutating func pruneExpired(now: Date) {
        recentFingerprints = recentFingerprints.filter { now.timeIntervalSince($0.value) < windowSeconds }
    }
}
