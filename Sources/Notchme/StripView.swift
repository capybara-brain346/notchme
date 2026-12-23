import SwiftUI
import NotchmeCore

/// The strip: a small pill below the notch with the agent marks and the session counts per state.
struct StripView: View {
    @ObservedObject var store: Store

    private var counts: [(state: SessionState, count: Int)] { stripCounts(store.sessions.values.map(\.state)) }

    var body: some View {
        HStack(spacing: Config.stripSpacing) {
            HStack(spacing: Config.stripIconSpacing) {
                ForEach(stripAgents(store.sessions.values), id: \.self) { AgentIcon(source: $0, size: Config.stripIconSize) }
            }

            ForEach(counts, id: \.state) { item in
                HStack(spacing: Config.stripCountSpacing) {
                    StatusBadge(state: item.state, size: Config.stripBadgeSize)

                    Text("\(item.count)")
                        .font(Theme.font(Config.countFontSize, .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, Config.stripPadding)
        .frame(height: Config.stripHeight)
        .background(Theme.background)
        .clipShape(Capsule())
        .overlay { Capsule().strokeBorder(Theme.stripBorder) }
        .contentShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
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
