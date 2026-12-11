import SwiftUI
import NotchmeCore

/// Pending request first (one at a time, oldest first), then the fleet list.
struct ExpandedView: View {
    @ObservedObject var store: Store
    let geometry: NotchGeometry

    private var sessions: [Session] {
        store.sessions.values.sorted { ($0.state == .needsYou ? 0 : 1, $1.updatedAt) < ($1.state == .needsYou ? 0 : 1, $0.updatedAt) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: geometry.notchHeight)

            // Plain content while it fits; a ScrollView only past the max height (a ScrollView has no intrinsic height).
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
            }
            .frame(maxHeight: Config.expandedMaxHeight - geometry.notchHeight)
        }
        .frame(width: Config.expandedWidth)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var content: some View {
        VStack(spacing: 8) {
            if let r = store.requests.first {
                RequestCard(request: r, position: 1, total: store.requests.count, store: store).id(r.id)
            }

            ForEach(sessions) { SessionCard(session: $0, store: store) }

            if sessions.isEmpty && store.requests.isEmpty {
                Text("No agent sessions").foregroundStyle(.secondary).padding(.vertical, 8)
            }
        }
        .padding(12)
    }
}
