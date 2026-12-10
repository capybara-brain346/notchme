import AppKit
import NotchmeCore

/// Menu bar item: per-agent install status, Reinstall, Uninstall, Quit.
@MainActor
final class StatusMenu: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let onReinstall: () -> Void
    private let onUninstall: () -> Void

    init(onReinstall: @escaping () -> Void, onUninstall: @escaping () -> Void) {
        self.onReinstall = onReinstall
        self.onUninstall = onUninstall
        super.init()
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Notchme")
        update([:])
    }

    func update(_ results: [String: InstallResult]) {
        let menu = NSMenu()

        for a in Config.agents {
            let line = NSMenuItem(title: "\(a.name): \(describe(results[a.source]))", action: nil, keyEquivalent: "")
            line.isEnabled = false
            menu.addItem(line)
        }
        menu.addItem(.separator())
        menu.addItem(action("Reinstall hooks", #selector(reinstall)))
        menu.addItem(action("Uninstall hooks", #selector(uninstall)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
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
}
