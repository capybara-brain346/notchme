// One agent in its own pseudo terminal. The output is drained all the time into a log file.
import Foundation

final class Pty {
    let pid: pid_t
    private let master: Int32
    private let lock = NSLock()
    private var output = Data()
    private var marked = 0
    private(set) var status: Int32?

    init(_ argv: [String], cwd: String, log: String) throws {
        var primary: Int32 = 0, replica: Int32 = 0
        var size = winsize(ws_row: ptySize.rows, ws_col: ptySize.cols, ws_xpixel: 0, ws_ypixel: 0)
        var name = [CChar](repeating: 0, count: 1024)
        try expect(openpty(&primary, &replica, &name, nil, &size) == 0, "openpty failed")

        var files: posix_spawn_file_actions_t?
        var attributes: posix_spawnattr_t?
        posix_spawn_file_actions_init(&files)
        posix_spawnattr_init(&attributes)
        // A new session: the first terminal that it opens becomes its controlling terminal.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT))
        posix_spawn_file_actions_addopen(&files, 0, name, O_RDWR, 0)
        posix_spawn_file_actions_adddup2(&files, 0, 1)
        posix_spawn_file_actions_adddup2(&files, 0, 2)
        posix_spawn_file_actions_addchdir(&files, cwd)

        let args = (["/usr/bin/env"] + argv).map { strdup($0) } + [nil]
        let env = childEnvironment().map { strdup("\($0.key)=\($0.value)") } + [nil]
        var child: pid_t = 0
        let result = posix_spawn(&child, "/usr/bin/env", &files, &attributes, args, env)
        close(replica)
        try expect(result == 0, "cannot start \(argv[0]): \(String(cString: strerror(result)))")

        (pid, master) = (child, primary)
        FileManager.default.createFile(atPath: log, contents: nil)
        let file = FileHandle(forWritingAtPath: log)

        Thread.detachNewThread { [self] in
            var buffer = [UInt8](repeating: 0, count: 65536)

            while true {
                let n = read(master, &buffer, buffer.count)
                if n <= 0 { break }

                let chunk = Data(buffer[0..<n])
                try? file?.write(contentsOf: chunk)
                answerQueries(chunk)
                lock.withLock { output.append(chunk) }
            }
        }
    }

    /// A TUI asks the terminal where the cursor is and what it is, and some wait for the answer.
    private func answerQueries(_ chunk: Data) {
        let text = String(decoding: chunk, as: UTF8.self)
        if text.contains("\u{1b}[6n") { send("\u{1b}[1;1R") }
        if text.contains("\u{1b}[c") { send("\u{1b}[?62;22c") }
    }

    func send(_ text: String) {
        let bytes = Array(text.utf8)
        _ = bytes.withUnsafeBytes { write(master, $0.baseAddress, $0.count) }
    }

    /// Text and then Enter, apart: a TUI takes a fast burst as a paste, where Enter is a new line.
    func submit(_ text: String) {
        send(text)
        pause(0.8)
        send("\r")
    }

    func key(_ sequence: String) {
        send(sequence)
        pause(0.3)
    }

    /// From here, `shows` looks only at new output.
    func mark() { lock.withLock { marked = output.count } }

    /// Without escape sequences and spaces: a TUI places words with cursor moves.
    func screen() -> String {
        let raw = lock.withLock { String(decoding: output.dropFirst(marked), as: UTF8.self) }
        let plain = raw.replacingOccurrences(of: "\u{1b}(\\[[0-?]*[ -/]*[@-~]|\\][^\u{7}\u{1b}]*(\u{7}|\u{1b}\\\\)|[()][A-Z0-9]|.)",
                                             with: "", options: .regularExpression)
        return plain.filter { !$0.isWhitespace }
    }

    func shows(_ text: String) -> Bool { screen().localizedCaseInsensitiveContains(text.filter { !$0.isWhitespace }) }

    func waitScreen(_ text: String, _ limit: TimeInterval = agentWait) throws {
        _ = try waitFor("\"\(text)\" in the terminal", limit) { shows(text) ? true : nil }
    }

    var isRunning: Bool {
        if status != nil { return false }

        var code: Int32 = 0
        if waitpid(pid, &code, WNOHANG) == pid { status = code }
        return status == nil
    }

    /// Only the process group that this script started.
    func stop() {
        guard isRunning else { return }

        kill(-pid, SIGCONT)
        kill(-pid, SIGTERM)
        if (try? waitFor("exit", 5) { isRunning ? nil : true }) == nil { kill(-pid, SIGKILL) }
        _ = isRunning
    }
}

/// Without the variables of the session that runs this script: a child agent must not act as a nested one.
func childEnvironment() -> [String: String] {
    let drop = ["CLAUDE", "AI_AGENT", "HC_", "OSC7577", "TERM_PROGRAM", "__CFBundle", "IMPECCABLE", "GIT_EDITOR", "NoDefaultCurrent"]

    return ProcessInfo.processInfo.environment
        .filter { pair in !drop.contains { pair.key.hasPrefix($0) } }
        .merging(["TERM": "xterm-256color"]) { $1 }
}
