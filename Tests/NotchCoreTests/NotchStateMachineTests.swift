import Foundation
import Testing
@testable import NotchCore

@Suite("NotchStateMachine")
struct NotchStateMachineTests {
    @Test("Hover enters expanded mode from exact dormant notch and collapses back when unpinned")
    func hoverExpandAndCollapse() {
        let initial = NotchMachineState(mode: .dormant, activeTab: .nowPlaying, idleBehavior: .alcoveExact)

        let (expanded, enterEffects) = NotchStateMachine.reduce(state: initial, event: .hoverEntered)
        #expect(expanded.mode == .expanded(.nowPlaying))
        #expect(expanded.isHovering == true)
        #expect(expanded.isPinned == false)
        #expect(enterEffects.isEmpty)

        let (collapsed, exitEffects) = NotchStateMachine.reduce(state: expanded, event: .hoverExited)
        #expect(collapsed.mode == .dormant)
        #expect(collapsed.isHovering == false)
        #expect(exitEffects.isEmpty)
    }

    @Test("Pinned expanded panel stays open after pointer exits")
    func pinnedStaysOpenOnHoverExit() {
        let initial = NotchMachineState(mode: .ambient, idleBehavior: .alwaysShowMetrics)
        let (clicked, _) = NotchStateMachine.reduce(state: initial, event: .clickedAmbient)
        #expect(clicked.mode == .expanded(.nowPlaying))
        #expect(clicked.isPinned == true)

        let (afterExit, _) = NotchStateMachine.reduce(state: clicked, event: .hoverExited)
        #expect(afterExit.mode == .expanded(.nowPlaying))
        #expect(afterExit.isPinned == true)

        let (afterEscape, _) = NotchStateMachine.reduce(state: afterExit, event: .escapePressed)
        #expect(afterEscape.mode == .ambient)
        #expect(afterEscape.isPinned == false)
    }

    @Test("Keyboard shortcut toggles between pinned expanded and exact dormant hardware mode")
    func shortcutToggleBehavior() {
        let dormant = NotchMachineState(mode: .dormant, idleBehavior: .alcoveExact, hasActiveMedia: false)

        let (opened, _) = NotchStateMachine.reduce(state: dormant, event: .toggleShortcut)
        #expect(opened.mode == .expanded(.nowPlaying))
        #expect(opened.isPinned == true)

        let (closed, _) = NotchStateMachine.reduce(state: opened, event: .toggleShortcut)
        #expect(closed.mode == .dormant)
        #expect(closed.isPinned == false)
    }

    @Test("Trackpad swipe cycles cleanly across Now Playing, System and Notifications")
    func swipeCyclesTabsAndMarksRead() {
        var state = NotchMachineState(mode: .expanded(.nowPlaying), activeTab: .nowPlaying, unreadNotifications: 2)

        (state, _) = NotchStateMachine.reduce(state: state, event: .cycleTab(delta: 1))
        #expect(state.mode == .expanded(.system))

        let (notifState, effects) = NotchStateMachine.reduce(state: state, event: .cycleTab(delta: 1))
        #expect(notifState.mode == .expanded(.notifications))
        #expect(notifState.unreadNotifications == 0)
        #expect(effects.contains(.markNotificationsRead))

        let (wrapped, _) = NotchStateMachine.reduce(state: notifState, event: .cycleTab(delta: 1))
        #expect(wrapped.mode == .expanded(.nowPlaying))
    }

    @Test("Live activity schedules payload-specific expiry and does not override expanded mode")
    func liveActivityFlow() {
        let note = NotchNotification(appName: "Slack", title: "Nuevo mensaje", body: "Deploy listo", source: .localChannel)
        let dormant = NotchMachineState(mode: .dormant, idleBehavior: .alcoveExact)

        let (toast, effects) = NotchStateMachine.reduce(state: dormant, event: .liveActivityTriggered(.notification(note)))
        #expect(toast.mode == .liveActivity(.notification(note)))
        #expect(effects == [.scheduleLiveActivityExpiry(seconds: NotchStateMachine.notificationLiveActivityDuration)])

        let (expired, _) = NotchStateMachine.reduce(state: toast, event: .liveActivityExpired)
        #expect(expired.mode == .dormant)

        // Track change uses shorter, subtle pulse duration (1.8s)
        let trackPayload = LiveActivityPayload.trackChanged(title: "Midnight", artist: "M83", artworkURL: nil)
        let ambient = NotchMachineState(mode: .ambient, idleBehavior: .alcoveExact, hasActiveMedia: true)
        let (trackPulse, trackEffects) = NotchStateMachine.reduce(
            state: ambient,
            event: .liveActivityTriggered(trackPayload)
        )
        #expect(trackPulse.mode == .liveActivity(trackPayload))
        #expect(trackEffects == [.scheduleLiveActivityExpiry(seconds: NotchStateMachine.trackChangePulseDuration)])

        let (backToAmbient, _) = NotchStateMachine.reduce(state: trackPulse, event: .liveActivityExpired)
        #expect(backToAmbient.mode == .ambient)

        // When already expanded, incoming live activity must not steal the active view
        let expanded = NotchMachineState(mode: .expanded(.system), activeTab: .system)
        let (stillExpanded, expandedEffects) = NotchStateMachine.reduce(
            state: expanded,
            event: .liveActivityTriggered(.notification(note))
        )
        #expect(stillExpanded.mode == .expanded(.system))
        #expect(expandedEffects.isEmpty)
    }

    @Test("Hovering a notification live activity opens notifications tab and marks read")
    func hoveringNotificationLiveActivityOpensInbox() {
        let note = NotchNotification(appName: "Mail", title: "Factura", body: "Adjunta", source: .macOSBanner)
        let toast = NotchMachineState(mode: .liveActivity(.notification(note)), unreadNotifications: 1)

        let (expanded, effects) = NotchStateMachine.reduce(state: toast, event: .hoverEntered)
        #expect(expanded.mode == .expanded(.notifications))
        #expect(effects.contains(.cancelLiveActivityExpiry))
        #expect(effects.contains(.markNotificationsRead))
    }

    @Test("Alcove exact mode returns to dormant when media stops and no unread alerts exist")
    func alcoveExactDormantTransition() {
        var state = NotchMachineState(mode: .ambient, idleBehavior: .alcoveExact, hasActiveMedia: true)
        (state, _) = NotchStateMachine.reduce(state: state, event: .mediaActivityChanged(hasActiveMedia: false))
        #expect(state.mode == .dormant)

        (state, _) = NotchStateMachine.reduce(state: state, event: .unreadCountChanged(2))
        #expect(state.mode == .ambient)

        (state, _) = NotchStateMachine.reduce(state: state, event: .unreadCountChanged(0))
        #expect(state.mode == .dormant)
    }
}
