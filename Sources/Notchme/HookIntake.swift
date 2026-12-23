import Foundation
import NotchmeCore

/// Socket -> Adapter -> Store glue. Maps the message, wires the reply channel.
@MainActor
final class HookIntake {
    let store: Store

    init(store: Store) { self.store = store }

    func handle(_ msg: HookMessage, _ channel: ReplyChannel) {
        guard let event = Adapters.event(from: msg) else {
            channel.send(nil)
            return
        }

        if let id = store.receive(event, respond: { channel.send($0) }) {
            channel.onClose = { [store] in store.connectionClosed(id) }
        }
    }
}
