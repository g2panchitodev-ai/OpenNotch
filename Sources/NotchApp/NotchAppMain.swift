import AppKit
import Foundation
import NotchCore

@main
@MainActor
final class NotchApplicationDelegate: NSObject, NSApplicationDelegate {
    private var store: NotchStore?
    private var panelController: NotchPanelController?
    private var interactionMonitor: GlobalInteractionMonitor?
    private var statusBarController: StatusBarController?
    private var systemObservers: [NSObjectProtocol] = []

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = NotchApplicationDelegate()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let mediaService = SpotifyService()
        let telemetryService = SystemMonitorService()
        let notificationService = NotificationCaptureService()

        let store = NotchStore(
            mediaProvider: mediaService,
            telemetryProvider: telemetryService,
            notificationProvider: notificationService,
            idleBehavior: .alcoveExact
        )

        let geometry = NotchGeometry.resolvePreferred()
        let panelController = NotchPanelController(store: store, geometry: geometry)
        let interactionMonitor = GlobalInteractionMonitor(store: store, panelController: panelController)
        let statusBarController = StatusBarController(store: store)

        store.onModeChanged = { [weak interactionMonitor, weak panelController] newMode in
            if newMode.isExpanded {
                panelController?.setMouseInteractive(true)
            }
            interactionMonitor?.syncPointerStateNow()
        }

        self.store = store
        self.panelController = panelController
        self.interactionMonitor = interactionMonitor
        self.statusBarController = statusBarController

        installLifecycleObservers()

        panelController.show()
        interactionMonitor.start()
        store.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        interactionMonitor?.stop()
        store?.stop()
        removeLifecycleObservers()
    }

    private func installLifecycleObservers() {
        let nc = NotificationCenter.default
        let wsnc = NSWorkspace.shared.notificationCenter

        let screenObs = nc.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let updated = NotchGeometry.resolvePreferred()
                self.panelController?.updateGeometry(updated)
                self.interactionMonitor?.syncPointerStateNow()
            }
        }

        let sleepObs = wsnc.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.store?.setScreenAsleep(true)
            }
        }

        let sysSleepObs = wsnc.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.store?.setScreenAsleep(true)
            }
        }

        let wakeObs = wsnc.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.store?.setScreenAsleep(false)
            }
        }

        let sysWakeObs = wsnc.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.store?.setScreenAsleep(false)
            }
        }

        systemObservers = [screenObs, sleepObs, sysSleepObs, wakeObs, sysWakeObs]
    }

    private func removeLifecycleObservers() {
        for observer in systemObservers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        systemObservers.removeAll()
    }
}
