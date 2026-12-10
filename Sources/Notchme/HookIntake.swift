import Foundation
import NotchmeCore

// Placeholder API: the Socket implementation replaces the body.
/// Socket -> Adapter -> Store glue. Drops duplicates, maps the message, wires the reply channel.
@MainActor
final class HookIntake {
    let store: Store
    init(store: Store) { self.store = store }
    func handle(_ msg: HookMessage, _ channel: ReplyChannel) {}
}
