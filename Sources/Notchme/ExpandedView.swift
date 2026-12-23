import SwiftUI
import NotchmeCore
import PostHog

/// Body below the menu bar: one row per session, the selected one open. It is created again on each open.
struct ExpandedView: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    /// Row order, frozen while the Panel is open. Rows still move when a card above them opens, closes or changes height.
    @LocalState private var order: [String]
    /// The pending requests the list takes clicks for; nil right after a change.
    @LocalState private var armed: [UUID]?

    init(store: Store, ui: PanelUI) {
        self.store = store
        self.ui = ui

        // Most urgent first, then by agent and id.
        let urgency = { (s: Session) in Config.stateOrder.firstIndex(of: s.state) ?? Config.stateOrder.count }
        let sorted = store.sessions.values.sorted { (urgency($0), $0.source, $0.id) < (urgency($1), $1.source, $1.id) }
        _order = LocalState(initialValue: sorted.map(\.id))
        // Nothing changed yet, so a Panel opened by hover takes clicks at once.
        _armed = LocalState(initialValue: store.requests.map(\.id))
    }

    private var requestIDs: [UUID] { store.requests.map(\.id) }

    /// The request of the open card.
    private var shownRequest: UUID? { store.requests.first { $0.event.session == ui.selected }?.id }

    private var sessions: [Session] {
        order.compactMap { store.sessions[$0] } + store.sessions.values.filter { !order.contains($0.id) }.sorted { $0.id < $1.id }
    }

    private var listMaxHeight: CGFloat {
        Config.expandedMaxHeight - ui.geometry.menuBarHeight - 2 * Config.expandedPadding
    }

    var body: some View {
        Group {
            if store.sessions.isEmpty {
                Text("No agent sessions")
                    .font(Theme.font(Config.bodyFontSize))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: Config.rowHeight)
            } else {
                // A card that goes away puts another button under the pointer: a double click must not press it.
                // Compared here, not set in onChange, so the block applies in the same update as the change.
                list.allowsHitTesting(armed == requestIDs)
            }
        }
        .padding(Config.expandedPadding)
        // Sessions that arrive while open go to the end, in the order they came.
        .onChange(of: Set(store.sessions.keys)) { _, ids in order += ids.subtracting(order).sorted() }
        // Also blocks when the requests return to an earlier list.
        .onChange(of: requestIDs) { armed = nil }
        .task(id: requestIDs) {
            try? await Task.sleep(for: .seconds(Config.requestArmDelay))
            if !Task.isCancelled { armed = requestIDs }
        }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            CappedScroll(maxHeight: listMaxHeight) {
                VStack(spacing: 0) {
                    ForEach(sessions) { session in
                        SessionRow(session: session, store: store, selected: ui.selected == session.id) {
                            trackRowClick(session)
                            ui.toggle(session.id, hasRequest: store.requests.contains { $0.event.session == session.id })
                        }
                    }
                }
            }
            .onChange(of: ui.selected, initial: true) { scrollToSelected(proxy) }
            // A new request changes the height of the open card.
            .onChange(of: shownRequest) { scrollToSelected(proxy) }
        }
    }

    /// Call before the toggle: it changes which card is open.
    private func trackRowClick(_ session: Session) {
        let request = store.requests.first { $0.event.session == session.id }

        if ui.selected != session.id {
            PostHogSDK.shared.capture("session_card_opened", properties: [
                "agent_source": session.source,
                "session_state": session.state.rawValue,
                "had_pending_request": request != nil,
            ])
        } else if let request {
            PostHogSDK.shared.capture("agent_request_set_aside", properties: [
                "agent_source": request.event.source,
                "request_kind": request.event.kind.rawValue,
            ])
        }
    }

    private func scrollToSelected(_ proxy: ScrollViewProxy) {
        guard let selected = ui.selected else { return }

        // After this update, so that the card has its new height.
        DispatchQueue.main.async { proxy.scrollTo(selected) }
    }
}
