import Foundation
import NotchmeCore

/// Socket -> Adapter -> Store glue. Drops duplicates, maps the message, wires the reply channel.
@MainActor
final class HookIntake {
    let store: Store
    private var seen: [Int: Date] = [:]

    init(store: Store) { self.store = store }

    func handle(_ msg: HookMessage, _ channel: ReplyChannel) {
        if isDuplicate(msg) {
            channel.send(nil)
            return
        }

        guard let event = Adapters.event(from: msg) else {
            channel.send(nil)
            return
        }

        if let id = store.receive(event, respond: { channel.send($0) }) {
            channel.onClose = { [store] in store.connectionClosed(id) }
        }
    }

    private func isDuplicate(_ msg: HookMessage) -> Bool {
        let now = Date()
        seen = seen.filter { now.timeIntervalSince($0.value) < Config.duplicateWindow }

        var h = Hasher()
        h.combine(msg.source)
        h.combine(msg.payload.data())
        let key = h.finalize()

        if seen[key] != nil { return true }

        seen[key] = now
        return false
    }
}
