import AppKit
import NotchmeCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = Store()
    private let theme = ThemeWatcher()
    private lazy var intake = HookIntake(store: store)
    private lazy var openCode = OpenCodeClient(intake: intake)
    private lazy var panel = PanelController(store: store) { [weak self] in self?.notices() ?? [] }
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
                self?.repair()
            }
        }
        // Before the Panel shows: it must not show the default look first.
        theme.onApply = { [weak self] in self?.panel.place() }
        theme.start()
        panel.show()
    }

    /// Open connections close, so agents show their own prompt.
    func applicationWillTerminate(_ notification: Notification) {
        server?.stop()
    }

    private func install() {
        installHookBinary()
        installResults = Installer.installAll()
        statusMenu.update(installResults)
    }

    private func repair() {
        // Empty after an uninstall: nothing must come back.
        guard !installResults.isEmpty else { return }

        installHookBinary()

        let results = Installer.repair(installResults)
        guard results != installResults else { return }

        installResults = results
        statusMenu.update(results)
    }

    private func installHookBinary() {
        // notch-hook sits next to this executable (app bundle: Contents/MacOS, dev: .build/debug).
        guard let dir = Bundle.main.executableURL?.deletingLastPathComponent() else { return }

        do { try Installer.installHookBinary(from: dir.appendingPathComponent("notch-hook")) }
        catch { NSLog("Notchme: cannot install notch-hook: \(error)") }
    }

    /// What the Panel says about agents that are installed but cannot work. Reads files.
    private func notices() -> [String] {
        var notices: [String] = []

        if installResults["codex"]?.isInstalled == true, !CodexTrust.isTrusted() {
            notices.append(Config.codexTrustNotice)
        }

        // Only without a choice: a user who chose "Off" knows.
        if installResults["pi"]?.isInstalled == true, UserDefaults.standard.object(forKey: Config.piGateKey) == nil {
            notices.append(Config.piApprovalsNotice)
        }

        if theme.hasError { notices.append(Config.themeErrorNotice) }

        return notices
    }

    private func uninstall() {
        installResults = [:] // the timer must not install again after an uninstall
        statusMenu.update(Installer.uninstallAll())
    }
}
