import NotchCore
import SwiftUI

/// Alcove-inspired expanded Dynamic Island shell.
/// Keeps the top `32pt` bar strictly aligned around the physical MacBook Air M4 camera notch (179pt)
/// and presents a pure-obsidian single-focus canvas below with swipe + tab switching.
struct ExpandedNotchView: View {
    let store: NotchStore
    let activeTab: ExpandedTab
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let earInset: CGFloat

    private var horizontalRail: CGFloat {
        earInset + 18
    }

    var body: some View {
        VStack(spacing: 0) {
            topHardwareAlignedBar
                .frame(height: notchHeight)

            contentBody
                .padding(.horizontal, horizontalRail)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var topHardwareAlignedBar: some View {
        HStack(spacing: 0) {
            // Left of physical camera notch: 3 crisp Alcove switcher icons locked to left grid rail
            HStack(spacing: 4) {
                ForEach(ExpandedTab.allCases, id: \.self) { tab in
                    tabButton(tab)
                }
            }
            .padding(.leading, horizontalRail)
            .frame(maxWidth: .infinity, alignment: .leading)

            // Exact MacBook Air M4 physical camera notch safe clearance (179pt)
            Color.clear
                .frame(width: notchWidth)

            // Right of physical camera notch: Apple micro-battery indicator locked to right grid rail
            HStack(spacing: 0) {
                if let battery = store.metrics.batteryPercent {
                    MinimalBatteryIndicator(
                        percent: battery,
                        isCharging: store.metrics.isCharging,
                        isOnACPower: store.metrics.isOnACPower
                    )
                }
            }
            .padding(.trailing, horizontalRail)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func tabButton(_ tab: ExpandedTab) -> some View {
        let isSelected = (activeTab == tab)
        return Button {
            store.selectTab(tab)
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? NotchTokens.textPrimary : NotchTokens.textTertiary)

                if tab == .notifications && store.unreadCount > 0 {
                    Circle()
                        .fill(NotchTokens.systemBlue)
                        .frame(width: 4.5, height: 4.5)
                        .offset(x: 2.5, y: -2)
                }
            }
        }
        .buttonStyle(TactileIconButtonStyle(diameter: 24, activeBackground: isSelected))
        .help("\(tab.label) (⌘\(tabShortcutDigit(tab)))")
        .accessibilityLabel(tab.label)
    }

    private func tabShortcutDigit(_ tab: ExpandedTab) -> Int {
        switch tab {
        case .nowPlaying: 1
        case .system: 2
        case .notifications: 3
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        switch activeTab {
        case .nowPlaying:
            SpotifyCardView(
                track: store.trackState,
                artwork: store.artwork,
                metrics: store.metrics,
                unreadCount: store.unreadCount,
                permission: store.spotifyPermission,
                isScreenAsleep: store.isScreenAsleep,
                onTogglePlayPause: store.togglePlayPause,
                onNext: store.nextTrack,
                onPrevious: store.previousTrack,
                onSeek: store.seek,
                onReconnect: store.refreshMediaPermission,
                onOpenSystem: { store.selectTab(.system) },
                onOpenNotifications: { store.selectTab(.notifications) }
            )
            .transition(.opacity)

        case .system:
            SystemMetricsView(
                metrics: store.metrics,
                cpuHistory: store.cpuHistory
            )
            .transition(.opacity)

        case .notifications:
            NotificationsInboxView(
                notifications: store.notifications,
                accessibilityPermission: store.accessibilityPermission,
                onDismiss: store.dismissNotification,
                onClearAll: store.clearAllNotifications,
                onRequestAccessibility: store.requestAccessibilityPermission,
                onSendTest: store.sendTestNotification
            )
            .transition(.opacity)
        }
    }
}
