import Foundation
import Darwin

// What only a child of the agent can see: the agent's process.

// Duplicate of Config.agents processNames.
private let processNames: [String: Set<String>] = [
    "claude": ["claude"], "codex": ["codex"], "gemini": ["gemini", "gemini.js", "gemini-cli"],
    "antigravity": ["agy"], "grok": ["grok", ".grok/bin/grok"],
]

func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
    var info = proc_bsdinfo()
    let n = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
    return n == Int32(MemoryLayout<proc_bsdinfo>.size) ? info : nil
}

private func exeComponents(_ pid: Int32) -> [String] {
    var buf = [CChar](repeating: 0, count: 4096)
    return proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? (String(cString: buf) as NSString).pathComponents : []
}

/// Arguments of a process of this user. Empty when the system does not give them.
private func arguments(_ pid: Int32) -> [String] {
    var mib = [CTL_KERN, KERN_PROCARGS2, pid]
    var size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }

    var buf = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0, size > 4 else { return [] }

    // argc, the executable path, NUL padding, then argv.
    let argc = Int(buf.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) })
    let parts = buf[4..<size].split(separator: 0, omittingEmptySubsequences: false).dropFirst().drop(while: \.isEmpty)

    return parts.prefix(argc).map { String(decoding: $0, as: UTF8.self) }
}

/// A name without a slash matches a path component; one with a slash matches the path's tail.
private func matches(_ path: [String], _ names: Set<String>) -> Bool {
    names.contains { name in
        let parts = (name as NSString).pathComponents

        return parts.count == 1 ? path.contains(name) : path.suffix(parts.count).elementsEqual(parts)
    }
}

/// By its executable, the name it was invoked with, or for a script of node or bun by the script's path.
private func isAgent(_ pid: Int32, _ names: Set<String>) -> Bool {
    let exe = exeComponents(pid)
    let args = arguments(pid)

    // Any path component: Claude's native binary resolves to .../claude/versions/<version>.
    // argv[0] keeps a launcher name that proc_pidpath resolves: Grok's ~/.grok/bin/grok is the versioned agent-host binary.
    if matches(exe, names) { return true }
    if let invoked = args.first, matches((invoked as NSString).pathComponents, names) { return true }
    // Grok's installed .grok/bin/grok resolves to .grok/downloads/agent-host-<version>.
    if names.contains(".grok/bin/grok"), let program = exe.last, program.hasPrefix("agent-host-"),
       exe.dropLast().contains(".grok") { return true }

    guard let program = exe.last, program == "node" || program == "bun",
          let script = args.dropFirst().first(where: { !$0.hasPrefix("-") }) else { return false }

    return matches((script as NSString).pathComponents, names)
}

/// The agent process: the first ancestor that matches the source's names, else nil.
func findAgent(source: String) -> proc_bsdinfo? {
    guard let names = processNames[source] else { return nil }

    var pid = getppid()
    var found: proc_bsdinfo?

    for _ in 0..<8 {
        guard pid > 1, let info = bsdInfo(pid) else { break }

        if isAgent(pid, names) {
            found = info
            // Gemini starts itself again (node -> node): the topmost one is the session's process.
            if source != "gemini" { break }
        } else if found != nil {
            break
        }

        pid = Int32(bitPattern: info.pbi_ppid)
    }

    return found
}

// MARK: Shared servers

/// True for a process that serves many sessions, so its pid belongs to none: Codex `app-server`, `agy ... server run`,
/// Grok `agent leader` (the shared leader that hosts sessions for other clients).
func isSharedServer(source: String, pid: Int32) -> Bool {
    let args = arguments(pid)

    switch source {
    case "codex": return args.contains("app-server")
    case "antigravity": return args.suffix(2) == ["server", "run"]
    case "grok": return zip(args, args.dropFirst()).contains { $0.0 == "agent" && $0.1 == "leader" }
    default: return false
    }
}
