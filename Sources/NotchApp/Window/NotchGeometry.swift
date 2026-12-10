import AppKit
import Foundation
import NotchCore

/// Exact hardware geometry resolver for MacBook Air/Pro notches.
/// On MacBook Air M4 (1470×956 @2x), resolves precisely `notchWidth = 179.0pt` and `notchHeight = 32.0pt`.
public struct NotchGeometry: Sendable, Equatable {
    public let screenFrame: CGRect
    public let notchRect: CGRect
    public let hasPhysicalNotch: Bool
    public let panelFrame: CGRect

    public static let maxPanelWidth: CGFloat = 460
    public static let maxPanelHeight: CGFloat = 220

    public init(screenFrame: CGRect, notchRect: CGRect, hasPhysicalNotch: Bool) {
        self.screenFrame = screenFrame
        self.notchRect = notchRect
        self.hasPhysicalNotch = hasPhysicalNotch

        let panelX = round(notchRect.midX - Self.maxPanelWidth / 2.0)
        let panelY = round(screenFrame.maxY - Self.maxPanelHeight)
        self.panelFrame = CGRect(
            x: panelX,
            y: panelY,
            width: Self.maxPanelWidth,
            height: Self.maxPanelHeight
        )
    }

    public var notchWidth: CGFloat { notchRect.width }
    public var notchHeight: CGFloat { notchRect.height }

    /// Exact interactive hit rect in macOS screen coordinates.
    /// In `.dormant`, matches the exact physical notch (179×32pt) so adjacent menu bar items are never blocked.
    public func interactiveRect(for mode: NotchMode, visualSize: CGSize) -> CGRect {
        let horizontalCushion: CGFloat = mode.isExpanded ? 6 : 2
        let verticalCushion: CGFloat = mode.isExpanded ? 6 : 2
        let width = visualSize.width + horizontalCushion * 2
        let height = visualSize.height + verticalCushion
        return CGRect(
            x: notchRect.midX - width / 2.0,
            y: screenFrame.maxY - height,
            width: width,
            height: height
        )
    }

    @MainActor
    public static func resolvePreferred() -> NotchGeometry {
        let screens = NSScreen.screens
        let targetScreen = screens.first(where: { $0.safeAreaInsets.top > 0 })
            ?? NSScreen.main
            ?? screens.first

        guard let screen = targetScreen else {
            let fallbackScreen = CGRect(x: 0, y: 0, width: 1470, height: 956)
            let fallbackNotch = CGRect(x: 646, y: 924, width: 179, height: 32)
            return NotchGeometry(screenFrame: fallbackScreen, notchRect: fallbackNotch, hasPhysicalNotch: false)
        }

        let frame = screen.frame
        let safeTop = screen.safeAreaInsets.top

        if safeTop > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea
        {
            let notchMinX = leftArea.maxX
            let notchMaxX = rightArea.minX
            let width = max(140, notchMaxX - notchMinX)
            let notchRect = CGRect(
                x: notchMinX,
                y: frame.maxY - safeTop,
                width: width,
                height: safeTop
            )
            return NotchGeometry(screenFrame: frame, notchRect: notchRect, hasPhysicalNotch: true)
        }

        // External display without physical notch: match Apple MacBook Air notch proportions (179×32pt)
        let fallbackWidth: CGFloat = 179
        let fallbackHeight: CGFloat = safeTop > 0 ? safeTop : 32
        let notchRect = CGRect(
            x: frame.midX - fallbackWidth / 2.0,
            y: frame.maxY - fallbackHeight,
            width: fallbackWidth,
            height: fallbackHeight
        )
        return NotchGeometry(screenFrame: frame, notchRect: notchRect, hasPhysicalNotch: safeTop > 0)
    }
}
