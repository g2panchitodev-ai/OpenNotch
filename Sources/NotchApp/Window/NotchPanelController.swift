import AppKit
import NotchCore
import SwiftUI

private final class NotchHostingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Hosts the fixed-frame transparent NSPanel anchored to the physical MacBook Air M4 notch.
/// Because the NSWindow frame never resizes during open/close animations, all morphing runs
/// strictly inside the GPU compositor at 60/120fps with zero WindowServer jitter.
@MainActor
public final class NotchPanelController {
    private let panel: NotchHostingPanel
    private let store: NotchStore
    public private(set) var geometry: NotchGeometry

    private let geometryBox: GeometryHolder

    public init(store: NotchStore, geometry: NotchGeometry) {
        self.store = store
        self.geometry = geometry
        self.geometryBox = GeometryHolder(geometry: geometry)

        let panel = NotchHostingPanel(
            contentRect: geometry.panelFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none

        let rootView = NotchRootView(store: store, geometryHolder: geometryBox)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: geometry.panelFrame.size)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        panel.contentView = hostingView
        self.panel = panel
    }

    public func show() {
        panel.setFrame(geometry.panelFrame, display: false)
        panel.orderFrontRegardless()
    }

    public func updateGeometry(_ newGeometry: NotchGeometry) {
        guard newGeometry != geometry else { return }
        geometry = newGeometry
        geometryBox.geometry = newGeometry
        panel.setFrame(newGeometry.panelFrame, display: true)
    }

    public func setMouseInteractive(_ interactive: Bool) {
        let shouldIgnore = !interactive
        if panel.ignoresMouseEvents != shouldIgnore {
            panel.ignoresMouseEvents = shouldIgnore
        }
    }

    public func makeKeyIfNeeded() {
        if !panel.isKeyWindow {
            panel.makeKey()
        }
    }

    public func currentHitRect() -> CGRect {
        let size = NotchTokens.totalSilhouetteSize(
            for: store.mode,
            geometry: geometry,
            hasActiveMedia: store.trackState.hasActiveTrack,
            unreadCount: store.unreadCount,
            hasNotifications: !store.notifications.isEmpty,
            idleBehavior: store.idleBehavior
        )
        return geometry.interactiveRect(for: store.mode, visualSize: size)
    }
}

@MainActor
@Observable
final class GeometryHolder {
    var geometry: NotchGeometry

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }
}
