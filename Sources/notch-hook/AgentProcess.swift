import Foundation
import Darwin

// What only a child of the agent can see: the agent's process and its terminal.

// Duplicate of Config.termEnvKeys: this binary cannot import NotchmeCore.
let termEnvKeys = [
    "TERM_PROGRAM", "__CFBundleIdentifier", "ITERM_SESSION_ID", "TMUX", "TMUX_PANE",
    "CMUX_SURFACE_ID", "CMUX_WORKSPACE_ID", "KITTY_WINDOW_ID", "WEZTERM_PANE", "ZELLIJ_SESSION_NAME",
    "CLAUDE_CODE_HOST_SESSION_ID",
]
// Duplicate of Config.agents processNames.
private let processNames: [String: Set<String>] = [
    "claude": ["claude"], "codex": ["codex"], "gemini": ["gemini", "gemini.js", "gemini-cli"],
    "antigravity": ["agy"],
]

func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
    var info = proc_bsdinfo()
    let n = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
    return n == Int32(MemoryLayout<proc_bsdinfo>.size) ? info : nil
}

/// "/dev/ttys001"; nil for a process without a controlling terminal.
/// Not ttyname(open("/dev/tty")): that gives "/dev/tty", which no terminal can match.
func controllingTTY(_ info: proc_bsdinfo) -> String? {
    guard info.e_tdev != UInt32.max, let name = devname(dev_t(bitPattern: info.e_tdev), mode_t(S_IFCHR)) else { return nil }

    let s = String(cString: name)
    return s.hasPrefix("tty") ? "/dev/\(s)" : nil
}

private func exeComponents(_ pid: Int32) -> [String] {
    var buf = [CChar](repeating: 0, count: 4096)
    return proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? (String(cString: buf) as NSString).pathComponents : []
}

/// Arguments and environment of a process of this user. Empty when the system does not give them.
private func arguments(_ pid: Int32) -> (argv: [String], env: [String]) {
    var mib = [CTL_KERN, KERN_PROCARGS2, pid]
    var size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return ([], []) }

    var buf = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0, size > 4 else { return ([], []) }

    // argc, the executable path, NUL padding, argv, then the environment up to an empty string.
    let argc = Int(buf.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) })
    let parts = buf[4..<size].split(separator: 0, omittingEmptySubsequences: false).dropFirst().drop(while: \.isEmpty)
    let text = { (part: ArraySlice<UInt8>) in String(decoding: part, as: UTF8.self) }

    return (parts.prefix(argc).map(text), parts.dropFirst(argc).prefix { !$0.isEmpty }.map(text))
}

/// By its executable, or for a script of node or bun by the script's path.
private func isAgent(_ pid: Int32, _ names: Set<String>) -> Bool {
    let exe = exeComponents(pid)

    // Any path component: Claude's native binary resolves to .../claude/versions/<version>.
    if !names.isDisjoint(with: exe) { return true }
    guard let program = exe.last, program == "node" || program == "bun",
          let script = arguments(pid).argv.dropFirst().first(where: { !$0.hasPrefix("-") }) else { return false }

    return !names.isDisjoint(with: (script as NSString).pathComponents)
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

// MARK: Antigravity shared server

/// True for `agy ... server run`: it serves many sessions, so its pid and terminal belong to none.
func isAntigravityServer(_ pid: Int32) -> Bool {
    arguments(pid).argv.suffix(2) == ["server", "run"]
}

// MARK: Codex shared daemon

/// True when this Codex process serves many terminals: its pid and environment belong to no session.
func isCodexDaemon(_ pid: Int32) -> Bool {
    arguments(pid).argv.contains("app-server")
}

private func workingDirectory(_ pid: Int32) -> String? {
    var info = proc_vnodepathinfo()
    let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
    guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }

    return withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

/// The terminal of the one Codex that runs in `cwd`. nil when there is none, or more than one.
func codexTerminal(cwd: String) -> (tty: String, term: [String: String])? {
    let resolve = { (path: String) in URL(fileURLWithPath: path).resolvingSymlinksInPath().path }
    let wanted = resolve(cwd)

    var pids = [pid_t](repeating: 0, count: 16384)
    let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    var terminals: [String: Int32] = [:]    // tty -> one of its Codex processes

    for pid in pids.prefix(max(0, Int(bytes)) / MemoryLayout<pid_t>.size) {
        guard let info = bsdInfo(pid), let tty = controllingTTY(info), exeComponents(pid).contains("codex"),
              let dir = workingDirectory(pid), resolve(dir) == wanted, !isCodexDaemon(pid) else { continue }

        terminals[tty] = pid
    }

    guard terminals.count == 1, let (tty, pid) = terminals.first else { return nil }

    var term: [String: String] = [:]

    for entry in arguments(pid).env {
        let pair = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        if pair.count == 2, termEnvKeys.contains(String(pair[0])) { term[String(pair[0])] = String(pair[1]) }
    }

    return (tty, term)
}
