import NotchCore
import SwiftUI

struct NotchRootView: View {
    let store: NotchStore
    let geometryHolder: GeometryHolder

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var previousMode: NotchMode = .dormant

    private var mode: NotchMode { store.mode }
    private var geometry: NotchGeometry { geometryHolder.geometry }

    private var silhouetteSize: CGSize {
        NotchTokens.totalSilhouetteSize(
            for: mode,
            geometry: geometry,
            hasActiveMedia: store.trackState.hasActiveTrack,
            unreadCount: store.unreadCount,
            hasNotifications: !store.notifications.isEmpty,
            idleBehavior: store.idleBehavior
        )
    }

    private var topRadius: CGFloat { NotchTokens.topEarRadius(for: mode) }
    private var bottomRadius: CGFloat { NotchTokens.bottomCornerRadius(for: mode) }

    private var isSubtleTrackPulse: Bool {
        if case .liveActivity(.trackChanged) = mode { return true }
        return false
    }

    private var showsFloatingRim: Bool {
        mode.isExpanded || (mode.isLiveActivity && !isSubtleTrackPulse)
    }

    private var transitionAnimation: Animation {
        if reduceMotion {
            return NotchTokens.reducedMotion
        }
        switch (previousMode, mode) {
        case (.expanded, .expanded):
            return NotchTokens.morphSpring
        case (_, .expanded):
            return NotchTokens.openSpring
        case (_, .liveActivity(.trackChanged)), (.liveActivity(.trackChanged), .ambient):
            return NotchTokens.morphSpring
        case (_, .liveActivity):
            return NotchTokens.liveActivitySpring
        case (.expanded, _), (.liveActivity, _):
            return NotchTokens.closeSpring
        default:
            return NotchTokens.morphSpring
        }
    }

    private var shape: NotchShape {
        NotchShape(topCornerRadius: topRadius, bottomCornerRadius: bottomRadius)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            ZStack(alignment: .top) {
                // Pure hardware obsidian cutout matching MacBook Air M4 bezel
                shape
                    .fill(NotchTokens.obsidian)

                // Soft album-art ambient glow only when expanded or notification toast
                if showsFloatingRim, store.trackState.hasActiveTrack {
                    AmbientAuraView(
                        tint: store.artwork?.tint ?? .neutral,
                        intensity: mode.isExpanded ? 0.16 : 0.11
                    )
                    .clipShape(shape)
                    .animation(NotchTokens.contentReveal, value: store.artwork?.url)
                    .transition(.opacity)
                }

                // Active mode content clipped cleanly inside the morphing obsidian silhouette
                activeModeContent
                    .frame(width: silhouetteSize.width, height: silhouetteSize.height, alignment: .top)
                    .clipShape(shape)

                // Delicate bottom-weighted 0.5pt rim ONLY when expanded or notification toast (zero seam on resting/track pulse)
                if showsFloatingRim {
                    shape
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.0),
                                    Color.white.opacity(0.06),
                                    Color.white.opacity(0.14),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.5
                        )
                        .allowsHitTesting(false)
                }
            }
            .frame(width: silhouetteSize.width, height: silhouetteSize.height, alignment: .top)
            .shadow(
                color: Color.black.opacity(mode.isExpanded ? 0.48 : (showsFloatingRim ? 0.28 : 0)),
                radius: mode.isExpanded ? 18 : 9,
                x: 0,
                y: mode.isExpanded ? 9 : 4
            )
            // When dormant, matches exact 179×32 hardware notch invisibly
            .opacity(mode == .dormant ? 0.001 : 1.0)
            .animation(transitionAnimation, value: mode)
            .animation(transitionAnimation, value: silhouetteSize)
        }
        .frame(width: geometry.panelFrame.width, height: geometry.panelFrame.height, alignment: .top)
        .onChange(of: mode) { oldValue, _ in
            previousMode = oldValue
        }
    }

    @ViewBuilder
    private var activeModeContent: some View {
        switch mode {
        case .dormant:
            Color.clear

        case .ambient:
            AmbientNotchView(
                store: store,
                notchWidth: geometry.notchWidth,
                notchHeight: geometry.notchHeight,
                earInset: topRadius,
                onTap: store.handleAmbientClick
            )
            .transition(.opacity)

        case .liveActivity(let payload):
            LiveActivityView(
                payload: payload,
                artwork: store.artwork,
                notchWidth: geometry.notchWidth,
                notchHeight: geometry.notchHeight,
                isScreenAsleep: store.isScreenAsleep,
                earInset: topRadius,
                onTap: store.handleAmbientClick
            )
            .transition(
                (reduceMotion || isSubtleTrackPulse)
                    ? .opacity
                    : .opacity.combined(with: .scale(scale: 0.95, anchor: .top))
            )

        case .expanded(let tab):
            ExpandedNotchView(
                store: store,
                activeTab: tab,
                notchWidth: geometry.notchWidth,
                notchHeight: geometry.notchHeight,
                earInset: topRadius
            )
            .transition(
                reduceMotion
                    ? .opacity
                    : .opacity.combined(with: .scale(scale: 0.95, anchor: .top))
            )
        }
    }
}
