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
    public var state: SessionState {
        didSet { endedAt = isRunning ? nil : endedAt ?? updatedAt }
    }
    public var nowDoing: String?            // "npm test" for Bash, else "Edit: auth.ts"
    public var tasks: (done: Int, total: Int)?
    public var result: String?              // last assistant message
    public var stopRequestedAt: Date?       // a stop is asked and holds until the next turn
    public let startedAt: Date              // first event seen
    public var updatedAt: Date
    public private(set) var endedAt: Date?  // end of the last turn, nil while running

    public var isRunning: Bool { state == .working || state == .needsYou }

    /// Time since the session started. It holds while no turn runs.
    public func runTime(at now: Date) -> TimeInterval {
        (endedAt ?? now).timeIntervalSince(startedAt)
    }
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

    private var clearedStops: [String: Date] = [:]      // stops of sessions the user cleared before they took effect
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
        // The end of a subagent says nothing about the turn of the main thread.
        if e.agent != nil, [.turnEnd, .error, .interrupted, .idle].contains(e.kind) {
            sessions[e.session]?.updatedAt = now()
            respond(nil)
            return nil
        }

        var s = sessions[e.session] ?? Session(
            id: e.session, source: e.source, cwd: e.cwd, process: e.process, state: .working,
            stopRequestedAt: clearedStops.removeValue(forKey: e.session), startedAt: now(), updatedAt: now()
        )

        s.updatedAt = now()
        if let cwd = e.cwd { s.cwd = cwd }
        if e.process.pid != nil { s.process = e.process }
        if let t = e.tasks { s.tasks = t }

        // A stop refuses every tool call and request until the next turn, parallel ones too.
        if s.stopRequestedAt != nil, e.isRequest || e.kind == .toolStart || e.kind == .toolEnd {
            // No Stop event follows continue:false, so the main thread is stopped from here on.
            if e.agent == nil { (s.state, s.nowDoing) = (.stopped, nil) }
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
            s.stopRequestedAt = nil
            s.state = e.kind == .prompt ? .working : .done      // a session start waits for a prompt
            s.result = nil
            s.nowDoing = nil
            if e.kind == .prompt, s.title == nil, e.detail?.isEmpty == false { s.title = e.detail }

        case .toolStart:
            // A background subagent must not hide a failed or stopped main turn.
            if e.agent != nil, s.state == .failed || s.state == .stopped { break }

            s.state = hasRequest(e.session) ? .needsYou : .working
            // A Bash command says what it is; other details need the tool name.
            let named = [e.tool, e.detail].compactMap { $0 }.joined(separator: ": ")
            s.nowDoing = e.tool == "Bash" ? e.detail ?? named : named

        case .toolEnd:
            // A late tool of an ended turn must not revive it.
            if s.isRunning { s.state = hasRequest(e.session) ? .needsYou : .working }

        case .idle:
            // Claude waits for a prompt: the turn is over and its end never arrived.
            if s.isRunning, !hasRequest(e.session) { endTurn(&s) }

        case .needsInput:
            s.state = .needsYou

        case .turnEnd:
            endTurn(&s)
            if let r = e.result { s.result = r }

        case .error, .interrupted:
            s.state = e.kind == .error ? .failed : .stopped
            s.nowDoing = nil
            s.result = e.detail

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

    /// Soft stop: pending requests are refused now, later tool calls and requests until the next turn.
    public func stop(_ session: String) {
        guard var s = sessions[session], s.isRunning else { return }

        let pending = requests.filter { $0.event.session == session }
        requests.removeAll { $0.event.session == session }
        for r in pending { r.respond(reply(.stop, to: r.event)) }

        s.stopRequestedAt = now()

        // A refused request of the main thread ends the turn, and maybe no further event follows.
        if pending.contains(where: { $0.event.agent == nil }) {
            (s.updatedAt, s.state, s.nowDoing) = (now(), .stopped, nil)
        } else {
            s.state = .working
        }

        sessions[session] = s
    }

    /// Before Jump: free pending requests so the agent shows its own prompt in the terminal.
    public func release(_ session: String) {
        releaseRequests(of: session)
        settle(session)
    }

    /// After a kill, or when the user clears a row.
    public func remove(_ session: String) {
        // Stop, then Clear: the agent must still stop.
        clearedStops[session] = sessions[session]?.stopRequestedAt
        releaseRequests(of: session)
        sessions[session] = nil
    }

    /// Drop finished sessions that had no event for `ttl` seconds.
    public func prune(ttl: TimeInterval = Config.finishedSessionTTL) {
        let cutoff = now().addingTimeInterval(-ttl)
        let stale = sessions.values.filter { s in
            // A live-looking session whose agent process is gone will never send another event.
            if s.isRunning || hasRequest(s.id) { return pidGone(s.process.pid) }
            return s.updatedAt <= cutoff
        }

        // remove() also releases requests: one without a session has no row to answer it from.
        for s in stale { remove(s.id) }
    }

    /// True when Kill should show: a soft stop had no effect for Config.killOfferDelay.
    public func offersKill(_ session: String) -> Bool {
        guard let s = sessions[session], s.isRunning, let at = s.stopRequestedAt else { return false }
        return now().timeIntervalSince(at) >= Config.killOfferDelay
    }

    // MARK: Private

    /// The main turn is over. A request of a background subagent can still wait.
    private func endTurn(_ s: inout Session) {
        s.state = hasRequest(s.id) ? .needsYou : s.stopRequestedAt != nil ? .stopped : .done
        s.nowDoing = nil
    }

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
