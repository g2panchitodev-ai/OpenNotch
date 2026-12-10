import AppKit
import Carbon.HIToolbox
import Foundation
import NotchCore

/// Manages zero-permission hover hit-testing, local keyboard shortcuts (Esc / Cmd+1-4 / Space),
/// and the Carbon global hotkey (`⌥⌘N`) without requiring Input Monitoring or Accessibility.
@MainActor
public final class GlobalInteractionMonitor {
    private let store: NotchStore
    private let panelController: NotchPanelController

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var localScrollMonitor: Any?
    private var globalClickMonitor: Any?
    private var lastPointerInside: Bool = false
    private var accumulatedSwipeX: CGFloat = 0
    private var lastSwipeTriggerTime: TimeInterval = 0

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    private static let hotKeySignature: OSType = 0x4E544348 // 'NTCH'
    private static let hotKeyID: UInt32 = 1

    public init(store: NotchStore, panelController: NotchPanelController) {
        self.store = store
        self.panelController = panelController
    }

    public func start() {
        installMouseMonitors()
        installKeyboardMonitor()
        installTrackpadSwipeMonitor()
        installGlobalHotKey()
    }

    public func stop() {
        if let monitor = globalMouseMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localMouseMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localKeyMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localScrollMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = globalClickMonitor { NSEvent.removeMonitor(monitor) }
        globalMouseMonitor = nil
        localMouseMonitor = nil
        localKeyMonitor = nil
        localScrollMonitor = nil
        globalClickMonitor = nil

        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    public func syncPointerStateNow() {
        let location = NSEvent.mouseLocation
        let isInside = panelController.currentHitRect().contains(location)
        lastPointerInside = isInside
        panelController.setMouseInteractive(isInside)
        store.handlePointerHover(isInside: isInside)
    }

    // MARK: - Pointer Hit-Testing (Zero-Allocation Fast Path)

    private func installMouseMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.evaluateMouseLocation(NSEvent.mouseLocation)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            self?.evaluateMouseLocation(NSEvent.mouseLocation)
            return event
        }

        // Clicking anywhere outside the expanded notch dismisses it naturally (no manual pin needed)
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.store.mode.isExpanded else { return }
                let inside = self.panelController.currentHitRect().contains(NSEvent.mouseLocation)
                if !inside {
                    self.store.dismissWithEscape()
                }
            }
        }
    }

    private func evaluateMouseLocation(_ location: NSPoint) {
        // 95% fast-path rejection: skip all work when cursor is below the notch band and was already outside
        let panelMinY = panelController.geometry.panelFrame.minY - 12
        if !lastPointerInside && location.y < panelMinY {
            return
        }

        let hitRect = panelController.currentHitRect()
        let isInside = hitRect.contains(location)
        guard isInside != lastPointerInside else { return }

        lastPointerInside = isInside
        panelController.setMouseInteractive(isInside)
        store.handlePointerHover(isInside: isInside)
    }

    // MARK: - Local Keyboard Shortcuts (When Expanded)

    private func installKeyboardMonitor() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.store.mode.isExpanded else { return event }

            // Escape closes immediately
            if event.keyCode == 53 {
                self.store.dismissWithEscape()
                return nil
            }

            // Spacebar toggles Spotify when viewing Now Playing
            if event.keyCode == 49,
               event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
               self.store.activeTab == .nowPlaying
            {
                self.store.togglePlayPause()
                return nil
            }

            // Cmd + 1..3 switches tabs cleanly
            if event.modifierFlags.contains(.command), let chars = event.charactersIgnoringModifiers {
                switch chars {
                case "1": self.store.selectTab(.nowPlaying); return nil
                case "2": self.store.selectTab(.system); return nil
                case "3": self.store.selectTab(.notifications); return nil
                default: break
                }
            }

            return event
        }
    }

    // MARK: - Alcove-Style Two-Finger Horizontal Trackpad Swipe Between Views

    private func installTrackpadSwipeMonitor() {
        localScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, self.store.mode.isExpanded else { return event }
            guard event.phase != [] || event.momentumPhase == [] else { return event }

            // Reset accumulator on gesture end
            if event.phase == .ended || event.phase == .cancelled {
                self.accumulatedSwipeX = 0
                return event
            }

            // Only react to predominantly horizontal swipes so vertical scrolling inside Alerts stays natural
            guard abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) * 1.4 else {
                return event
            }

            let now = ProcessInfo.processInfo.systemUptime
            guard now - self.lastSwipeTriggerTime > 0.32 else { return nil }

            self.accumulatedSwipeX += event.scrollingDeltaX
            if abs(self.accumulatedSwipeX) >= 42 {
                let delta = self.accumulatedSwipeX < 0 ? 1 : -1
                self.accumulatedSwipeX = 0
                self.lastSwipeTriggerTime = now
                self.store.cycleTab(delta: delta)
            }
            return nil
        }
    }

    // MARK: - Carbon Global Hotkey (⌥⌘N)

    private func installGlobalHotKey() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let handler: EventHandlerUPP = { _, event, userData in
            guard let userData, let event else { return OSStatus(eventNotHandledErr) }
            var pressedID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &pressedID
            )
            guard status == noErr,
                  pressedID.signature == GlobalInteractionMonitor.hotKeySignature,
                  pressedID.id == GlobalInteractionMonitor.hotKeyID
            else {
                return OSStatus(eventNotHandledErr)
            }

            let monitor = Unmanaged<GlobalInteractionMonitor>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                monitor.handleGlobalShortcutTriggered()
            }
            return noErr
        }

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventSpec,
            refcon,
            &eventHandlerRef
        )
        guard installStatus == noErr else { return }

        let keyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.hotKeyID)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_N),
            UInt32(optionKey | cmdKey),
            keyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    private func handleGlobalShortcutTriggered() {
        store.toggleFromShortcut()
        if store.mode.isExpanded {
            panelController.setMouseInteractive(true)
            panelController.makeKeyIfNeeded()
        } else {
            syncPointerStateNow()
        }
    }
}
