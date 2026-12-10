import NotchCore
import SwiftUI

/// Pure-obsidian Alcove Alerts inbox with subtle row hover wash and crisp WCAG typography.
struct NotificationsInboxView: View {
    let notifications: [NotchNotification]
    let accessibilityPermission: PermissionState
    let onDismiss: (UUID) -> Void
    let onClearAll: () -> Void
    let onRequestAccessibility: () -> Void
    let onSendTest: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if accessibilityPermission != .granted {
                accessibilityPromptRow
            }

            if notifications.isEmpty {
                emptyInbox
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(notifications) { item in
                            NotificationListRow(item: item) {
                                onDismiss(item.id)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack {
                    Text("\(notifications.count) reciente\(notifications.count == 1 ? "" : "s")")
                        .font(NotchTokens.microFont)
                        .foregroundStyle(NotchTokens.textTertiary)

                    Spacer()

                    Button("Probar", action: onSendTest)
                        .font(NotchTokens.microFont)
                        .foregroundStyle(NotchTokens.textSecondary)
                        .buttonStyle(.plain)

                    Text("·")
                        .foregroundStyle(NotchTokens.textTertiary)

                    Button("Limpiar todo", action: onClearAll)
                        .font(NotchTokens.microFont)
                        .foregroundStyle(NotchTokens.textPrimary)
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var accessibilityPromptRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "bell.badge")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(NotchTokens.systemBlue)

            Text("Activa Accesibilidad para capturar banners de macOS")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(NotchTokens.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button("Activar", action: onRequestAccessibility)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(NotchTokens.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(NotchTokens.systemBlue))
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(NotchTokens.systemBlue.opacity(0.14))
        )
    }

    private var emptyInbox: some View {
        VStack(spacing: 8) {
            Image(systemName: "bell")
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(NotchTokens.textTertiary)

            Text("Sin notificaciones recientes")
                .font(NotchTokens.captionFont)
                .foregroundStyle(NotchTokens.textSecondary)

            Button(action: onSendTest) {
                Text("Enviar prueba")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(NotchTokens.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4.5)
                    .background(Capsule().fill(NotchTokens.pillWash))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct NotificationListRow: View {
    let item: NotchNotification
    let onDismiss: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(item.isRead ? Color.white.opacity(0.24) : NotchTokens.systemBlue)
                .frame(width: 5.5, height: 5.5)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 6) {
                    Text(item.appName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchTokens.textTertiary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(relativeTimestamp(item.receivedAt))
                        .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(NotchTokens.textTertiary)
                }

                Text(item.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(NotchTokens.textPrimary)
                    .lineLimit(1)

                if !item.body.isEmpty {
                    Text(item.body)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(NotchTokens.textSecondary)
                        .lineLimit(2)
                }
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(NotchTokens.textSecondary)
            }
            .buttonStyle(TactileIconButtonStyle(diameter: 20))
            .opacity(isHovered ? 1 : 0.35)
            .accessibilityLabel("Descartar notificación")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovered ? Color.white.opacity(0.065) : Color.clear)
        )
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private func relativeTimestamp(_ date: Date) -> String {
        let elapsed = max(0, Int(Date().timeIntervalSince(date)))
        if elapsed < 60 { return "ahora" }
        let minutes = elapsed / 60
        if minutes < 60 { return "\(minutes)m" }
        return "\(minutes / 60)h"
    }
}
