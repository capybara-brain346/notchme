import Foundation
import Darwin

// notch-hook: agent hook command. Reads the agent JSON on stdin, sends one line to the Socket, prints the reply.
// No NotchmeCore dependency (fast start). Always exits 0: a hook failure must never break the agent.

// Duplicates of Config.termEnvKeys and Config.socketPath: this binary cannot import NotchmeCore.
let termEnvKeys = [
    "TERM_PROGRAM", "__CFBundleIdentifier", "ITERM_SESSION_ID", "TMUX", "TMUX_PANE",
    "CMUX_SURFACE_ID", "CMUX_WORKSPACE_ID", "KITTY_WINDOW_ID", "WEZTERM_PANE", "ZELLIJ_SESSION_NAME",
]
let socketPath = NSHomeDirectory() + "/Library/Application Support/Notchme/notch.sock"
let nonBlockingTimeout = 2
let blockingTimeout = 86400 - 10
// Duplicate of Config.agents processNames (this binary cannot import NotchmeCore). IDE-hosted sources
// (cursor, antigravity, cline) are absent on purpose: their ancestor is the IDE, so no pid is sent.
let processNames: [String: Set<String>] = [
    "claude": ["claude"], "codex": ["codex"], "gemini": ["gemini", "node"], "grok": ["grok"],
    "copilot": ["copilot", "node"], "droid": ["droid"], "qwen": ["qwen", "node"], "qoder": ["qodercli", "qoder"],
    "codebuddy": ["codebuddy"], "kimi": ["kimi"], "kiro": ["kiro-cli", "kiro"], "opencode": ["opencode", "bun", "node"],
]

func arg(_ name: String) -> String? {
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
    return a[i + 1]
}

func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
    var info = proc_bsdinfo()
    let n = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
    return n == Int32(MemoryLayout<proc_bsdinfo>.size) ? info : nil
}

func exePath(_ pid: Int32) -> String {
    var buf = [CChar](repeating: 0, count: 4096)
    return proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? String(cString: buf) : ""
}

/// The agent process: the first ancestor whose executable basename is in the source's name list, else nil.
func findAgent(source: String) -> proc_bsdinfo? {
    guard let names = processNames[source] else { return nil }

    var pid = getppid()

    for _ in 0..<8 {
        guard pid > 1, let info = bsdInfo(pid) else { break }

        // Any path component: Claude's native binary resolves to .../claude/versions/<version>.
        if !names.isDisjoint(with: (exePath(pid) as NSString).pathComponents) { return info }

        pid = Int32(bitPattern: info.pbi_ppid)
    }

    return nil
}

func ttyName() -> String? {
    let fd = open("/dev/tty", O_RDONLY | O_NOCTTY)
    defer { if fd >= 0 { close(fd) } }

    for f in [fd, 2, 0] where f >= 0 {
        if let t = ttyname(f) { return String(cString: t) }
    }

    return nil
}

/// Connect only to a socket we own, and only if the peer is us.
func connectSocket() -> Int32? {
    var st = stat()
    guard lstat(socketPath, &st) == 0, (st.st_mode & S_IFMT) == S_IFSOCK, st.st_uid == getuid() else { return nil }

    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }

    var one: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))

    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(socketPath.utf8CString)
    guard bytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else { close(fd); return nil }
    withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: bytes.map { UInt8(bitPattern: $0) }) }

    let ok = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
    }

    var uid: uid_t = 0
    var gid: gid_t = 0
    guard ok == 0, getpeereid(fd, &uid, &gid) == 0, uid == getuid() else { close(fd); return nil }

    return fd
}

func writeAll(_ fd: Int32, _ data: Data) -> Bool {
    var off = 0

    while off < data.count {
        let n = data.withUnsafeBytes { write(fd, $0.baseAddress! + off, data.count - off) }
        if n <= 0 { return false }
        off += n
    }

    return true
}

func readAll(_ fd: Int32) -> Data {
    var out = Data()
    var buf = [UInt8](repeating: 0, count: 65536)

    while true {
        let n = read(fd, &buf, buf.count)
        if n <= 0 { break }  // EOF, error or SO_RCVTIMEO
        out.append(buf, count: n)
    }

    return out
}

/// Antigravity refuses a tool call when PreToolUse prints nothing; "ask" hands it to its own prompt.
func fallback(source: String?) -> String? {
    source == "antigravity" && arg("--event") == "PreToolUse" ? #"{"decision":"ask"}"# : nil
}

var printed = false

func run() {
    guard let source = arg("--source") else { return }
    let block = CommandLine.arguments.contains("--block")

    // Read stdin to EOF first: an agent that sees us exit early writes into a closed pipe (EPIPE).
    let stdin = FileHandle.standardInput.readDataToEndOfFile()

    guard let fd = connectSocket() else { return }
    defer { close(fd) }

    let payload = (try? JSONSerialization.jsonObject(with: stdin, options: .fragmentsAllowed)) ?? [String: Any]()
    let agent = findAgent(source: source)

    var term: [String: String] = [:]
    for k in termEnvKeys { if let v = ProcessInfo.processInfo.environment[k] { term[k] = v } }

    var msg: [String: Any] = ["v": 1, "source": source, "term": term, "payload": payload]
    if let e = arg("--event") { msg["event"] = e }
    if let a = agent { msg["pid"] = Int(a.pbi_pid); msg["pid_start"] = Int(a.pbi_start_tvsec) }
    if let t = ttyName() { msg["tty"] = t }

    guard var line = try? JSONSerialization.data(withJSONObject: msg, options: [.withoutEscapingSlashes]) else { return }
    line.append(0x0A)

    var tv = timeval(tv_sec: block ? blockingTimeout : nonBlockingTimeout, tv_usec: 0)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

    guard writeAll(fd, line) else { return }
    shutdown(fd, SHUT_WR)

    guard let reply = try? JSONSerialization.jsonObject(with: readAll(fd), options: .fragmentsAllowed) as? [String: Any],
          let out = reply["stdout"], !(out is NSNull),
          var data = try? JSONSerialization.data(withJSONObject: out, options: [.fragmentsAllowed, .withoutEscapingSlashes])
    else { return }

    data.append(0x0A)
    FileHandle.standardOutput.write(data)
    printed = true
}

run()
if !printed, let f = fallback(source: arg("--source")) { print(f) }
exit(0)
