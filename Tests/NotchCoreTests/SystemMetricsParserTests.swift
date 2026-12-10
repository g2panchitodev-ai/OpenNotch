import Foundation
import Testing
@testable import NotchCore

@Suite("SystemMetrics & Spotify Models")
struct SystemMetricsParserTests {
    @Test("CPU tick delta calculation computes exact percentage and clamps bounds")
    func cpuDeltaAccuracy() {
        let prev = CPUTickSample(user: 100, system: 50, idle: 850, nice: 0)
        let curr = CPUTickSample(user: 120, system: 60, idle: 920, nice: 0)
        // active delta = 20 + 10 = 30, idle delta = 70, total = 100 => 30%
        let usage = CPUTickSample.usagePercent(previous: prev, current: curr)
        #expect(abs(usage - 30.0) < 0.001)

        // Zero delta returns 0 cleanly without NaN
        #expect(CPUTickSample.usagePercent(previous: curr, current: curr) == 0)
    }

    @Test("Memory pressure thresholds classify normal, elevated and critical")
    func memoryPressureClassification() {
        let total: UInt64 = 16 * 1_073_741_824
        #expect(SystemMetricsSnapshot.pressureLevel(usedBytes: 8 * 1_073_741_824, totalBytes: total) == .normal)
        #expect(SystemMetricsSnapshot.pressureLevel(usedBytes: 12 * 1_073_741_824, totalBytes: total) == .elevated)
        #expect(SystemMetricsSnapshot.pressureLevel(usedBytes: 14 * 1_073_741_824, totalBytes: total) == .critical)
    }

    @Test("Byte rate formatting scales cleanly from B/s to MB/s")
    func byteRateFormatting() {
        #expect(SystemMetricsSnapshot.formatByteRate(512) == "512 B/s")
        #expect(SystemMetricsSnapshot.formatByteRate(204_800) == "200 KB/s")
        #expect(SystemMetricsSnapshot.formatByteRate(2_621_440) == "2.5 MB/s")
    }

    @Test("MetricRingBuffer overwrites oldest entries in O(1) without exceeding capacity")
    func ringBufferBounds() {
        var buffer = MetricRingBuffer<Double>(capacity: 4)
        buffer.append(10)
        buffer.append(20)
        buffer.append(30)
        #expect(buffer.orderedElements == [10, 20, 30])

        buffer.append(40)
        buffer.append(50)
        buffer.append(60)
        #expect(buffer.count == 4)
        #expect(buffer.orderedElements == [30, 40, 50, 60])
    }

    @Test("SpotifyTrackState interpolates playback position only while playing and clamps to duration")
    func spotifyPositionInterpolation() {
        let start = Date(timeIntervalSince1970: 1_000)
        let playing = SpotifyTrackState(
            isRunning: true,
            isPlaying: true,
            trackID: "spotify:track:1",
            title: "Midnight City",
            artist: "M83",
            album: "Hurry Up",
            artworkURL: nil,
            duration: 240,
            position: 230,
            updatedAt: start
        )
        #expect(abs(playing.interpolatedPosition(at: start.addingTimeInterval(5)) - 235) < 0.001)
        #expect(abs(playing.interpolatedPosition(at: start.addingTimeInterval(30)) - 240) < 0.001)

        let paused = SpotifyTrackState(
            isRunning: true,
            isPlaying: false,
            trackID: "spotify:track:1",
            title: "Midnight City",
            artist: "M83",
            album: "Hurry Up",
            artworkURL: nil,
            duration: 240,
            position: 45,
            updatedAt: start
        )
        #expect(abs(paused.interpolatedPosition(at: start.addingTimeInterval(50)) - 45) < 0.001)
        #expect(SpotifyTrackState.formatTime(185) == "3:05")
    }
}
