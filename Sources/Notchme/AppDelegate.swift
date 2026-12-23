import AppKit
import NotchmeCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = Store()
    private lazy var intake = HookIntake(store: store)
    private lazy var openCode = OpenCodeClient(intake: intake)
    private lazy var panel = PanelController(store: store)
    private lazy var statusMenu: StatusMenu = StatusMenu(
        onReinstall: { [weak self] in self?.install() },
        onUninstall: { [weak self] in self?.uninstall() }
    )
    private var server: SocketServer?
    private var pruneTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.registerFonts()
        install()

        let server = SocketServer(handler: intake.handle)
        do {
            try server.start()
        } catch {
            NSLog("Notchme: Socket failed to start: \(error)")
        }
        self.server = server
        openCode.start()

        pruneTimer = Timer.scheduledTimer(withTimeInterval: Config.pruneInterval, repeats: true) { [store] _ in
            Task { @MainActor in store.prune() }
        }
        panel.show()
    }

    /// Open connections close, so agents show their own prompt.
    func applicationWillTerminate(_ notification: Notification) {
        server?.stop()
    }

    private func install() {
        // notch-hook sits next to this executable (app bundle: Contents/MacOS, dev: .build/debug).
        if let dir = Bundle.main.executableURL?.deletingLastPathComponent() {
            do { try Installer.installHookBinary(from: dir.appendingPathComponent("notch-hook")) }
            catch { NSLog("Notchme: cannot install notch-hook: \(error)") }
        }
        statusMenu.update(Installer.installAll())
    }

    private func uninstall() {
        statusMenu.update(Installer.uninstallAll())
    }
}
