import AppKit
import NotchCore
import ServiceManagement

@MainActor
public final class StatusBarController: NSObject, NSMenuDelegate {
    private let store: NotchStore
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    private let toggleItem = NSMenuItem(title: "Abrir / Cerrar Notch", action: #selector(toggleNotch), keyEquivalent: "n")
    private let testNotificationItem = NSMenuItem(title: "Enviar notificación de prueba", action: #selector(sendTestNotification), keyEquivalent: "")
    private let alcoveExactItem = NSMenuItem(title: "Reposo: Exacto al Mac (Alcove)", action: #selector(selectAlcoveExact), keyEquivalent: "")
    private let alwaysMetricsItem = NSMenuItem(title: "Reposo: Mostrar CPU en alas", action: #selector(selectAlwaysMetrics), keyEquivalent: "")
    private let launchAtLoginItem = NSMenuItem(title: "Abrir al iniciar sesión", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let spotifyPermissionItem = NSMenuItem(title: "Spotify: Verificando…", action: #selector(refreshSpotify), keyEquivalent: "")
    private let accessibilityPermissionItem = NSMenuItem(title: "Accesibilidad: Verificando…", action: #selector(requestAccessibility), keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "Salir de OpenNotch", action: #selector(quitApp), keyEquivalent: "q")

    public init(store: NotchStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let symbol = NSImage(
                systemSymbolName: "rectangle.topthird.inset.filled",
                accessibilityDescription: "OpenNotch"
            )
            symbol?.isTemplate = true
            button.image = symbol
            button.toolTip = "OpenNotch (⌥⌘N)"
        }

        toggleItem.keyEquivalentModifierMask = [.option, .command]

        for item in [
            toggleItem,
            testNotificationItem,
            alcoveExactItem,
            alwaysMetricsItem,
            launchAtLoginItem,
            spotifyPermissionItem,
            accessibilityPermissionItem,
            quitItem,
        ] {
            item.target = self
        }

        menu.delegate = self
        menu.addItem(toggleItem)
        menu.addItem(testNotificationItem)
        menu.addItem(.separator())
        menu.addItem(alcoveExactItem)
        menu.addItem(alwaysMetricsItem)
        menu.addItem(.separator())
        menu.addItem(launchAtLoginItem)
        menu.addItem(.separator())
        menu.addItem(spotifyPermissionItem)
        menu.addItem(accessibilityPermissionItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    public func menuWillOpen(_ menu: NSMenu) {
        store.refreshAccessibilityPermission()
        alcoveExactItem.state = (store.idleBehavior == .alcoveExact) ? .on : .off
        alwaysMetricsItem.state = (store.idleBehavior == .alwaysShowMetrics) ? .on : .off
        launchAtLoginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off

        switch store.spotifyPermission {
        case .granted:
            spotifyPermissionItem.title = "Spotify: Conectado ✓"
        case .denied:
            spotifyPermissionItem.title = "Spotify: Sin permiso (Reintentar)"
        case .unknown:
            spotifyPermissionItem.title = "Spotify: Conectar ahora"
        }

        switch store.accessibilityPermission {
        case .granted:
            accessibilityPermissionItem.title = "Notificaciones macOS: Activo ✓"
        case .denied, .unknown:
            accessibilityPermissionItem.title = "Activar Notificaciones macOS (Accesibilidad)"
        }
    }

    @objc private func toggleNotch() {
        store.toggleFromShortcut()
    }

    @objc private func sendTestNotification() {
        store.sendTestNotification()
    }

    @objc private func selectAlcoveExact() {
        store.setIdleBehavior(.alcoveExact)
    }

    @objc private func selectAlwaysMetrics() {
        store.setIdleBehavior(.alwaysShowMetrics)
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            // Gracefully ignore when launched from a transient path outside /Applications
        }
    }

    @objc private func refreshSpotify() {
        store.refreshMediaPermission()
    }

    @objc private func requestAccessibility() {
        store.requestAccessibilityPermission()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
