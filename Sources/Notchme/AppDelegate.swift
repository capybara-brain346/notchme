import AppKit
import NotchmeCore
import PostHog

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = Store()
    private lazy var intake = HookIntake(store: store)
    private lazy var panel = PanelController(store: store)
    private lazy var statusMenu: StatusMenu = StatusMenu(
        onReinstall: { [weak self] in
            PostHogSDK.shared.capture("hooks_reinstall_requested")
            self?.install()
        },
        onUninstall: { [weak self] in self?.uninstall() }
    )
    private var server: SocketServer?
    private var pruneTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpPostHog()
        Theme.registerFonts()
        install()

        let server = SocketServer(handler: intake.handle)
        do {
            try server.start()
            PostHogSDK.shared.logger?.info("notchme started")
        } catch {
            NSLog("Notchme: Socket failed to start: \(error)")
            // The error text can contain paths, so it stays local.
            PostHogSDK.shared.logger?.error("socket server failed to start")
        }
        self.server = server

        pruneTimer = Timer.scheduledTimer(withTimeInterval: Config.pruneInterval, repeats: true) { [store] _ in
            Task { @MainActor in store.prune() }
        }
        panel.show()
    }

    /// Open connections close, so agents show their own prompt.
    func applicationWillTerminate(_ notification: Notification) {
        server?.stop()
    }

    /// Without setup, the SDK ignores every call.
    private func setUpPostHog() {
        guard let token = Config.postHogProjectToken else { return reportMissing("POSTHOG_PROJECT_TOKEN") }
        guard let host = Config.postHogHost else { return reportMissing("POSTHOG_HOST") }

        let config = PostHogConfig(projectToken: token, host: host)
        // Crashes are saved to disk and sent on the next launch.
        config.errorTrackingConfig.autoCapture = true
        // Only PostHogSDK.shared.logger calls are sent: the SDK does not read NSLog or os_log.
        config.logs.serviceName = Config.postHogLogsServiceName
        PostHogSDK.shared.setup(config)
    }

    /// Stops a debug build; does nothing in a release build.
    private func reportMissing(_ name: String) {
        assertionFailure("\(name) variable required by PostHog is missing or un-configured, this causes events to be silently missed. This error stops appearing once \(name) is configured")
    }

    private func install() {
        // notch-hook sits next to this executable (app bundle: Contents/MacOS, dev: .build/debug).
        if let dir = Bundle.main.executableURL?.deletingLastPathComponent() {
            do { try Installer.installHookBinary(from: dir.appendingPathComponent("notch-hook")) }
            catch { NSLog("Notchme: cannot install notch-hook: \(error)") }
        }
        let results = Installer.installAll()
        statusMenu.update(results)

        // Unchanged and skipped agents send nothing. The failure text can contain paths, so it stays local.
        for (source, result) in results {
            switch result {
            case .installed: PostHogSDK.shared.capture("agent_hooks_installed", properties: ["agent_source": source])
            case .failed:
                PostHogSDK.shared.capture("agent_hooks_install_failed", properties: ["agent_source": source])
                PostHogSDK.shared.logger?.warn("agent hooks install failed", attributes: ["agent_source": source])
            default: break
            }
        }
    }

    private func uninstall() {
        let results = Installer.uninstallAll()
        statusMenu.update(results)
        PostHogSDK.shared.capture("hooks_uninstalled", properties: [
            "removed_agent_count": results.values.filter { $0 == .removed }.count,
        ])
    }
}
