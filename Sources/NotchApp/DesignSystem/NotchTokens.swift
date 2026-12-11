import NotchCore
import SwiftUI

/// Alcove-inspired design tokens calibrated to the MacBook Air M4 hardware notch (179×32pt)
/// and audited for WCAG AA/AAA dark-surface contrast (ui-ux-pro-max).
enum NotchTokens {
    // MARK: - Exact Hardware & Dynamic Island Proportions
    /// Sleek Alcove wing width per side when music or an alert is active (exact same 32pt height as hardware notch).
    static let ambientWingWidth: CGFloat = 34
    /// Subtle breathing expansion per ear on track change (only +10pt wider, exact 32pt height, artwork only).
    static let trackPulseWingWidth: CGFloat = 44

    /// Returns the *inner body* size (between vertical walls) for each mode.
    /// Top concave bezel fillets extend cleanly outward from `bodySize.width` by `topEarRadius` per side.
    static func bodySize(
        for mode: NotchMode,
        geometry: NotchGeometry,
        hasActiveMedia: Bool,
        unreadCount: Int,
        hasNotifications: Bool,
        idleBehavior: IdleBehavior
    ) -> CGSize {
        let hwWidth = geometry.notchWidth       // Exact 179.0 pt on MacBook Air M4
        let hwHeight = geometry.notchHeight     // Exact 32.0 pt on MacBook Air M4

        switch mode {
        case .dormant:
            // Pixel-exact match to Apple's physical MacBook Air M4 notch
            return CGSize(width: hwWidth, height: hwHeight)

        case .ambient:
            if hasActiveMedia {
                // Sleek symmetric Alcove ears: 20×20 art on left, 5-bar waveform on right, exact 32pt height
                return CGSize(width: hwWidth + ambientWingWidth * 2, height: hwHeight)
            } else if unreadCount > 0 || idleBehavior == .alwaysShowMetrics {
                // Ultra-slim symmetric ears at exact 32pt height
                return CGSize(width: hwWidth + ambientWingWidth * 2, height: hwHeight)
            }
            return CGSize(width: hwWidth, height: hwHeight)

        case .liveActivity(let payload):
            switch payload {
            case .trackChanged:
                // Ultra-subtle horizontal micro-breath at the EXACT 32pt hardware notch height (no downward drop)
                return CGSize(width: hwWidth + trackPulseWingWidth * 2, height: hwHeight)
            case .notification:
                return CGSize(width: max(358, hwWidth + 178), height: max(56, hwHeight + 24))
            }

        case .expanded(let tab):
            let expandedWidth = max(396, hwWidth + 216)
            switch tab {
            case .nowPlaying:
                return CGSize(width: expandedWidth, height: hasActiveMedia ? 176 : 132)
            case .system:
                return CGSize(width: expandedWidth, height: 172)
            case .notifications:
                return CGSize(width: expandedWidth, height: hasNotifications ? 182 : 132)
            }
        }
    }

    /// Total visual bounding box including outward concave top bezel fillets.
    static func totalSilhouetteSize(
        for mode: NotchMode,
        geometry: NotchGeometry,
        hasActiveMedia: Bool,
        unreadCount: Int,
        hasNotifications: Bool,
        idleBehavior: IdleBehavior
    ) -> CGSize {
        let body = bodySize(
            for: mode,
            geometry: geometry,
            hasActiveMedia: hasActiveMedia,
            unreadCount: unreadCount,
            hasNotifications: hasNotifications,
            idleBehavior: idleBehavior
        )
        let ear = topEarRadius(for: mode)
        return CGSize(width: body.width + ear * 2, height: body.height)
    }

    static func topEarRadius(for mode: NotchMode) -> CGFloat {
        switch mode {
        case .dormant: 6      // Matches Apple's physical top bezel fillet
        case .ambient: 8      // Smooth continuation of the physical top bezel
        case .liveActivity(.trackChanged): 9
        case .liveActivity(.notification): 12
        case .expanded: 14
        }
    }

    static func bottomCornerRadius(for mode: NotchMode) -> CGFloat {
        switch mode {
        case .dormant: 10     // Matches Apple's physical notch bottom radius (~10pt)
        case .ambient: 11     // Razor-faithful to hardware notch curve
        case .liveActivity(.trackChanged): 12
        case .liveActivity(.notification): 22
        case .expanded: 26    // Lush Alcove / iOS Dynamic Island squircle
        }
    }

    // MARK: - Alcove Fluid Elastic Motion (Fast, Organic, Zero-Sluggishness)
    static let openSpring = Animation.spring(duration: 0.30, bounce: 0.16)
    static let closeSpring = Animation.spring(duration: 0.22, bounce: 0.05)
    static let morphSpring = Animation.spring(duration: 0.25, bounce: 0.10)
    static let liveActivitySpring = Animation.spring(duration: 0.28, bounce: 0.14)
    static let contentReveal = Animation.easeOut(duration: 0.17)
    static let reducedMotion = Animation.easeInOut(duration: 0.14)

    // MARK: - Semantic Pure-Obsidian Palette (WCAG AA/AAA Verified on #000000)
    static let obsidian = Color.black
    static let pillWash = Color.white.opacity(0.085)
    static let pillWashHover = Color.white.opacity(0.14)
    static let hairline = Color.white.opacity(0.10)
    static let subtleSeparator = Color.white.opacity(0.09)

    /// 96% white on #000000 (~19.5:1)
    static let textPrimary = Color.white.opacity(0.96)
    /// 68% white on #000000 (~9.6:1, exceeds WCAG AAA)
    static let textSecondary = Color.white.opacity(0.68)
    /// 52% white on #000000 (~5.6:1, exceeds WCAG AA 4.5:1)
    static let textTertiary = Color.white.opacity(0.52)

    static let systemGreen = Color(red: 0.19, green: 0.84, blue: 0.36)
    static let systemAmber = Color(red: 1.00, green: 0.84, blue: 0.04)
    static let systemCoral = Color(red: 1.00, green: 0.27, blue: 0.23)
    static let systemBlue = Color(red: 0.04, green: 0.52, blue: 1.00)

    static func resourceColor(percent: Double) -> Color {
        if percent >= 85 { return systemCoral }
        if percent >= 65 { return systemAmber }
        return systemGreen
    }

    static func pressureColor(_ level: MemoryPressureLevel) -> Color {
        switch level {
        case .normal: systemGreen
        case .elevated: systemAmber
        case .critical: systemCoral
        }
    }

    static func thermalColor(_ level: ThermalLevel) -> Color {
        switch level {
        case .nominal: systemGreen
        case .fair: systemAmber
        case .serious, .critical: systemCoral
        }
    }

    // MARK: - Apple SF Pro Typography & Monospaced Tabular Numerals
    static let trackTitleFont = Font.system(size: 13.5, weight: .semibold, design: .default)
    static let trackArtistFont = Font.system(size: 11.5, weight: .regular, design: .default)
    static let headerPillFont = Font.system(size: 10.5, weight: .medium, design: .default)
    static let captionFont = Font.system(size: 10.5, weight: .medium, design: .default)
    static let microFont = Font.system(size: 9.5, weight: .semibold, design: .default)
    static let metricFont = Font.system(size: 11.5, weight: .medium, design: .rounded).monospacedDigit()
    static let metricLargeFont = Font.system(size: 17, weight: .semibold, design: .rounded).monospacedDigit()
    static let ambientMetricFont = Font.system(size: 10.5, weight: .medium, design: .rounded).monospacedDigit()
}
