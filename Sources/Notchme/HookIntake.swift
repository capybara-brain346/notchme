import Foundation
import NotchmeCore

/// Socket -> Adapter -> Store glue. Maps the message, wires the reply channel.
@MainActor
final class HookIntake {
    let store: Store
    private var reads: [String: Task<Void, Never>] = [:]   // newest title/repository read per session

    init(store: Store) { self.store = store }

    func handle(_ msg: HookMessage, _ channel: ReplyChannel) {
        // Not an event: it must not create or change a session.
        if msg.type == Config.statusLineMessageType {
            UsageModel.shared.statusLine(msg.payload)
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

        reads[event.session]?.cancel()
        reads[event.session] = event.kind == .sessionEnd ? nil : describe(event)
    }

    // MARK: Private

    /// Reads title, model, repository and branch off the main thread, so file I/O never delays a reply.
    private func describe(_ event: Event) -> Task<Void, Never> {
        // The session keeps the last known cwd, so an Event without one does not clear the repository.
        let cwd = store.sessions[event.session]?.cwd

        return Task.detached { [store] in
            let transcript = event.transcript.map { SessionInfo.read(transcript: $0) }
            let repo = cwd.flatMap { SessionInfo.repo(cwd: $0) }
            let branch = cwd.flatMap { SessionInfo.branch(cwd: $0) }
            // A model that the Event carries is newer than the transcript's.
            let model = event.model == nil ? transcript?.model : nil

            // A newer event cancels this read: its older result must not win.
            await MainActor.run {
                if Task.isCancelled { return }
                store.describe(event.session, title: transcript?.title, repo: repo, branch: branch, model: model)
            }
        }
    }
}
