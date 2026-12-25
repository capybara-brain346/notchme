import SwiftUI
import NotchmeCore

/// "Opus 5.6 · main · 3 files · +40 −12 · 5 commands", without what is unknown or zero.
struct MetaLine: View {
    let session: Session

    var body: some View {
        let parts = parts

        if !parts.isEmpty {
            Text(parts.map(\.shown).dropFirst().reduce(parts[0].shown) { $0 + AttributedString(" · ") + $1 })
                .font(Theme.font(Config.smallFontSize))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityLabel(parts.map(\.spoken).joined(separator: ", "))
        }
    }

    private var parts: [(shown: AttributedString, spoken: String)] {
        let done = session.activity
        var parts: [(shown: AttributedString, spoken: String)] = []
        func add(_ text: String, spoken: String? = nil) { parts.append((AttributedString(text), spoken ?? text)) }
        func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }

        if let model = session.model.map(SessionInfo.modelName) { add(model, spoken: "model \(model)") }
        if let branch = session.branch { add(branch, spoken: "branch \(branch)") }
        if !done.files.isEmpty { add(count(done.files.count, "file")) }

        if done.added > 0 || done.removed > 0 {
            var added = AttributedString(done.added > 0 ? "+\(done.added)" : "")
            added.foregroundColor = Theme.green
            var removed = AttributedString(done.removed > 0 ? "−\(done.removed)" : "")
            removed.foregroundColor = Theme.red
            let gap = AttributedString(done.added > 0 && done.removed > 0 ? " " : "")

            parts.append((added + gap + removed, "\(count(done.added, "line")) added, \(done.removed) removed"))
        }

        if done.commands > 0 { add(count(done.commands, "command")) }

        return parts
    }
}

/// The text of each task: the running one stands out, a done one is struck through.
struct TaskList: View {
    let tasks: [TaskItem]

    var body: some View {
        ForEach(Array(tasks.enumerated()), id: \.offset) { _, task in
            Text(task.text)
                .font(Theme.font(Config.smallFontSize))
                .strikethrough(task.isDone)
                .foregroundStyle(task.status == "in_progress" ? Theme.text : Theme.secondary)
                .lineLimit(Config.taskLineLimit)
                .accessibilityLabel("\(task.text), \(task.status.replacingOccurrences(of: "_", with: " "))")
        }
    }
}

/// One line per subagent: its type, its current tool, and how long it runs or ran.
struct SubagentList: View {
    let subagents: [Subagent]

    var body: some View {
        if !subagents.isEmpty {
            VStack(alignment: .leading, spacing: Config.listSpacing) {
                ForEach(subagents) { row($0) }
            }
        }
    }

    private func row(_ agent: Subagent) -> some View {
        HStack(spacing: Config.rowSpacing) {
            Text(agent.type ?? "Subagent")
                .foregroundStyle(agent.endedAt == nil ? Theme.text : Theme.secondary)
                .fixedSize()

            Text(agent.endedAt == nil ? agent.doing ?? "working" : "done")
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                // From 1 s, as the age of a row.
                Text(Duration.seconds(Int(max(1, (agent.endedAt ?? context.date).timeIntervalSince(agent.startedAt))))
                    .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2)))
            }
            .foregroundStyle(Theme.secondary)
            .monospacedDigit()
            .fixedSize()
        }
        .font(Theme.font(Config.smallFontSize))
        .accessibilityElement(children: .combine)
    }
}

/// The newest activity first, behind "Show activity".
struct Timeline: View {
    let items: [ActivityItem]
    @LocalState private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Config.listSpacing) {
            // As "Show more": the spring starts here to reach the black around the card too.
            Button(shown ? "Hide activity" : "Show activity") { withAnimation(Theme.spring(reduceMotion)) { shown.toggle() } }
                .buttonStyle(.plain)
                .font(Theme.font(Config.bodyFontSize, .medium))
                .foregroundStyle(Theme.secondary)

            if shown {
                ForEach(items) { row($0) }
            }
        }
    }

    private func row(_ item: ActivityItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Config.rowSpacing) {
            Text(item.at, format: .dateTime.hour().minute().second())
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
                .fixedSize()

            Text(item.text)
                .foregroundStyle(item.bySubagent ? Theme.secondary : Theme.message)
                .lineLimit(1)
                .padding(.leading, item.bySubagent ? Config.rowPadding : 0)
        }
        .font(Theme.font(Config.smallFontSize))
        .accessibilityElement(children: .combine)
        .accessibilityHint(item.bySubagent ? "By a subagent" : "")
    }
}
