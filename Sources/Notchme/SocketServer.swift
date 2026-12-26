import Foundation
import NotchmeCore

/// The reply side of one connection: a notch-hook socket, or a closure for another transport. Thread-safe; only the first send counts.
final class ReplyChannel: @unchecked Sendable {
    /// Called on the main thread when the other side closes before a reply was sent.
    var onClose: (@MainActor () -> Void)?

    private let write: @Sendable (JSON?) -> Void
    private let lock = NSLock()
    private var replied = false

    /// `write` runs once at most, under the lock: it must not call back into the channel.
    init(write: @escaping @Sendable (JSON?) -> Void) {
        self.write = write
    }

    /// Writes {"stdout": reply} as one line, then closes.
    convenience init(fd: Int32) {
        self.init { reply in
            guard var line = try? JSONEncoder().encode(HookReply(stdout: reply)) else { return }
            line.append(0x0A)
            Socket.writeAll(fd, line)
            shutdown(fd, SHUT_WR)  // EOF now: notch-hook reads to EOF, so it must not wait for the serve loop to close
        }
    }

    func send(_ reply: JSON?) {
        lock.lock()
        defer { lock.unlock() }

        guard !replied else { return }
        replied = true

        write(reply)
    }

    /// The request was settled elsewhere: no reply goes out.
    @MainActor func close() {
        lock.lock()
        let first = !replied
        replied = true
        lock.unlock()

        if first { onClose?() }
    }

    var isReplied: Bool {
        lock.lock()
        defer { lock.unlock() }
        return replied
    }
}

enum Socket {
    @discardableResult
    static func writeAll(_ fd: Int32, _ data: Data) -> Bool {
        var off = 0

        while off < data.count {
            let n = data.withUnsafeBytes { write(fd, $0.baseAddress! + off, data.count - off) }
            if n <= 0 { return false }
            off += n
        }

        return true
    }
}

/// POSIX AF_UNIX listener. One short-lived connection per notch-hook run.
final class SocketServer {
    private let path: String
    private let handler: @MainActor (HookMessage, ReplyChannel) -> Void
    private var listener: DispatchSourceRead?

    init(path: String = Config.socketPath, handler: @escaping @MainActor (HookMessage, ReplyChannel) -> Void) {
        self.path = path
        self.handler = handler
    }

    func start() throws {
        // The status line sender does not wait for a reply. SO_NOSIGPIPE fails on a peer that already closed,
        // so without this the reply would end the app.
        signal(SIGPIPE, SIG_IGN)

        let dir = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(
            atPath: dir, withIntermediateDirectories: true,
            attributes: [.posixPermissions: Int(Config.socketDirMode)]
        )
        chmod(dir, Config.socketDirMode)
        unlink(path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8CString)

        guard bytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            close(fd)
            throw POSIXError(.ENAMETOOLONG)
        }

        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: bytes.map { UInt8(bitPattern: $0) }) }

        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }

        guard bound == 0, chmod(path, Config.socketFileMode) == 0, listen(fd, 64) == 0 else {
            let code = POSIXErrorCode(rawValue: errno) ?? .EIO
            close(fd)
            throw POSIXError(code)
        }

        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .global())
        source.setEventHandler { [weak self] in self?.acceptAll(fd) }
        source.setCancelHandler { close(fd) }
        source.resume()
        listener = source
    }

    func stop() {
        listener?.cancel()
        listener = nil
        unlink(path)
    }

    private func acceptAll(_ listenFd: Int32) {
        while true {
            let fd = accept(listenFd, nil, nil)
            if fd < 0 { return }  // EWOULDBLOCK: drained

            _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK)

            var one: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))

            var uid: uid_t = 0
            var gid: gid_t = 0

            guard getpeereid(fd, &uid, &gid) == 0, uid == getuid() else {
                close(fd)
                continue
            }

            let handler = self.handler
            // Not a GCD queue: serve() holds its thread while a card waits, and GCD stops at 64 threads.
            Thread.detachNewThread { Self.serve(fd, handler) }
        }
    }

    /// Read the request to EOF, hand it to the main thread, then watch for peer hang-up until a reply is sent.
    private static func serve(_ fd: Int32, _ handler: @escaping @MainActor (HookMessage, ReplyChannel) -> Void) {
        defer { close(fd) }

        // Too long or not readable: close without a line. An empty reply would mean "no opinion".
        guard let data = readRequest(fd), let msg = try? JSONDecoder().decode(HookMessage.self, from: data) else { return }

        let channel = ReplyChannel(fd: fd)
        DispatchQueue.main.async { MainActor.assumeIsolated { handler(msg, channel) } }

        // macOS reports POLLHUP for a closed unix-socket peer only when POLLOUT is asked (events: 0 never fires).
        // POLLOUT is ready at once while the peer is alive, so sleep between checks.
        while !channel.isReplied {
            var p = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            poll(&p, 1, 250)

            if p.revents & Int16(POLLHUP | POLLERR) != 0 {
                if !channel.isReplied {
                    channel.send(nil)  // marks replied: later sends do nothing
                    DispatchQueue.main.async { MainActor.assumeIsolated { channel.onClose?() } }
                }

                return
            }

            usleep(250_000)
        }
    }

    private static func readRequest(_ fd: Int32) -> Data? {
        var out = Data()
        var buf = [UInt8](repeating: 0, count: 65536)

        while true {
            var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            guard poll(&p, 1, Int32(Config.socketIdleTimeout * 1000)) > 0 else { return nil }

            let n = read(fd, &buf, buf.count)
            if n < 0 { return nil }
            if n == 0 { return out }

            out.append(buf, count: n)
            if out.count > Config.socketMaxMessageBytes { return nil }
        }
    }
}
