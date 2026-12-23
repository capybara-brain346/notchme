import AppKit
import NotchmeCore
import PostHog

/// Kill (technical-spec section 11): confirm, check pid and start time, SIGTERM, then SIGKILL.
@MainActor
enum Killer {
    /// Process start time in seconds, or nil when the pid is gone.
    static func startTime(of pid: Int32) -> Int? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }

        return Int(info.pbi_start_tvsec)
    }

    static func confirmAndKill(_ session: Session, store: Store) {
        guard let pid = session.process.pid, let start = session.process.pidStart else {
            return alert("Cannot kill", "No process id is known for this session.")
        }
        guard startTime(of: pid) == start else {
            return alert("Cannot kill", "Process \(pid) is gone or was reused by another program. Nothing was signaled.")
        }

        let name = Config.agent(session.source)?.name ?? session.source
        let a = NSAlert()
        a.messageText = "Kill \(name) (pid \(pid))?"
        a.informativeText = "Sends SIGTERM, then SIGKILL after \(Int(Config.killGrace)) s. Unsaved work in that session is lost."
        a.addButton(withTitle: "Kill")
        a.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }

        // The dialog can stay open for minutes: check again right before signaling.
        guard startTime(of: pid) == start else {
            return alert("Cannot kill", "Process \(pid) is gone or was reused by another program. Nothing was signaled.")
        }

        PostHogSDK.shared.capture("session_killed", properties: ["agent_source": session.source])

        Task {
            kill(pid, SIGTERM)
            try? await Task.sleep(nanoseconds: UInt64(Config.killGrace * 1_000_000_000))
            // Re-check: the pid may have exited and been reused during the grace time.
            if startTime(of: pid) == start { kill(pid, SIGKILL) }
            store.remove(session.id)
        }
    }

    private static func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}
