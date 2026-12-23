import Foundation
import NotchmeCore
import PostHog

/// Socket -> Adapter -> Store glue. Maps the message, wires the reply channel.
@MainActor
final class HookIntake {
    let store: Store
    private var reads: [String: Task<Void, Never>] = [:]   // newest title/repository read per session

    init(store: Store) { self.store = store }

    func handle(_ msg: HookMessage, _ channel: ReplyChannel) {
        guard let event = Adapters.event(from: msg) else {
            channel.send(nil)
            return
        }

        let wasTracked = store.sessions[event.session] != nil
        let requestID = store.receive(event, respond: { channel.send($0) })

        if !wasTracked, store.sessions[event.session] != nil {
            PostHogSDK.shared.capture("agent_session_tracked", properties: ["agent_source": event.source])
        }

        if let id = requestID {
            let properties: [String: Any] = ["agent_source": event.source, "request_kind": event.kind.rawValue]
            PostHogSDK.shared.capture("agent_request_received", properties: properties)
            PostHogSDK.shared.logger?.info("agent request received", attributes: properties)

            channel.onClose = { [store] in
                // Still pending: nobody answered it in Notchme.
                if store.requests.contains(where: { $0.id == id }) {
                    PostHogSDK.shared.capture("agent_request_abandoned", properties: properties)
                    PostHogSDK.shared.logger?.warn("agent request closed unanswered in notchme", attributes: properties)
                }
                store.connectionClosed(id)
            }
        }

        reads[event.session]?.cancel()
        reads[event.session] = event.kind == .sessionEnd ? nil : describe(event)
    }

    // MARK: Private

    /// Reads title and repository off the main thread, so file I/O never delays a reply.
    private func describe(_ event: Event) -> Task<Void, Never> {
        // The session keeps the last known cwd, so an Event without one does not clear the repository.
        let cwd = store.sessions[event.session]?.cwd

        return Task.detached { [store] in
            let title = event.transcript.flatMap { SessionInfo.title(transcript: $0) }
            let repo = cwd.flatMap { SessionInfo.repo(cwd: $0) }

            // A newer event cancels this read: its older result must not win.
            await MainActor.run {
                if !Task.isCancelled { store.describe(event.session, title: title, repo: repo) }
            }
        }
    }
}
