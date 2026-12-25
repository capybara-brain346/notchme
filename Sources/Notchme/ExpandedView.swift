import SwiftUI
import NotchmeCore

/// Body below the menu bar: one row per session, the selected one open. It is created again on each open.
struct ExpandedView: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    /// Row order, frozen while the Panel is open. Rows still move when a card above them opens, closes or changes height.
    @LocalState private var order: [String]
    /// The pending requests the list takes clicks for; nil right after a change.
    @LocalState private var armed: [UUID]?
    /// Read once, when the Panel opens.
    @LocalState private var notices: [String] = []
    @LocalState private var noticesHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        // Only the Panel at the top has the menu bar over it.
        let menuBar = ui.geometry.edge == .top ? ui.geometry.menuBarHeight : 0

        return Config.expandedMaxHeight - menuBar - 2 * Config.expandedPadding - noticesHeight
    }

    var body: some View {
        VStack(spacing: 0) {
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
                    // Takes the press while the list does not.
                    .background { Color.clear.contentShape(Rectangle()) }
                    // Does nothing: a drag from here belongs to its button, text or field, and never moves the Panel.
                    .gesture(DragGesture(minimumDistance: Config.dragMinDistance))
            }

            // All are below the list, and the list gives them their room.
            VStack(spacing: 0) {
                UsageView(store: store)
                noticeLines
                dragDots
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { noticesHeight = $0 }
        }
        .padding(Config.expandedPadding)
        .onAppear { notices = ui.notices() }
        // Sessions that arrive while open go to the end, in the order they came.
        .onChange(of: Set(store.sessions.keys)) { _, ids in order += ids.subtracting(order).sorted() }
        // Also blocks when the requests return to an earlier list.
        .onChange(of: requestIDs) { armed = nil }
        .task(id: requestIDs) {
            try? await Task.sleep(for: .seconds(Config.requestArmDelay))
            if !Task.isCancelled { armed = requestIDs }
        }
    }

    /// Hover opens the Panel before a drag can start, so the open Panel shows a place to drag. PanelRoot has the gesture.
    private var dragDots: some View {
        HStack(spacing: Config.dragDotSpacing) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().fill(Theme.secondary).frame(width: Config.dragDotSize, height: Config.dragDotSize)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Config.dragRowHeight)
        .contentShape(Rectangle())
        .help(Config.dragHint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Config.dragHint)
    }

    private var noticeLines: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(notices, id: \.self) { notice in
                Text(notice)
                    .font(Theme.font(Config.smallFontSize))
                    .foregroundStyle(Theme.secondary)
                    .padding(.horizontal, Config.rowPadding)
                    .padding(.vertical, Config.expandedPadding)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            CappedScroll(maxHeight: listMaxHeight) {
                VStack(spacing: 0) {
                    ForEach(sessions) { session in
                        SessionRow(session: session, store: store, selected: ui.selected == session.id) {
                            ui.toggle(session.id, hasRequest: store.requests.contains { $0.event.session == session.id })
                        }
                        .transition(Fade())
                    }
                }
            }
            .onChange(of: ui.selected, initial: true) { scrollToSelected(proxy) }
            // A new request changes the height of the open card.
            .onChange(of: shownRequest) { scrollToSelected(proxy) }
        }
    }

    private func scrollToSelected(_ proxy: ScrollViewProxy) {
        guard let selected = ui.selected else { return }

        // After this update, so that the card has its new height.
        DispatchQueue.main.async {
            withAnimation(Theme.spring(reduceMotion)) { proxy.scrollTo(selected) }
        }
    }
}
