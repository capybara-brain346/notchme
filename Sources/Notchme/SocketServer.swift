import Foundation
import NotchmeCore

/// The reply side of one notch-hook connection. Thread-safe; only the first send counts.
final class ReplyChannel: @unchecked Sendable {
    /// Called on the main thread when notch-hook disconnects before a reply was sent.
    var onClose: (@MainActor () -> Void)?

    /// Write {"stdout": reply} as one line, then close.
    func send(_ reply: JSON?) {}
}

// Placeholder API: the Socket implementation replaces the bodies.
final class SocketServer {
    init(path: String = Config.socketPath, handler: @escaping @MainActor (HookMessage, ReplyChannel) -> Void) {}
    func start() throws {}
    func stop() {}
}
