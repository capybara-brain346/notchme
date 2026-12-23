import Foundation
import Combine

public enum SessionState: String, Sendable {
    case working, needsYou, done, failed, stopped
}

public struct Session: Identifiable, Sendable {
    public let id: String                   // namespaced: "claude:<session_id>"
    public let source: String
    public var cwd: String?
    public var title: String?               // transcript title, or the first prompt line
    public var repo: String?                // git repository name of cwd
    public var process: AgentProcess        // for Stop/Kill and Jump
    public var state: SessionState
    public var nowDoing: String?            // "npm test" for Bash, else "Edit: auth.ts"
    public var tasks: (done: Int, total: Int)?
    public var result: String?              // last assistant message
    public var stopFlag: Bool
    public var stopRequestedAt: Date?
    public var updatedAt: Date
}

/// One open notch-hook connection waiting for a Decision.
public struct PendingRequest: Identifiable {
    public let id: UUID
    public let event: Event
    public let createdAt: Date
    let respond: (JSON?) -> Void
}

/// All sessions and pending requests, in memory only (technical-spec section 8). Main thread only.
@MainActor
public final class Store: ObservableObject {
    @Published public private(set) var sessions: [String: Session] = [:]
    @Published public private(set) var requests: [PendingRequest] = []   // oldest first

    private let adapters: [String: any Adapter]
    private let now: () -> Date

    public init(adapters: [String: any Adapter] = Adapters.all, now: @escaping () -> Date = Date.init) {
        self.adapters = adapters
        self.now = now
    }

    // MARK: Events in

    /// Handle one Event. `respond` sends the reply line to notch-hook; call it exactly once.
    /// Returns the request id when the connection stays open for a user Decision.
    @discardableResult
    public func receive(_ e: Event, respond: @escaping (JSON?) -> Void) -> UUID? {
        var s = sessions[e.session] ?? Session(
            id: e.session, source: e.source, cwd: e.cwd, process: e.process, state: .working,
            stopFlag: false, updatedAt: now()
        )

        s.updatedAt = now()
        if let cwd = e.cwd { s.cwd = cwd }
        if e.process.pid != nil { s.process = e.process }
        if let t = e.tasks { s.tasks = t }

        // One stop per request: the flag clears once sent. A new prompt or session start is a fresh turn.
        if s.stopFlag, ![.turnEnd, .sessionEnd, .prompt, .sessionStart].contains(e.kind) {
            s.stopFlag = false
            sessions[e.session] = s
            respond(reply(.stop, to: e))
            return nil
        }

        switch e.kind {
        case .sessionEnd:
            sessions[e.session] = nil
            releaseRequests(of: e.session)
            respond(nil)
            return nil

        case .sessionStart, .prompt:
            s.stopFlag = false
            s.stopRequestedAt = nil
            s.state = .working
            s.result = nil
            s.nowDoing = nil
            if e.kind == .prompt, s.title == nil, e.detail?.isEmpty == false { s.title = e.detail }

        case .toolStart:
            s.state = hasRequest(e.session) ? .needsYou : .working
            // A Bash command says what it is; other details need the tool name.
            let named = [e.tool, e.detail].compactMap { $0 }.joined(separator: ": ")
            s.nowDoing = e.tool == "Bash" ? e.detail ?? named : named

        case .toolEnd:
            s.state = hasRequest(e.session) ? .needsYou : .working

        case .idle:
            if s.state == .working { s.state = .needsYou }

        case .turnEnd:
            s.state = s.stopRequestedAt != nil ? .stopped : .done
            s.stopFlag = false
            s.stopRequestedAt = nil
            s.nowDoing = nil
            if let r = e.result { s.result = r }

        case .error:
            s.state = .failed
            if let d = e.detail { s.result = d }

        case .permission, .question, .plan:
            s.state = .needsYou
            sessions[e.session] = s
            let id = UUID()

            requests.append(PendingRequest(id: id, event: e, createdAt: now(), respond: respond))
            return id
        }

        sessions[e.session] = s
        respond(nil)
        return nil
    }

    /// Title and repository, read from disk after the Event. A nil title keeps the current one.
    public func describe(_ session: String, title: String?, repo: String?) {
        guard var s = sessions[session] else { return }

        let newTitle = title ?? s.title
        guard s.title != newTitle || s.repo != repo else { return }

        s.title = newTitle
        s.repo = repo
        sessions[session] = s
    }

    // MARK: Decisions out

    /// The user clicked a button on request `id`'s own card.
    public func decide(_ id: UUID, _ d: Decision) {
        guard let i = requests.firstIndex(where: { $0.id == id }) else { return }

        let r = requests.remove(at: i)
        r.respond(reply(d, to: r.event))
        settle(r.event.session)
    }

    /// notch-hook disconnected before a reply (timeout, or the user answered in the terminal).
    public func connectionClosed(_ id: UUID) {
        guard let i = requests.firstIndex(where: { $0.id == id }) else { return }

        let r = requests.remove(at: i)
        settle(r.event.session)
    }

    /// Soft stop: the next event from the session gets continue:false; a pending request gets it now.
    public func stop(_ session: String) {
        guard var s = sessions[session] else { return }

        s.stopFlag = true
        s.stopRequestedAt = now()
        sessions[session] = s

        for r in requests where r.event.session == session {
            r.respond(reply(.stop, to: r.event))
        }
        requests.removeAll { $0.event.session == session }
    }

    /// Before Jump: free pending requests so the agent shows its own prompt in the terminal.
    public func release(_ session: String) {
        releaseRequests(of: session)
        settle(session)
    }

    /// After a kill, or when the user clears a finished worker.
    public func remove(_ session: String) {
        releaseRequests(of: session)
        sessions[session] = nil
    }

    /// Drop finished sessions that had no event for `ttl` seconds.
    public func prune(ttl: TimeInterval = Config.finishedSessionTTL) {
        let cutoff = now().addingTimeInterval(-ttl)
        let stale = sessions.values.filter { s in
            // A live-looking session whose agent process is gone will never send another event.
            if s.state == .working || s.state == .needsYou || hasRequest(s.id) { return pidGone(s.process.pid) }
            return s.updatedAt <= cutoff
        }

        // remove() also releases requests: one without a session has no row to answer it from.
        for s in stale { remove(s.id) }
    }

    /// True when Kill should show: a soft stop had no effect for Config.killOfferDelay.
    public func offersKill(_ session: String) -> Bool {
        guard let at = sessions[session]?.stopRequestedAt else { return false }
        return now().timeIntervalSince(at) >= Config.killOfferDelay
    }

    // MARK: Private

    private func hasRequest(_ session: String) -> Bool {
        requests.contains { $0.event.session == session }
    }

    private func pidGone(_ pid: Int32?) -> Bool {
        guard let pid else { return false }
        return kill(pid, 0) != 0 && errno == ESRCH
    }

    private func reply(_ d: Decision, to e: Event) -> JSON? {
        adapters[e.source]?.reply(d, to: e)
    }

    private func releaseRequests(of session: String) {
        for r in requests where r.event.session == session {
            r.respond(nil)
        }
        requests.removeAll { $0.event.session == session }
    }

    private func settle(_ session: String) {
        guard var s = sessions[session], s.state == .needsYou else { return }
        if hasRequest(session) { return }

        s.state = .working
        sessions[session] = s
    }
}
