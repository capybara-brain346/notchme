import SwiftUI
import NotchmeCore

struct HeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Pending request first (one at a time, oldest first), then the fleet list.
struct ExpandedView: View {
    @ObservedObject var store: Store
    let geometry: NotchGeometry
    @LocalState private var contentHeight: CGFloat = 0

    private var sessions: [Session] {
        store.sessions.values.sorted { ($0.state == .needsYou ? 0 : 1, $1.updatedAt) < ($1.state == .needsYou ? 0 : 1, $0.updatedAt) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: geometry.notchHeight)

            ScrollView {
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
                .background(GeometryReader { Color.clear.preference(key: HeightKey.self, value: $0.size.height) })
            }
            .frame(height: min(contentHeight, Config.expandedMaxHeight - geometry.notchHeight))
            .onPreferenceChange(HeightKey.self) { contentHeight = $0 }
        }
        .frame(width: Config.expandedWidth)
    }
}
