import Foundation
import Darwin

// notch-hook --statusline: the status line of Claude Code. Runs the user's own command with the same input, output and exit
// code, and gives the input to the app. The command never waits for the app.

// Duplicates of Config: this binary cannot import NotchmeCore.
private let statusLineFile = NSHomeDirectory() + "/Library/Application Support/Notchme/statusline.json"
private let statusLineNestedKey = "NOTCHME_STATUSLINE"
private let statusLineSendMilliseconds: Int32 = 200

private func originalCommand() -> String? {
    guard let data = FileManager.default.contents(atPath: statusLineFile),
          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }

    return (root["statusLine"] as? [String: Any])?["command"] as? String
}

private func send(_ input: Data) {
    guard let payload = try? JSONSerialization.jsonObject(with: input), let fd = connectSocket() else { return }
    defer { close(fd) }

    var tv = timeval(tv_sec: 0, tv_usec: statusLineSendMilliseconds * 1000)
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

    let msg: [String: Any] = ["v": 1, "source": "claude", "type": "statusline", "term": [String: String](), "payload": payload]
    guard var line = try? JSONSerialization.data(withJSONObject: msg) else { return }

    line.append(0x0A)
    _ = writeAll(fd, line)
}

/// Every process below `parent`: /bin/sh dies on a signal without its children.
private func descendants(of parent: pid_t) -> [pid_t] {
    var pids = [pid_t](repeating: 0, count: 256)
    _ = proc_listchildpids(parent, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))

    return pids.filter { $0 > 0 }.flatMap { descendants(of: $0) + [$0] }
}

/// Starts /bin/sh -c `command` with `input` on stdin; the rest is ours. A cancel of this process ends it too.
private func start(_ command: String, input: Data) -> pid_t? {
    // Held for one thread, so that no signal is lost. The child stays in our process group and gets an empty mask.
    var held = sigset_t()
    sigemptyset(&held)
    for number in [SIGTERM, SIGINT, SIGHUP] { sigaddset(&held, number) }
    pthread_sigmask(SIG_BLOCK, &held, nil)
    signal(SIGPIPE, SIG_IGN)

    var fds: [Int32] = [0, 0]
    guard pipe(&fds) == 0 else { return nil }

    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    posix_spawn_file_actions_adddup2(&actions, fds[0], STDIN_FILENO)
    posix_spawn_file_actions_addclose(&actions, fds[0])
    posix_spawn_file_actions_addclose(&actions, fds[1])

    var attributes: posix_spawnattr_t?
    posix_spawnattr_init(&attributes)
    var none = sigset_t()
    sigemptyset(&none)
    var restored = sigset_t()
    sigemptyset(&restored)
    sigaddset(&restored, SIGPIPE)
    posix_spawnattr_setsigmask(&attributes, &none)
    posix_spawnattr_setsigdefault(&attributes, &restored)
    posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF))

    setenv(statusLineNestedKey, "1", 1)

    var argv: [UnsafeMutablePointer<CChar>?] = ["/bin/sh", "-c", command].map { strdup($0) } + [nil]
    var pid: pid_t = 0
    let spawned = posix_spawn(&pid, "/bin/sh", &actions, &attributes, &argv, environ) == 0

    close(fds[0])
    guard spawned else { return nil }

    Thread.detachNewThread { [held] in
        var set = held
        var number: Int32 = 0
        while sigwait(&set, &number) == 0 { for child in descendants(of: getpid()) { kill(child, number) } }
    }

    // A command that does not read its input closes the pipe: that is fine.
    _ = writeAll(fds[1], input)
    close(fds[1])

    return pid
}

func runStatusLine() -> Never {
    // The user's command came back to us (a script that wraps our command): stop the loop.
    if getenv(statusLineNestedKey) != nil { exit(0) }

    let input = FileHandle.standardInput.readDataToEndOfFile()

    // No status line of the user's own: print nothing.
    guard let command = originalCommand() else {
        send(input)
        exit(0)
    }

    let child = start(command, input: input)
    send(input)

    guard let child else { exit(127) }

    var status: Int32 = 0
    while waitpid(child, &status, 0) == -1, errno == EINTR {}

    let number = status & 0x7F
    if number == 0 { exit(status >> 8) }

    // Die as the command died.
    var one = sigset_t()
    sigemptyset(&one)
    sigaddset(&one, number)
    signal(number, SIG_DFL)
    pthread_sigmask(SIG_UNBLOCK, &one, nil)
    raise(number)
    exit(128 + number)
}
