import AppKit
import ApplicationServices
import Foundation

/// Dual-source notification capture service:
/// 1. Local DistributedNotification channel (`dev.fcojrdzs.notch.notify`) — always active, zero permissions.
/// 2. macOS NotificationCenter banner observer via Accessibility (`AXUIElement`) — activates cleanly when trusted.
public final class NotificationCaptureService: NotificationCapturing, @unchecked Sendable {
    public static let localChannelName = Notification.Name("dev.fcojrdzs.notch.notify")
    private static let notificationCenterBundleID = "com.apple.notificationcenterui"

    private let lock = NSLock()
    private let axQueue = DispatchQueue(label: "dev.fcojrdzs.notch.notifications.ax", qos: .utility)

    private var continuation: AsyncStream<NotchNotification>.Continuation?
    private var localObserver: NSObjectProtocol?
    private var workspaceObserver: NSObjectProtocol?
    private var axObserver: AXObserver?
    private var axObservedPID: pid_t = 0
    private var deduplicator = NotificationDeduplicator(windowSeconds: 8.0, maxEntries: 24)
    private var pendingScanWorkItem: DispatchWorkItem?

    public init() {}

    deinit {
        stopAll()
    }

    public func notificationStream() -> AsyncStream<NotchNotification> {
        AsyncStream(bufferingPolicy: .bufferingNewest(16)) { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            self.lock.lock()
            self.continuation = continuation
            self.lock.unlock()

            self.startLocalChannel()
            self.startWorkspaceMonitoring()
            self.attachAXObserverIfTrusted()

            continuation.onTermination = { [weak self] _ in
                self?.stopAll()
            }
        }
    }

    public func accessibilityPermissionState() -> PermissionState {
        let trusted = AXIsProcessTrusted()
        if trusted {
            attachAXObserverIfTrusted()
            return .granted
        }
        return .denied
    }

    public func requestAccessibilityPrompt() {
        let options = ["AXTrustedCheckOptionPrompt" as CFString: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public func sendTestNotification() {
        guard let sanitized = NotificationSanitizer.sanitize(
            appName: "Notch",
            title: "Notificaciones listas",
            body: "Captura activa en tu MacBook Air M4.",
            source: .test
        ) else { return }
        emit(sanitized)
    }

    // MARK: - Local Channel (Zero Permissions)

    private func startLocalChannel() {
        let observer = DistributedNotificationCenter.default().addObserver(
            forName: Self.localChannelName,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self, let info = notification.userInfo else { return }
            let app = info["app"] as? String
            let title = info["title"] as? String
            let body = info["body"] as? String
            guard let sanitized = NotificationSanitizer.sanitize(
                appName: app,
                title: title,
                body: body,
                source: .localChannel
            ) else { return }
            self.emit(sanitized)
        }

        lock.lock()
        localObserver = observer
        lock.unlock()
    }

    private func startWorkspaceMonitoring() {
        let observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Self.notificationCenterBundleID
            else { return }
            self?.attachAXObserverIfTrusted()
        }

        lock.lock()
        workspaceObserver = observer
        lock.unlock()
    }

    // MARK: - Accessibility Observer for macOS NotificationCenter

    private func attachAXObserverIfTrusted() {
        guard AXIsProcessTrusted() else { return }
        guard let ncApp = NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.notificationCenterBundleID
        ).first else { return }

        let pid = ncApp.processIdentifier
        lock.lock()
        if axObserver != nil && axObservedPID == pid {
            lock.unlock()
            return
        }
        lock.unlock()

        DispatchQueue.main.async { [weak self] in
            self?.installAXObserverOnMainRunLoop(pid: pid)
        }
    }

    private func installAXObserverOnMainRunLoop(pid: pid_t) {
        detachAXObserver()

        var observer: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            let service = Unmanaged<NotificationCaptureService>.fromOpaque(refcon).takeUnretainedValue()
            service.scheduleBannerScan()
        }

        let err = AXObserverCreate(pid, callback, &observer)
        guard err == .success, let observer else { return }

        let appElement = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        AXObserverAddNotification(observer, appElement, "AXWindowCreated" as CFString, refcon)
        AXObserverAddNotification(observer, appElement, "AXLayoutChanged" as CFString, refcon)
        AXObserverAddNotification(observer, appElement, "AXFocusedWindowChanged" as CFString, refcon)

        let source = AXObserverGetRunLoopSource(observer)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)

        lock.lock()
        axObserver = observer
        axObservedPID = pid
        lock.unlock()
    }

    private func detachAXObserver() {
        lock.lock()
        let observer = axObserver
        axObserver = nil
        axObservedPID = 0
        lock.unlock()

        if let observer {
            let source = AXObserverGetRunLoopSource(observer)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    private func scheduleBannerScan() {
        axQueue.async { [weak self] in
            guard let self else { return }
            self.pendingScanWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                self?.scanNotificationCenterBanners()
            }
            self.pendingScanWorkItem = item
            self.axQueue.asyncAfter(deadline: .now() + .milliseconds(160), execute: item)
        }
    }

    private func scanNotificationCenterBanners() {
        guard AXIsProcessTrusted() else { return }
        lock.lock()
        let pid = axObservedPID
        lock.unlock()
        guard pid > 0 else { return }

        let appElement = AXUIElementCreateApplication(pid)
        var windowsValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, "AXWindows" as CFString, &windowsValue)
        guard status == .success, let windows = windowsValue as? [AXUIElement] else { return }

        for window in windows.prefix(4) {
            var texts: [String] = []
            var visited = 0
            collectBannerTexts(from: window, depth: 0, maxDepth: 9, visited: &visited, maxNodes: 80, into: &texts)

            let unique = deduplicatedOrderedStrings(texts)
            guard !unique.isEmpty else { continue }

            // macOS Sequoia banners typically yield: [AppName?, Title, Subtitle/Body...]
            let appName: String
            let title: String
            let body: String

            if unique.count >= 3 {
                appName = unique[0]
                title = unique[1]
                body = unique.dropFirst(2).joined(separator: " · ")
            } else if unique.count == 2 {
                appName = "Notificación"
                title = unique[0]
                body = unique[1]
            } else {
                appName = "Notificación"
                title = unique[0]
                body = ""
            }

            if let sanitized = NotificationSanitizer.sanitize(
                appName: appName,
                title: title,
                body: body,
                source: .macOSBanner
            ) {
                emit(sanitized)
            }
        }
    }

    private func collectBannerTexts(
        from element: AXUIElement,
        depth: Int,
        maxDepth: Int,
        visited: inout Int,
        maxNodes: Int,
        into texts: inout [String]
    ) {
        guard depth <= maxDepth, visited < maxNodes else { return }
        visited += 1

        let role = copyStringAttribute(element, attribute: "AXRole")
        let subrole = copyStringAttribute(element, attribute: "AXSubrole")

        if role == "AXStaticText" {
            if let value = copyStringAttribute(element, attribute: "AXValue"), !value.isEmpty {
                texts.append(value)
            } else if let title = copyStringAttribute(element, attribute: "AXTitle"), !title.isEmpty {
                texts.append(title)
            }
        } else if subrole == "AXNotificationCenterBanner" || subrole == "AXNotificationCenterAlert" {
            if let desc = copyStringAttribute(element, attribute: "AXDescription"), !desc.isEmpty {
                texts.append(desc)
            }
        }

        var childrenValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, "AXChildren" as CFString, &childrenValue)
        guard status == .success, let children = childrenValue as? [AXUIElement] else { return }

        for child in children {
            if visited >= maxNodes { break }
            collectBannerTexts(
                from: child,
                depth: depth + 1,
                maxDepth: maxDepth,
                visited: &visited,
                maxNodes: maxNodes,
                into: &texts
            )
        }
    }

    private func copyStringAttribute(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard status == .success else { return nil }
        return value as? String
    }

    private func deduplicatedOrderedStrings(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for item in raw {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= 220 else { continue }
            // Skip generic macOS banner chrome labels
            if trimmed == "Opciones" || trimmed == "Cerrar" || trimmed == "Options" || trimmed == "Close" {
                continue
            }
            if seen.insert(trimmed).inserted {
                ordered.append(trimmed)
            }
        }
        return ordered
    }

    private func emit(_ notification: NotchNotification) {
        lock.lock()
        let accepted = deduplicator.shouldAccept(notification)
        let cont = continuation
        lock.unlock()
        guard accepted else { return }
        cont?.yield(notification)
    }

    private func stopAll() {
        lock.lock()
        let lObs = localObserver
        let wObs = workspaceObserver
        localObserver = nil
        workspaceObserver = nil
        continuation = nil
        lock.unlock()

        if let lObs {
            DistributedNotificationCenter.default().removeObserver(lObs)
        }
        if let wObs {
            NSWorkspace.shared.notificationCenter.removeObserver(wObs)
        }
        detachAXObserver()
    }
}
