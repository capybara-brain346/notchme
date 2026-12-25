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
    public var branch: String?              // git branch of cwd, a short hash when detached
    public var model: String?               // model id or name of the main thread
    public var activity = SessionActivity()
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

/// One open connection waiting for a Decision. A passive request has no connection: its `respond` does nothing.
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
    private var stopListeners: [String: PendingRequest] = [:]   // by session, one at most
    private let adapters: [String: any Adapter]
    private let now: () -> Date

    public init(adapters: [String: any Adapter] = Adapters.all, now: @escaping () -> Date = Date.init) {
        self.adapters = adapters
        self.now = now
    }

    // MARK: Events in

    /// Handle one Event. `respond` sends the reply to the sender; call it exactly once.
    /// Returns an id when the connection stays open: for a user Decision, or for a Stop.
    @discardableResult
    public func receive(_ e: Event, respond: @escaping (JSON?) -> Void) -> UUID? {
        if e.kind == .stopListener { return listen(e, respond: respond) }
        if e.kind != .attach { dropPassedRequests(by: e) }

        // The start or end of a subagent says nothing about the turn of the main thread.
        if e.kind == .subagentStart || e.agent != nil && [.turnEnd, .error, .interrupted, .idle].contains(e.kind) {
            if var s = sessions[e.session] {
                s.updatedAt = now()
                s.activity.record(e, doing: nil, at: now())
                sessions[e.session] = s
            }

            respond(nil)
            return nil
        }

        var s = sessions[e.session] ?? Session(
            id: e.session, source: e.source, cwd: e.cwd, process: e.process, state: .working,
            stopRequestedAt: clearedStops.removeValue(forKey: e.session), startedAt: now(), updatedAt: now()
        )

        if let cwd = e.cwd { s.cwd = cwd }
        // Some agents have no pid on purpose: a terminal alone is also news.
        if e.process.pid != nil || e.process.tty != nil || !e.process.term.isEmpty { s.process = e.process }
        if let t = e.title { s.title = t }
        // A subagent can run another model.
        if let m = e.model, e.agent == nil { s.model = m }

        if e.kind == .attach {
            if sessions[e.session] == nil { s.state = .done }
            sessions[e.session] = s
            respond(nil)
            return nil
        }

        s.updatedAt = now()
        if let t = e.tasks { s.tasks = t }
        if e.cleared { (s.activity, s.tasks) = (SessionActivity(), nil) }

        let listed = s.activity.tasks
        s.activity.record(e, doing: e.tool == nil ? nil : activity(e), at: now())
        // Claude's Task tools send no whole list: the counts come from ours.
        if s.activity.tasks != listed { s.tasks = (s.activity.tasks.filter(\.isDone).count, s.activity.tasks.count) }

        // A stop refuses every tool call and request until the next turn, parallel ones too.
        // A passive request that the Adapter cannot refuse still shows: the agent waits in its terminal.
        let refusable = e.kind == .toolStart || e.kind == .toolEnd
            || e.isRequest && (e.canAnswer || reply(.stop, to: e) != nil)

        if s.stopRequestedAt != nil, refusable {
            // No Stop event follows continue:false, so the main thread is stopped from here on.
            if e.agent == nil, refusalEndsTurn(e.source) { (s.state, s.nowDoing) = (.stopped, nil) }
            sessions[e.session] = s
            respond(reply(.stop, to: e))
            return nil
        }

        switch e.kind {
        case .sessionEnd:
            sessions[e.session] = nil
            releaseRequests(of: e.session)
            endListening(e.session)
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
            s.nowDoing = activity(e)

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
            endListening(e.session)

        case .permission, .question, .plan:
            s.state = .needsYou
            // Some agents send no separate tool start before a permission.
            if e.kind == .permission { s.nowDoing = activity(e) }
            sessions[e.session] = s
            let id = UUID()

            // Codex reports one question through two hooks: the card that can answer it is the only one.
            let answerable = requests.contains { $0.event.canAnswer && $0.event.session == e.session && $0.event.input == e.input }
            if !e.canAnswer, e.input != nil, answerable {
                respond(nil)
                return nil
            }

            guard e.canAnswer else {
                respond(nil)
                requests.append(PendingRequest(id: id, event: e, createdAt: now()) { _ in })
                return nil
            }

            requests.append(PendingRequest(id: id, event: e, createdAt: now(), respond: respond))
            return id

        // All return above.
        case .attach, .stopListener, .subagentStart:
            break
        }

        sessions[e.session] = s
        respond(nil)
        return nil
    }

    /// Title, repository, branch and model, read from disk after the Event. A nil title or model keeps the current one.
    public func describe(_ session: String, title: String?, repo: String?, branch: String? = nil, model: String? = nil) {
        guard var s = sessions[session] else { return }

        let newTitle = title ?? s.title, newModel = model ?? s.model
        guard s.title != newTitle || s.repo != repo || s.branch != branch || s.model != newModel else { return }

        (s.title, s.repo, s.branch, s.model) = (newTitle, repo, branch, newModel)
        sessions[session] = s
    }

    // MARK: Decisions out

    /// The user clicked a button on request `id`'s own card.
    public func decide(_ id: UUID, _ d: Decision) {
        guard let i = requests.firstIndex(where: { $0.id == id }), requests[i].event.canAnswer else { return }

        let r = requests.remove(at: i)
        r.respond(reply(d, to: r.event))
        settle(r.event.session)
    }

    /// The sender closed before a reply (timeout, or the user answered in the terminal).
    public func connectionClosed(_ id: UUID) {
        stopListeners = stopListeners.filter { $0.value.id != id }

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

        if let l = stopListeners.removeValue(forKey: session) { l.respond(reply(.stop, to: l.event)) }

        s.stopRequestedAt = now()

        // A refused request of the main thread ends the turn, and maybe no further event follows.
        if refusalEndsTurn(s.source), pending.contains(where: { $0.event.agent == nil && $0.event.canAnswer }) {
            (s.updatedAt, s.state, s.nowDoing) = (now(), .stopped, nil)
        } else {
            s.state = .working
        }

        sessions[session] = s
    }

    /// Before Jump: free pending requests so the agent shows its own prompt in the terminal.
    /// A passive request stays: it still waits there.
    public func release(_ session: String) {
        releaseRequests(of: session, keepingPassive: true)
        settle(session)
    }

    /// After a kill, or when the user clears a row.
    public func remove(_ session: String) {
        // Stop, then Clear: the agent must still stop.
        clearedStops[session] = sessions[session]?.stopRequestedAt
        releaseRequests(of: session)
        endListening(session)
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
        endListening(s.id)
    }

    /// A Bash command says what it is; other details need the tool name.
    private func activity(_ e: Event) -> String {
        let named = [e.tool, e.detail].compactMap { $0 }.joined(separator: ": ")

        return e.tool == "Bash" ? e.detail ?? named : named
    }

    /// Keeps the connection open until the user presses Stop. It does not create or change a session.
    private func listen(_ e: Event, respond: @escaping (JSON?) -> Void) -> UUID? {
        endListening(e.session)

        if sessions[e.session]?.stopRequestedAt != nil {
            respond(reply(.stop, to: e))
            return nil
        }

        let listener = PendingRequest(id: UUID(), event: e, createdAt: now(), respond: respond)
        stopListeners[e.session] = listener

        return listener.id
    }

    private func endListening(_ session: String) {
        stopListeners.removeValue(forKey: session)?.respond(nil)
    }

    /// Drop the requests that the agent moved past: it got its answer in the terminal or in its app.
    /// A passive one goes when its agent moves on; an answerable one when its turn or its own tool call ends.
    /// A later event is never read as allow or deny: the reply is a release.
    /// shortcut: Claude sends no event for a call that the user denied in Claude, so that card stays until the turn ends.
    private func dropPassedRequests(by e: Event) {
        let endsTurn: Set<EventKind> = [.turnEnd, .sessionEnd, .prompt, .error, .interrupted, .idle]
        let all = e.agent == nil && endsTurn.contains(e.kind)

        func passed(_ r: PendingRequest) -> Bool {
            guard r.event.session == e.session else { return false }

            let sameAgent = r.event.agent == e.agent
            if !r.event.canAnswer { return all || sameAgent }
            guard sameAgent else { return false }

            switch e.kind {
            case .turnEnd, .error, .interrupted, .prompt:
                return true

            // Identical calls all go: which one ended is unknown, and the agent still shows its own prompt.
            case .toolEnd:
                return r.event.tool != nil && r.event.tool == e.tool && sameCall(r.event, e)

            default:
                return false
            }
        }

        // Check first: a removal that removes nothing still redraws the Panel.
        guard requests.contains(where: passed) else { return }

        releaseRequests(where: passed)
        settle(e.session)
    }

    /// Claude changes the input after the answer: it adds the answers to a question and empties a plan.
    private func sameCall(_ request: Event, _ end: Event) -> Bool {
        switch request.kind {
        case .question: request.input?["questions"] == end.input?["questions"]
        case .plan: true
        default: request.input == end.input
        }
    }

    private func hasRequest(_ session: String) -> Bool {
        requests.contains { $0.event.session == session }
    }

    private func pidGone(_ pid: Int32?) -> Bool {
        guard let pid else { return false }
        return kill(pid, 0) != 0 && errno == ESRCH
    }

    private func refusalEndsTurn(_ source: String) -> Bool {
        adapters[source]?.refusalEndsTurn ?? true
    }

    private func reply(_ d: Decision, to e: Event) -> JSON? {
        adapters[e.source]?.reply(d, to: e)
    }

    private func releaseRequests(of session: String, keepingPassive: Bool = false) {
        releaseRequests { $0.event.session == session && ($0.event.canAnswer || !keepingPassive) }
    }

    /// The reply of a passive request goes nowhere.
    private func releaseRequests(where released: (PendingRequest) -> Bool) {
        for r in requests.filter(released) { r.respond(reply(.release, to: r.event)) }
        requests.removeAll(where: released)
    }

    private func settle(_ session: String) {
        guard var s = sessions[session], s.state == .needsYou else { return }
        if hasRequest(session) { return }

        s.state = .working
        sessions[session] = s
    }
}
