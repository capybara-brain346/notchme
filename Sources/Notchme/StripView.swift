import SwiftUI
import NotchmeCore

/// The strip: a small pill below the notch with the agent marks and the session counts per state. At a side edge it is a
/// column, as wide as the pill is high.
struct StripView: View {
    @ObservedObject var store: Store
    let vertical: Bool

    private var counts: [(state: SessionState, count: Int)] { stripCounts(store.sessions.values.map(\.state)) }

    var body: some View {
        stack(Config.stripSpacing) {
            stack(Config.stripIconSpacing) {
                ForEach(stripAgents(store.sessions.values), id: \.self) { AgentIcon(source: $0, size: Config.stripIconSize) }
            }

            ForEach(counts, id: \.state) { item in
                stack(Config.stripCountSpacing) {
                    StatusBadge(state: item.state, size: Config.stripBadgeSize)

                    Text("\(item.count)")
                        .font(Theme.font(Config.countFontSize, .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                }
            }
        }
        .fixedSize(horizontal: !vertical, vertical: vertical)
        .padding(vertical ? .vertical : .horizontal, Config.stripPadding)
        .frame(width: vertical ? Config.stripHeight : nil, height: vertical ? nil : Config.stripHeight)
        // With no sessions the column is empty; it must stay big enough to hit.
        .frame(minHeight: vertical ? Config.stripEmptyLength : nil)
        .background(Theme.background)
        .clipShape(Capsule())
        .overlay { Capsule().strokeBorder(Theme.stripBorder) }
        .contentShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(store.sessions.isEmpty ? "No agent sessions" : summary)
    }

    /// A row at the top, a column at a side.
    private func stack(_ spacing: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))

        return layout { content() }
    }

    /// All agents and states, also those the strip has no room for.
    private var summary: String {
        Set(store.sessions.values.map(\.source)).sorted().map { source in
            let states = stateCounts(store.sessions.values.filter { $0.source == source }.map(\.state))
                .map { "\($0.count) \($0.state.label)" }
                .joined(separator: ", ")

            return "\(Config.agent(source)?.name ?? source): \(states)"
        }
        .joined(separator: "; ")
    }
}
