import AppKit
import NotchCore
import QuartzCore
import SwiftUI

/// Alcove / iOS Dynamic Island 5-bar organic audio spectrum running 100% inside WindowServer GPU
/// via CoreAnimation `CABasicAnimation` — zero SwiftUI body ticks, ~0% CPU in NotchApp.
struct DynamicWaveformView: View {
    let isPlaying: Bool
    let tint: Color
    let isPausedForSystem: Bool
    var barCount: Int = 5
    var height: CGFloat = 14

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shouldAnimate: Bool {
        isPlaying && !reduceMotion && !isPausedForSystem
    }

    private var totalWidth: CGFloat {
        CGFloat(barCount) * 1.8 + CGFloat(max(0, barCount - 1)) * 1.8
    }

    var body: some View {
        CoreAnimationWaveformRepresentable(
            isAnimating: shouldAnimate,
            isPlayingStatic: isPlaying,
            color: NSColor(tint),
            barCount: barCount,
            maxHeight: height
        )
        .frame(width: totalWidth, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct CoreAnimationWaveformRepresentable: NSViewRepresentable {
    let isAnimating: Bool
    let isPlayingStatic: Bool
    let color: NSColor
    let barCount: Int
    let maxHeight: CGFloat

    func makeNSView(context: Context) -> WaveformLayerHostView {
        WaveformLayerHostView(barCount: barCount, maxHeight: maxHeight)
    }

    func updateNSView(_ nsView: WaveformLayerHostView, context: Context) {
        nsView.configure(isAnimating: isAnimating, isPlayingStatic: isPlayingStatic, color: color)
    }
}

private final class WaveformLayerHostView: NSView {
    private var bars: [CALayer] = []
    private var currentlyAnimating = false

    init(barCount: Int, maxHeight: CGFloat) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = false
        setupBars(count: barCount, maxHeight: maxHeight)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    private func setupBars(count: Int, maxHeight: CGFloat) {
        let barWidth: CGFloat = 1.8
        let spacing: CGFloat = 1.8

        for index in 0..<count {
            let bar = CALayer()
            bar.cornerRadius = barWidth / 2.0
            bar.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            let x = CGFloat(index) * (barWidth + spacing) + barWidth / 2.0
            bar.bounds = CGRect(x: 0, y: 0, width: barWidth, height: maxHeight)
            bar.position = CGPoint(x: x, y: maxHeight / 2.0)
            bar.transform = CATransform3DMakeScale(1.0, 0.24, 1.0)
            layer?.addSublayer(bar)
            bars.append(bar)
        }
    }

    func configure(isAnimating: Bool, isPlayingStatic: Bool, color: NSColor) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let cgColor = color.cgColor
        for bar in bars {
            bar.backgroundColor = cgColor
        }
        CATransaction.commit()

        if isAnimating {
            guard !currentlyAnimating else { return }
            currentlyAnimating = true
            let profiles: [(from: CGFloat, to: CGFloat, duration: CFTimeInterval, delay: CFTimeInterval)] = [
                (0.22, 0.72, 0.44, 0.00),
                (0.32, 0.98, 0.34, 0.11),
                (0.26, 0.88, 0.40, 0.22),
                (0.35, 1.00, 0.32, 0.06),
                (0.20, 0.68, 0.46, 0.18),
            ]
            for (index, bar) in bars.enumerated() {
                let profile = profiles[index % profiles.count]
                let anim = CABasicAnimation(keyPath: "transform.scale.y")
                anim.fromValue = profile.from
                anim.toValue = profile.to
                anim.duration = profile.duration
                anim.beginTime = CACurrentMediaTime() + profile.delay
                anim.autoreverses = true
                anim.repeatCount = .infinity
                anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                anim.isRemovedOnCompletion = false
                bar.add(anim, forKey: "alcoveWave")
            }
        } else {
            currentlyAnimating = false
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let staticHeights: [CGFloat] = [0.35, 0.62, 0.48, 0.70, 0.32]
            for (index, bar) in bars.enumerated() {
                bar.removeAnimation(forKey: "alcoveWave")
                let scale: CGFloat = isPlayingStatic ? staticHeights[index % staticHeights.count] : 0.24
                bar.transform = CATransform3DMakeScale(1.0, scale, 1.0)
            }
            CATransaction.commit()
        }
    }
}

/// Delicate album-art radial glow clipped cleanly inside the obsidian Dynamic Island.
struct AmbientAuraView: View {
    let tint: AmbientTint
    let intensity: Double

    var body: some View {
        RadialGradient(
            colors: [
                Color(red: tint.red, green: tint.green, blue: tint.blue).opacity(intensity),
                Color.clear,
            ],
            center: UnitPoint(x: 0.20, y: 0.56),
            startRadius: 8,
            endRadius: 230
        )
        .allowsHitTesting(false)
    }
}

/// Crisp hairline ring gauge for CPU / RAM percentages.
struct HairlineRingGauge: View {
    let progress: Double
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat

    init(progress: Double, color: Color, size: CGFloat = 18, lineWidth: CGFloat = 2.0) {
        self.progress = min(max(progress, 0), 1)
        self.color = color
        self.size = size
        self.lineWidth = lineWidth
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.04, progress))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Refined Apple-style tactile button with stable bounds (no layout shift) and hover halo.
struct TactileIconButtonStyle: ButtonStyle {
    var diameter: CGFloat = 28
    var activeBackground: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        TactileButtonWrapper(
            configuration: configuration,
            diameter: diameter,
            activeBackground: activeBackground
        )
    }

    private struct TactileButtonWrapper: View {
        let configuration: Configuration
        let diameter: CGFloat
        let activeBackground: Bool
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .frame(width: diameter, height: diameter)
                .background(
                    Circle()
                        .fill(
                            activeBackground
                                ? Color.white.opacity(0.16)
                                : (isHovered ? Color.white.opacity(0.11) : Color.clear)
                        )
                )
                .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
                .animation(.easeOut(duration: 0.11), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.14), value: isHovered)
                .onHover { hovering in
                    isHovered = hovering
                }
        }
    }
}

/// Bespoke Apple-style micro battery indicator with proportional level fill,
/// positive terminal nub, semantic charging/low-power tint, and crisp tabular percentage.
struct MinimalBatteryIndicator: View {
    let percent: Int
    let isCharging: Bool
    let isOnACPower: Bool

    private var clampedPercent: Int {
        min(max(percent, 0), 100)
    }

    private var fillColor: Color {
        if isCharging {
            return NotchTokens.systemGreen
        }
        if clampedPercent <= 20 {
            return NotchTokens.systemCoral
        }
        if clampedPercent <= 30 {
            return NotchTokens.systemAmber
        }
        return Color.white.opacity(0.90)
    }

    private var statusText: String {
        if isCharging { return "Cargando" }
        return isOnACPower ? "Corriente" : "Batería"
    }

    var body: some View {
        HStack(spacing: 5) {
            if isCharging {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(NotchTokens.systemGreen)
                    .accessibilityHidden(true)
            }

            Text("\(clampedPercent)%")
                .font(NotchTokens.ambientMetricFont)
                .foregroundStyle(isCharging ? NotchTokens.textPrimary : NotchTokens.textSecondary)

            HStack(spacing: 1.5) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                        .stroke(Color.white.opacity(0.42), lineWidth: 1.0)
                        .frame(width: 20, height: 10)

                    RoundedRectangle(cornerRadius: 1.4, style: .continuous)
                        .fill(fillColor)
                        .frame(
                            width: max(2.0, 16.0 * CGFloat(clampedPercent) / 100.0),
                            height: 6.0
                        )
                        .padding(.leading, 2.0)
                }

                // Positive battery terminal nub
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.42))
                    .frame(width: 1.6, height: 4.0)
            }
            .accessibilityHidden(true)
        }
        .help("Batería: \(clampedPercent)% (\(statusText))")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Batería al \(clampedPercent) por ciento, \(statusText)")
    }
}

/// Clean Artwork Thumbnail bridging downsampled CGImage into SwiftUI with Apple continuous corners.
struct ArtworkThumbnailView: View {
    let artwork: CachedArtwork?
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let cgImage = artwork?.image {
                Image(decorative: cgImage, scale: 2.0)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.white.opacity(0.09)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundStyle(NotchTokens.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        )
        .accessibilityHidden(true)
    }
}

/// Sculptural, organic album cover hero used strictly inside the expanded Dynamic Island.
/// Features a soft chromatic bloom derived from the artwork's own palette, directional specular rim,
/// organic Apple Music play/pause breathing scale, and smooth track-switch crossfade.
struct ExpandedArtworkHeroView: View {
    let artwork: CachedArtwork?
    let isPlaying: Bool
    let accentColor: Color
    var size: CGFloat = 65
    var cornerRadius: CGFloat = 15
    var onTap: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    private var organicScale: CGFloat {
        if reduceMotion { return 1.0 }
        let playScale: CGFloat = isPlaying ? 1.0 : 0.92
        let hoverBoost: CGFloat = isHovered ? 1.03 : 1.0
        return playScale * hoverBoost
    }

    var body: some View {
        ZStack {
            // Soft chromatic ambient glow hovering organically behind the artwork
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(accentColor.opacity(isPlaying ? 0.34 : 0.14))
                .frame(width: size - 4, height: size - 4)
                .blur(radius: isPlaying ? 13 : 7)
                .offset(y: isPlaying ? 5 : 2)
                .allowsHitTesting(false)

            // Artwork surface with smooth crossfade on track change
            Group {
                if let cgImage = artwork?.image {
                    Image(decorative: cgImage, scale: 2.0)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.38, weight: .medium))
                            .foregroundStyle(NotchTokens.textSecondary)
                    }
                }
            }
            .id(artwork?.url ?? "artwork-placeholder")
            .transition(
                reduceMotion
                    ? .opacity
                    : .opacity.combined(with: .scale(scale: 0.94))
            )
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            // Directional specular glass rim (light catches top-left, softens into obsidian below)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.28),
                                accentColor.opacity(0.14),
                                Color.white.opacity(0.05),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
            )
            .shadow(color: Color.black.opacity(0.48), radius: 6, x: 0, y: 3)
        }
        .frame(width: size, height: size)
        .scaleEffect(organicScale)
        .animation(
            reduceMotion ? NotchTokens.reducedMotion : .spring(duration: 0.32, bounce: 0.14),
            value: isPlaying
        )
        .animation(.easeOut(duration: 0.16), value: isHovered)
        .animation(NotchTokens.contentReveal, value: artwork?.url)
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            onTap?()
        }
        .help("Abrir Spotify")
        .accessibilityHidden(true)
    }
}
