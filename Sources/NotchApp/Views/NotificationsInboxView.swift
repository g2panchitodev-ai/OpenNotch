import NotchCore
import SwiftUI

/// Minimalist, creative Apple-obsidian Alerts inbox.
/// Features a serene empty state, smart per-app micro-emblems, 2-line scannable rows
/// where hover seamlessly swaps timestamp → dismiss, soft bottom scroll mask, and a quiet footer.
struct NotificationsInboxView: View {
    let notifications: [NotchNotification]
    let accessibilityPermission: PermissionState
    let onDismiss: (UUID) -> Void
    let onClearAll: () -> Void
    let onRequestAccessibility: () -> Void
    let onSendTest: () -> Void

    var body: some View {
        if notifications.isEmpty {
            emptyState
        } else {
            populatedInbox
        }
    }

    // MARK: - Serene Minimal Empty State

    private var emptyState: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                // Subtle concentric halo emblem
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.07), lineWidth: 0.75)
                        .frame(width: 34, height: 34)

                    Circle()
                        .fill(Color.white.opacity(0.05))
                        .frame(width: 24, height: 24)

                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textSecondary)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text("Todo al día")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textPrimary)

                    Text(
                        accessibilityPermission == .granted
                            ? "Escuchando alertas de macOS"
                            : "Sin alertas recientes"
                    )
                    .font(.system(size: 10.5, weight: .regular))
                    .foregroundStyle(NotchTokens.textTertiary)
                }

                Spacer(minLength: 4)

                Button(action: onSendTest) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(NotchTokens.textSecondary)
                }
                .buttonStyle(TactileIconButtonStyle(diameter: 26))
                .help("Enviar alerta de prueba")
                .accessibilityLabel("Enviar alerta de prueba")
            }

            if accessibilityPermission != .granted {
                Rectangle()
                    .fill(NotchTokens.subtleSeparator)
                    .frame(height: 0.5)

                Button(action: onRequestAccessibility) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(NotchTokens.systemBlue)
                            .frame(width: 5, height: 5)
                        Text("Activar captura de banners macOS")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(NotchTokens.textSecondary)
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(NotchTokens.textTertiary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(Color.white.opacity(0.045)))
                }
                .buttonStyle(.plain)
                .help("Abrir permiso de Accesibilidad en macOS")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    // MARK: - Populated Alert Stream

    private var populatedInbox: some View {
        VStack(spacing: 6) {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(notifications) { item in
                        NotificationStreamRow(item: item) {
                            onDismiss(item.id)
                        }
                    }
                }
                .padding(.bottom, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .mask(
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(
                        colors: [Color.black, Color.black.opacity(notifications.count > 2 ? 0.15 : 1.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 14)
                }
            )

            // Whisper-quiet footer matching Music's micro-pill visual weight
            HStack(spacing: 8) {
                if accessibilityPermission == .granted {
                    HStack(spacing: 4.5) {
                        Circle()
                            .fill(NotchTokens.systemGreen.opacity(0.85))
                            .frame(width: 4.5, height: 4.5)
                        Text("macOS activo")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(NotchTokens.textTertiary)
                    }
                } else {
                    Button(action: onRequestAccessibility) {
                        HStack(spacing: 4.5) {
                            Circle()
                                .fill(NotchTokens.systemBlue)
                                .frame(width: 4.5, height: 4.5)
                            Text("Activar macOS")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(NotchTokens.textSecondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Activar Accesibilidad para capturar banners del sistema")
                }

                Spacer(minLength: 4)

                Button(action: onSendTest) {
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(NotchTokens.textTertiary)
                }
                .buttonStyle(TactileIconButtonStyle(diameter: 18))
                .help("Enviar alerta de prueba")
                .accessibilityLabel("Enviar alerta de prueba")

                Button(action: onClearAll) {
                    Text("Limpiar")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Limpiar todas las alertas")
            }
            .padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Smart App Emblem (Shared with LiveActivityView)

struct NotificationAppEmblem: View {
    let appName: String
    let isUnread: Bool
    var size: CGFloat = 26

    private var descriptor: (symbol: String?, tint: Color) {
        let key = appName.lowercased()
        if key.contains("notch") {
            return ("rectangle.topthird.inset.filled", Color(red: 0.84, green: 0.31, blue: 0.04))
        }
        if key.contains("terminal") || key.contains("iterm") || key.contains("ghostty") || key.contains("warp") {
            return ("terminal", Color.white.opacity(0.78))
        }
        if key.contains("mail") || key.contains("correo") || key.contains("spark") {
            return ("envelope.fill", NotchTokens.systemBlue)
        }
        if key.contains("calendar") || key.contains("calendario") {
            return ("calendar", NotchTokens.systemCoral)
        }
        if key.contains("message") || key.contains("mensajes") || key.contains("whatsapp") {
            return ("message.fill", NotchTokens.systemGreen)
        }
        if key.contains("slack") || key.contains("discord") || key.contains("teams") {
            return ("bubble.left.and.bubble.right.fill", Color(red: 0.56, green: 0.45, blue: 0.96))
        }
        if key.contains("spotify") || key.contains("music") {
            return ("music.note", NotchTokens.systemGreen)
        }
        if key.contains("github") || key.contains("xcode") || key.contains("swift") || key.contains("deploy") {
            return ("hammer.fill", NotchTokens.systemAmber)
        }
        return (nil, deterministicTint(for: key))
    }

    private var initialLetter: String {
        let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.first.map { String($0).uppercased() } ?? "N"
    }

    var body: some View {
        let info = descriptor
        ZStack(alignment: .topTrailing) {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                    .fill(info.tint.opacity(0.16))
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                            .stroke(info.tint.opacity(0.28), lineWidth: 0.5)
                    )

                if let symbol = info.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(info.tint)
                } else {
                    Text(initialLetter)
                        .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                        .foregroundStyle(info.tint)
                }
            }
            .frame(width: size, height: size)

            if isUnread {
                Circle()
                    .fill(NotchTokens.systemBlue)
                    .frame(width: 5.5, height: 5.5)
                    .overlay(Circle().stroke(Color.black, lineWidth: 1.0))
                    .offset(x: 2, y: -2)
            }
        }
        .accessibilityHidden(true)
    }

    private func deterministicTint(for key: String) -> Color {
        let palette: [Color] = [
            NotchTokens.systemBlue,
            Color(red: 0.84, green: 0.31, blue: 0.04),
            NotchTokens.systemGreen,
            NotchTokens.systemAmber,
            Color(red: 0.64, green: 0.52, blue: 0.96),
            Color(red: 0.36, green: 0.78, blue: 0.96),
        ]
        let hash = key.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }
}

// MARK: - 2-Line Scannable Alert Row (Hover Swaps Time → Dismiss)

private struct NotificationStreamRow: View {
    let item: NotchNotification
    let onDismiss: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            NotificationAppEmblem(appName: item.appName, isUnread: !item.isRead, size: 26)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(item.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(NotchTokens.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(item.appName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(NotchTokens.textTertiary)
                        .lineLimit(1)

                    if !item.body.isEmpty {
                        Text("·")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.24))

                        Text(item.body)
                            .font(.system(size: 10.5, weight: .regular))
                            .foregroundStyle(NotchTokens.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Seamless hover swap: quiet timestamp at rest, crisp dismiss button on hover
            ZStack {
                if isHovered {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(NotchTokens.textSecondary)
                    }
                    .buttonStyle(TactileIconButtonStyle(diameter: 20))
                    .accessibilityLabel("Descartar notificación")
                    .transition(.opacity.combined(with: .scale(scale: 0.85)))
                } else {
                    Text(relativeTimestamp(item.receivedAt))
                        .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(NotchTokens.textTertiary)
                        .transition(.opacity)
                }
            }
            .frame(width: 28, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovered ? Color.white.opacity(0.06) : Color.clear)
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
