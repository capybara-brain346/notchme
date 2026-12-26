import SwiftUI
import NotchmeCore

/// The usage of all agents, kept between two opens of the Panel.
@MainActor
final class UsageModel: ObservableObject {
    static let shared = UsageModel()

    @Published private(set) var snapshot = UsageSnapshot()
    private let reader = UsageReader()

    func refresh(live: Set<String>) async { snapshot = await reader.refresh(live: live) }

    func statusLine(_ payload: JSON) { Task { snapshot = await reader.statusLine(payload) } }
}

extension UsageTotals {
    /// "1.2M tokens", "$0.42"; a value that is zero is left out.
    var parts: [String] {
        let locale = Config.usageLocale

        return [tokens > 0 ? "\(tokens.formatted(.number.notation(.compactName).locale(locale))) tokens" : nil,
                cost > 0 ? cost.formatted(.currency(code: "USD").locale(locale)) : nil].compactMap { $0 }
    }
}

/// One quiet line per agent that has usage data. It reads while it is on screen, so only while the Panel is open.
struct UsageView: View {
    @ObservedObject var store: Store
    @ObservedObject private var usage = UsageModel.shared

    var body: some View {
        let now = Date.now
        let lines = Config.agents.compactMap { agent in line(agent.source, at: now).map { (agent: agent, text: $0) } }

        VStack(alignment: .leading, spacing: Config.usageLineSpacing) {
            ForEach(lines, id: \.agent.source) { line in
                HStack(spacing: Theme.rowSpacing) {
                    AgentIcon(source: line.agent.source, size: Config.rowIconSize)
                    Text(line.text).lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(line.agent.name) usage: \(String(line.text.characters))")
            }
        }
        .font(Theme.font(Theme.smallFontSize))
        .foregroundStyle(Theme.secondary)
        .padding(.horizontal, Config.rowPadding)
        .padding(.vertical, lines.isEmpty ? 0 : Config.expandedPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task {
            while !Task.isCancelled {
                await usage.refresh(live: Set(store.sessions.keys))
                try? await Task.sleep(for: .seconds(Config.usageRefreshInterval))
            }
        }
    }

    /// "5h 42% · resets 14:00 · 7d 18% · Today 1.2M tokens"
    private func line(_ source: String, at now: Date) -> AttributedString? {
        var parts: [AttributedString] = []

        for window in LimitWindow.allCases {
            guard let reading = usage.snapshot.limits[source]?[window] else { continue }
            guard let used = reading.percent(at: now).flatMap({ Int(exactly: $0.rounded()) }) else {
                parts.append(AttributedString("\(window.label) unknown"))
                continue
            }

            var value = AttributedString("\(used)%")
            if used >= Config.usageCriticalPercent {
                value.foregroundColor = Theme.red
            } else if used >= Config.usageWarnPercent {
                value.foregroundColor = Theme.yellow
            }
            parts.append(AttributedString("\(window.label) ") + value)

            if window == .fiveHour {
                parts.append(AttributedString("resets \(reading.resetsAt.formatted(date: .omitted, time: .shortened))"))
            }
        }

        if let today = usage.snapshot.today[source]?.parts, !today.isEmpty {
            parts.append(AttributedString("Today \(today.joined(separator: " · "))"))
        }

        guard let first = parts.first else { return nil }

        return parts.dropFirst().reduce(first) { $0 + AttributedString(" · ") + $1 }
    }
}
