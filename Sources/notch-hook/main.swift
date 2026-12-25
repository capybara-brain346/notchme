import Foundation
import Darwin

// notch-hook: agent hook command. Reads the agent JSON on stdin, sends one line to the Socket, prints the reply.
// No NotchmeCore dependency (fast start). Always exits 0: a hook failure must never break the agent.

// Duplicate of Config.socketPath: this binary cannot import NotchmeCore.
let socketPath = NSHomeDirectory() + "/Library/Application Support/Notchme/notch.sock"
let nonBlockingTimeout = 2
let blockingTimeout = 86400 - 10
// Duplicates of Config.codexAutomaticReviewers and Config.codexRolloutTailBytes.
let codexAutomaticReviewers: Set<String> = ["auto_review", "auto-review", "automatic", "guardian_subagent"]
let codexRolloutTailBytes = 4 * 1024 * 1024

func arg(_ name: String) -> String? {
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
    return a[i + 1]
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

/// Codex's own reviewer decides this request: a card would only hold it up.
/// Not for an MCP tool: its connector can have another reviewer, so the user is asked.
func codexReviews(_ payload: Any?) -> Bool {
    guard let p = payload as? [String: Any], p["hook_event_name"] as? String == "PermissionRequest",
          (p["tool_name"] as? String)?.hasPrefix("mcp__") != true,
          let rollout = p["transcript_path"] as? String else { return false }

    return CodexReview.isAutomatic(rollout: rollout, tailBytes: codexRolloutTailBytes, reviewers: codexAutomaticReviewers)
}

/// Tells the caller that nobody decided. That is not the same as an app that does not run.
func reportNoReply() {
    FileHandle.standardError.write(Data("no reply\n".utf8))
}

func run() {
    if CommandLine.arguments.contains("--statusline") { runStatusLine() }

    guard let source = arg("--source") else { return }
    let block = CommandLine.arguments.contains("--block")

    // Read stdin to EOF first: an agent that sees us exit early writes into a closed pipe (EPIPE).
    let stdin = FileHandle.standardInput.readDataToEndOfFile()

    let parsed = try? JSONSerialization.jsonObject(with: stdin, options: .fragmentsAllowed)

    // Printing nothing leaves the request to Codex.
    if source == "codex", codexReviews(parsed) { return }

    guard let fd = connectSocket() else { return }
    defer { close(fd) }

    // The app never sees a payload that does not parse, so a request must not pass as "no opinion".
    guard let payload = parsed else {
        if block { reportNoReply() }
        return
    }

    // --pid: the sender knows which process is the agent (Pi, the OpenCode plugin).
    let agent = arg("--pid").flatMap { Int32($0) }.flatMap(bsdInfo) ?? findAgent(source: source)

    var term: [String: String] = [:]
    for k in termEnvKeys { if let v = ProcessInfo.processInfo.environment[k] { term[k] = v } }

    // Codex runs hooks without a terminal of their own: then the agent's one.
    var tty = bsdInfo(getpid()).flatMap(controllingTTY) ?? agent.flatMap(controllingTTY)
    var msg: [String: Any] = ["v": 1, "source": source, "payload": payload]

    if source == "codex", let a = agent, isCodexDaemon(Int32(bitPattern: a.pbi_pid)) {
        // No pid: Kill would end every session of the daemon.
        let found = ((payload as? [String: Any])?["cwd"] as? String).flatMap(codexTerminal)
        (tty, term) = (found?.tty, found?.term ?? [:])
    } else if source == "antigravity", let a = agent, isAntigravityServer(Int32(bitPattern: a.pbi_pid)) {
        // No pid: Kill would end every session of the server. Its terminal is not the session's one.
        (tty, term) = (nil, [:])
    } else if let a = agent {
        msg["pid"] = Int(a.pbi_pid)
        msg["pid_start"] = Int(a.pbi_start_tvsec)
    }

    msg["term"] = term
    if block { msg["block"] = true }
    if let t = tty { msg["tty"] = t }

    guard var line = try? JSONSerialization.data(withJSONObject: msg, options: [.withoutEscapingSlashes]) else {
        if block { reportNoReply() }
        return
    }

    line.append(0x0A)

    var tv = timeval(tv_sec: block ? blockingTimeout : nonBlockingTimeout, tv_usec: 0)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

    var answer = Data()

    if writeAll(fd, line) {
        shutdown(fd, SHUT_WR)
        answer = readAll(fd)
    }

    let reply = try? JSONSerialization.jsonObject(with: answer, options: .fragmentsAllowed) as? [String: Any]

    // The app always answers a message that it can read. No line: it died while the caller waited, or could not read it.
    if block, reply == nil { reportNoReply() }

    guard let out = reply?["stdout"], !(out is NSNull),
          var data = try? JSONSerialization.data(withJSONObject: out, options: [.fragmentsAllowed, .withoutEscapingSlashes])
    else { return }

    data.append(0x0A)
    FileHandle.standardOutput.write(data)
}

run()
exit(0)
