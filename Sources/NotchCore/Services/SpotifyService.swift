import AppKit
import Foundation

/// Event-driven Spotify media provider with zero background polling.
/// Listens to `com.spotify.client.PlaybackStateChanged` and runs serialized,
/// bounded AppleScript queries off the main thread only when artwork/hydration or control commands are needed.
public final class SpotifyService: MediaProviding, @unchecked Sendable {
    private static let spotifyBundleID = "com.spotify.client"
    private static let playbackNotificationName = Notification.Name("com.spotify.client.PlaybackStateChanged")

    private let scriptQueue = DispatchQueue(label: "dev.opennotch.spotify.script", qos: .utility)
    private let stateLock = NSLock()

    private var continuation: AsyncStream<SpotifyTrackState>.Continuation?
    private var distributedObserver: NSObjectProtocol?
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    private var artworkURLCache: [String: String] = [:]
    private var artworkURLOrder: [String] = []
    private var cachedPermission: PermissionState = .unknown
    private var consecutivePermissionErrors: Int = 0
    private var lastState: SpotifyTrackState = .inactive

    public init() {}

    deinit {
        stopObservers()
    }

    public func stateStream() -> AsyncStream<SpotifyTrackState> {
        AsyncStream(bufferingPolicy: .bufferingNewest(4)) { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            self.stateLock.lock()
            self.continuation = continuation
            self.stateLock.unlock()

            self.startObservers()

            Task.detached(priority: .utility) { [weak self] in
                await self?.hydrateFromSpotify(allowPrompt: false)
            }

            continuation.onTermination = { [weak self] _ in
                self?.stopObservers()
            }
        }
    }

    public func permissionState() async -> PermissionState {
        stateLock.withLock { cachedPermission }
    }

    public func refreshNow() async {
        stateLock.withLock { consecutivePermissionErrors = 0 }
        await hydrateFromSpotify(allowPrompt: true)
    }

    public func togglePlayPause() async {
        guard isSpotifyRunning() else {
            emit(.inactive)
            return
        }
        _ = await runAppleScript("tell application \"Spotify\" to playpause")
        // Optimistic immediate toggle before Spotify's distributed event arrives
        let current = stateLock.withLock { lastState }
        if current.hasActiveTrack {
            let now = Date()
            let updated = SpotifyTrackState(
                isRunning: true,
                isPlaying: !current.isPlaying,
                trackID: current.trackID,
                title: current.title,
                artist: current.artist,
                album: current.album,
                artworkURL: current.artworkURL,
                duration: current.duration,
                position: current.interpolatedPosition(at: now),
                updatedAt: now
            )
            emit(updated)
        }
    }

    public func nextTrack() async {
        guard isSpotifyRunning() else { return }
        _ = await runAppleScript("tell application \"Spotify\" to next track")
    }

    public func previousTrack() async {
        guard isSpotifyRunning() else { return }
        _ = await runAppleScript("tell application \"Spotify\" to previous track")
    }

    /// Security best practice (SEC-03): reject NaN/Infinity before formatting numeric AppleScript arguments.
    public static func sanitizedSeekSeconds(_ seconds: TimeInterval) -> TimeInterval? {
        guard seconds.isFinite else { return nil }
        return max(0, min(seconds, 86_400))
    }

    public func seek(to seconds: TimeInterval) async {
        guard let safeSeconds = Self.sanitizedSeekSeconds(seconds) else { return }
        guard isSpotifyRunning() else { return }
        let formatted = String(format: "%.2f", safeSeconds)
        _ = await runAppleScript("tell application \"Spotify\" to set player position to \(formatted)")

        let current = stateLock.withLock { lastState }
        if current.hasActiveTrack {
            let updated = SpotifyTrackState(
                isRunning: true,
                isPlaying: current.isPlaying,
                trackID: current.trackID,
                title: current.title,
                artist: current.artist,
                album: current.album,
                artworkURL: current.artworkURL,
                duration: current.duration,
                position: min(safeSeconds, current.duration),
                updatedAt: Date()
            )
            emit(updated)
        }
    }

    // MARK: - Observers

    private func startObservers() {
        stopObservers()

        let dnc = DistributedNotificationCenter.default()
        let playbackObs = dnc.addObserver(
            forName: Self.playbackNotificationName,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            self?.handleDistributedPlaybackNotification(notification)
        }

        let wsnc = NSWorkspace.shared.notificationCenter
        let launchObs = wsnc.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.spotifyBundleID
            else { return }
            Task.detached(priority: .utility) { [weak self] in
                try? await Task.sleep(for: .milliseconds(700))
                await self?.hydrateFromSpotify(allowPrompt: false)
            }
        }

        let termObs = wsnc.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.spotifyBundleID
            else { return }
            self?.emit(.inactive)
        }

        stateLock.lock()
        distributedObserver = playbackObs
        launchObserver = launchObs
        terminateObserver = termObs
        stateLock.unlock()
    }

    private func stopObservers() {
        stateLock.lock()
        let dObs = distributedObserver
        let lObs = launchObserver
        let tObs = terminateObserver
        distributedObserver = nil
        launchObserver = nil
        terminateObserver = nil
        stateLock.unlock()

        if let dObs {
            DistributedNotificationCenter.default().removeObserver(dObs)
        }
        if let lObs {
            NSWorkspace.shared.notificationCenter.removeObserver(lObs)
        }
        if let tObs {
            NSWorkspace.shared.notificationCenter.removeObserver(tObs)
        }
    }

    // MARK: - Event Processing

    private func handleDistributedPlaybackNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let playerState = (info["Player State"] as? String) ?? ""

        if playerState == "Stopped" {
            if !isSpotifyRunning() {
                emit(.inactive)
            } else {
                stateLock.lock()
                let current = lastState
                stateLock.unlock()
                emit(SpotifyTrackState(
                    isRunning: true,
                    isPlaying: false,
                    trackID: current.trackID,
                    title: current.title,
                    artist: current.artist,
                    album: current.album,
                    artworkURL: current.artworkURL,
                    duration: current.duration,
                    position: current.position,
                    updatedAt: Date()
                ))
            }
            return
        }

        let isPlaying = playerState == "Playing"
        let trackID = (info["Track ID"] as? String) ?? ""
        let title = (info["Name"] as? String) ?? ""
        let artist = (info["Artist"] as? String) ?? ""
        let album = (info["Album"] as? String) ?? ""
        let rawDurationMs = (info["Duration"] as? NSNumber)?.doubleValue ?? 0
        let durationSeconds = rawDurationMs > 10_000 ? rawDurationMs / 1000.0 : rawDurationMs
        let positionSeconds = (info["Playback Position"] as? NSNumber)?.doubleValue ?? 0

        let cachedArtwork = cachedArtworkURL(for: trackID)
        let now = Date()

        let immediateState = SpotifyTrackState(
            isRunning: true,
            isPlaying: isPlaying,
            trackID: trackID,
            title: title,
            artist: artist,
            album: album,
            artworkURL: cachedArtwork,
            duration: durationSeconds,
            position: positionSeconds,
            updatedAt: now
        )
        emit(immediateState)

        // Only run AppleScript when artwork URL for this trackID isn't cached yet
        if !trackID.isEmpty && cachedArtwork == nil {
            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }
                guard let fetchedURL = await self.fetchArtworkURL(for: trackID) else { return }
                let latest = self.stateLock.withLock { self.lastState }
                guard latest.trackID == trackID else { return }
                let enriched = SpotifyTrackState(
                    isRunning: latest.isRunning,
                    isPlaying: latest.isPlaying,
                    trackID: latest.trackID,
                    title: latest.title,
                    artist: latest.artist,
                    album: latest.album,
                    artworkURL: fetchedURL,
                    duration: latest.duration,
                    position: latest.position,
                    updatedAt: latest.updatedAt
                )
                self.emit(enriched)
            }
        }
    }

    private func hydrateFromSpotify(allowPrompt: Bool) async {
        guard isSpotifyRunning() else {
            emit(.inactive)
            return
        }

        if !allowPrompt && isCircuitOpen() {
            return
        }

        let script = """
        tell application "Spotify"
            if player state is stopped then
                return "STOPPED"
            end if
            set pState to (player state as string)
            set tID to id of current track
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tArt to artwork url of current track
            set tDur to duration of current track
            set tPos to player position
            return pState & "\t" & tID & "\t" & tName & "\t" & tArtist & "\t" & tAlbum & "\t" & tArt & "\t" & (tDur as string) & "\t" & (tPos as string)
        end tell
        """

        guard let raw = await runAppleScript(script) else { return }
        if raw == "STOPPED" {
            emit(SpotifyTrackState(
                isRunning: true,
                isPlaying: false,
                trackID: "",
                title: "",
                artist: "",
                album: "",
                artworkURL: nil,
                duration: 0,
                position: 0,
                updatedAt: Date()
            ))
            return
        }

        let parts = raw.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 8 else { return }

        let isPlaying = parts[0].lowercased() == "playing"
        let trackID = parts[1]
        let title = parts[2]
        let artist = parts[3]
        let album = parts[4]
        let artworkURL = parts[5].isEmpty ? nil : parts[5]
        let durationMs = Double(parts[6].replacingOccurrences(of: ",", with: ".")) ?? 0
        let durationSec = durationMs > 10_000 ? durationMs / 1000.0 : durationMs
        let positionSec = Double(parts[7].replacingOccurrences(of: ",", with: ".")) ?? 0

        if let artworkURL, !trackID.isEmpty {
            storeArtworkURL(artworkURL, for: trackID)
        }

        emit(SpotifyTrackState(
            isRunning: true,
            isPlaying: isPlaying,
            trackID: trackID,
            title: title,
            artist: artist,
            album: album,
            artworkURL: artworkURL,
            duration: durationSec,
            position: positionSec,
            updatedAt: Date()
        ))
    }

    private func fetchArtworkURL(for trackID: String) async -> String? {
        guard isSpotifyRunning(), !isCircuitOpen() else { return nil }
        let script = """
        tell application "Spotify"
            if player state is not stopped then
                return artwork url of current track
            end if
            return ""
        end tell
        """
        guard let url = await runAppleScript(script), !url.isEmpty else { return nil }
        storeArtworkURL(url, for: trackID)
        return url
    }

    // MARK: - Out-of-Process osascript Execution (0 KB Permanent OSA Heap + Hard 1.5s Timeout)

    private func runAppleScript(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            scriptQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(returning: nil)
                    return
                }

                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", source]

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                let finishLock = NSLock()
                var didFinish = false

                let timeoutItem = DispatchWorkItem {
                    finishLock.lock()
                    let alreadyFinished = didFinish
                    finishLock.unlock()
                    if !alreadyFinished && process.isRunning {
                        process.terminate()
                    }
                }
                DispatchQueue.global(qos: .utility).asyncAfter(
                    deadline: .now() + .milliseconds(1500),
                    execute: timeoutItem
                )

                do {
                    try process.run()
                    let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()

                    finishLock.lock()
                    didFinish = true
                    finishLock.unlock()
                    timeoutItem.cancel()

                    if process.terminationStatus != 0 {
                        let errText = String(data: errData, encoding: .utf8) ?? ""
                        if errText.contains("-1743") || errText.localizedCaseInsensitiveContains("Not authorized") {
                            self.stateLock.lock()
                            self.cachedPermission = .denied
                            self.consecutivePermissionErrors += 1
                            self.stateLock.unlock()
                        }
                        continuation.resume(returning: nil)
                        return
                    }

                    self.stateLock.lock()
                    self.cachedPermission = .granted
                    self.consecutivePermissionErrors = 0
                    self.stateLock.unlock()

                    let output = String(data: outData, encoding: .utf8)?
                        .trimmingCharacters(in: .newlines)
                    continuation.resume(returning: output)
                } catch {
                    timeoutItem.cancel()
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func isSpotifyRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty
    }

    private func isCircuitOpen() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return consecutivePermissionErrors >= 3
    }

    private func cachedArtworkURL(for trackID: String) -> String? {
        guard !trackID.isEmpty else { return nil }
        stateLock.lock()
        defer { stateLock.unlock() }
        return artworkURLCache[trackID]
    }

    private func storeArtworkURL(_ url: String, for trackID: String) {
        stateLock.lock()
        defer { stateLock.unlock() }
        if artworkURLCache[trackID] == nil {
            artworkURLOrder.append(trackID)
            if artworkURLOrder.count > 16, let evicted = artworkURLOrder.first {
                artworkURLOrder.removeFirst()
                artworkURLCache.removeValue(forKey: evicted)
            }
        }
        artworkURLCache[trackID] = url
    }

    private func emit(_ state: SpotifyTrackState) {
        stateLock.lock()
        lastState = state
        let cont = continuation
        stateLock.unlock()
        cont?.yield(state)
    }
}
