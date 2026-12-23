import AppKit
import NotchmeCore

/// Menu bar item: per-agent install status, Reinstall, Uninstall, Quit.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let onReinstall: () -> Void
    private let onUninstall: () -> Void
    private var results: [String: InstallResult] = [:]

    init(onReinstall: @escaping () -> Void, onUninstall: @escaping () -> Void) {
        self.onReinstall = onReinstall
        self.onUninstall = onUninstall
        super.init()
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Notchme")

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        update([:])
    }

    func update(_ results: [String: InstallResult]) {
        self.results = results
        if let menu = item.menu { menuNeedsUpdate(menu) }
    }

    /// Rebuilt on each open: the user can trust the Codex hooks while the app runs.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        for a in Config.agents {
            menu.addItem(label("\(a.name): \(describe(results[a.source]))"))

            let installed = results[a.source] == .installed || results[a.source] == .unchanged
            if a.source == "codex", installed, !CodexTrust.isTrusted() {
                menu.addItem(label("Codex: run /hooks in Codex to trust Notchme"))
            }
        }

        menu.addItem(.separator())
        if case .skipped = results["pi"] {} else { menu.addItem(piApprovals()) }

        menu.addItem(action("Reinstall hooks", #selector(reinstall)))
        menu.addItem(action("Uninstall hooks", #selector(uninstall)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func label(_ title: String) -> NSMenuItem {
        let line = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        line.isEnabled = false

        return line
    }

    private func piApprovals() -> NSMenuItem {
        let submenu = NSMenu()

        for gate in PiGate.allCases {
            let choice = action(gate.label, #selector(choosePiGate))
            choice.representedObject = gate.rawValue
            choice.state = gate == PiGate.current ? .on : .off
            submenu.addItem(choice)
        }

        let parent = NSMenuItem(title: "Pi approvals", action: nil, keyEquivalent: "")
        parent.submenu = submenu

        return parent
    }

    private func describe(_ r: InstallResult?) -> String {
        switch r {
        case .installed, .unchanged: "installed"
        case .removed: "removed"
        case .skipped: "not found"
        case .failed(let why): "failed (\(why))"
        case nil: "unknown"
        }
    }

    private func action(_ title: String, _ sel: Selector) -> NSMenuItem {
        let m = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        m.target = self
        return m
    }

    @objc private func reinstall() { onReinstall() }
    @objc private func uninstall() { onUninstall() }

    @objc private func choosePiGate(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.representedObject, forKey: Config.piGateKey)
    }
}
