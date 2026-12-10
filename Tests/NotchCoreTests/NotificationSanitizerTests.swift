import Foundation
import Testing
@testable import NotchCore

@Suite("NotificationSanitizer & Deduplicator")
struct NotificationSanitizerTests {
    @Test("Sanitizer strips control characters, collapses whitespace and clamps long fields")
    func sanitizesControlCharsAndLength() {
        let longBody = String(repeating: "a", count: 250)
        let note = NotificationSanitizer.sanitize(
            appName: "  Slack\n\tApp  ",
            title: "Build\r\nCompleted",
            body: longBody,
            source: .localChannel
        )

        #expect(note != nil)
        #expect(note?.appName == "Slack App")
        #expect(note?.title == "Build Completed")
        #expect((note?.body.count ?? 0) == NotificationSanitizer.maxBodyLength)
        #expect(note?.body.hasSuffix("…") == true)
    }

    @Test("Sanitizer rejects completely empty notifications")
    func rejectsEmptyNotification() {
        let note = NotificationSanitizer.sanitize(appName: "Mail", title: "   ", body: "\n\t", source: .macOSBanner)
        #expect(note == nil)
    }

    @Test("Deduplicator suppresses duplicate alerts within sliding window and accepts after expiry")
    func deduplicatesWithinWindow() {
        var dedup = NotificationDeduplicator(windowSeconds: 5.0, maxEntries: 8)
        let t0 = Date(timeIntervalSince1970: 5_000)
        let note = NotchNotification(appName: "Calendar", title: "Standup", body: "En 5 min", receivedAt: t0, source: .macOSBanner)

        #expect(dedup.shouldAccept(note, now: t0) == true)
        #expect(dedup.shouldAccept(note, now: t0.addingTimeInterval(2.0)) == false)
        #expect(dedup.shouldAccept(note, now: t0.addingTimeInterval(6.0)) == true)
    }
}
