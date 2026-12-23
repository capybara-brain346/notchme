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
    private var installResults: [String: InstallResult] = [:]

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

        pruneTimer = Timer.scheduledTimer(withTimeInterval: Config.pruneInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.store.prune()
                self?.installNewAgents()
            }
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
        installResults = Installer.installAll()
        statusMenu.update(installResults)
    }

    private func installNewAgents() {
        let results = Installer.installSkipped(in: installResults)
        guard results != installResults else { return }

        installResults = results
        statusMenu.update(results)
    }

    private func uninstall() {
        installResults = [:] // no skipped agents: the timer must not install again after an uninstall
        statusMenu.update(Installer.uninstallAll())
    }
}
