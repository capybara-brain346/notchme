import SwiftUI
import NotchmeCore

/// Details under an open row: the pending request, or what the session did and its result.
struct SessionDetail: View {
    let session: Session
    @ObservedObject var store: Store

    private var requests: [PendingRequest] { store.requests.filter { $0.event.session == session.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: Config.stackSpacing) {
            if let request = requests.first {
                // With no repository the row does not tell where the request comes from.
                if session.repo == nil, let cwd = session.cwd {
                    Text(cwd)
                        .font(Theme.font(Config.smallFontSize))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                if requests.count > 1 {
                    Text("1 of \(requests.count)").font(Theme.font(Config.smallFontSize)).foregroundStyle(Theme.secondary)
                }

                RequestBody(request: request, store: store).id(request.id)
            } else {
                progress
            }

            SessionUsageView(session: session.id)
        }
        .padding(EdgeInsets(top: 4, leading: Config.rowPadding, bottom: 11, trailing: Config.rowPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var progress: some View {
        let tasks = session.tasks.flatMap { $0.total > 0 ? $0 : nil }
        let result = session.result.flatMap { $0.isEmpty ? nil : $0 }

        MetaLine(session: session)

        if let tasks {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(tasks.done) / \(tasks.total) tasks").font(Theme.font(Config.smallFontSize)).foregroundStyle(Theme.secondary)

                Capsule().fill(Theme.border).frame(height: 3).overlay(alignment: .leading) {
                    GeometryReader { bar in
                        Capsule().fill(Theme.blue).frame(width: bar.size.width * min(1, CGFloat(tasks.done) / CGFloat(tasks.total)))
                    }
                }

                TaskList(tasks: session.activity.tasks)
            }
        }

        SubagentList(subagents: session.activity.subagents)

        if let result {
            ResultText(text: result).id(result)
        }

        // An open card is never empty.
        if tasks == nil, result == nil {
            Text([session.nowDoing, session.cwd].compactMap { $0 }.first { !$0.isEmpty } ?? "No details yet")
                .font(Theme.font(Config.smallFontSize))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }

        if !session.activity.timeline.isEmpty {
            Timeline(items: session.activity.timeline)
        }
    }
}

/// The last assistant message, cut at Config.resultLineLimit until "Show more".
private struct ResultText: View {
    let text: String
    @LocalState private var showAll = false
    @LocalState private var truncated = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            message
                .lineLimit(showAll ? nil : Config.resultLineLimit)
                .background {
                    // The second view appears only when the full text does not fit in the cut text's height.
                    ViewThatFits(in: .vertical) {
                        message.fixedSize(horizontal: false, vertical: true).hidden()
                        Color.clear.onAppear { truncated = true }
                    }
                }

            if truncated {
                // The state is local, so the spring starts here to reach the black around the card too.
                Button(showAll ? "Show less" : "Show more") { withAnimation(Theme.spring(reduceMotion)) { showAll.toggle() } }
                    .buttonStyle(.plain)
                    .font(Theme.font(Config.bodyFontSize, .medium))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(.vertical, Config.messageLineSpacing / 2)
    }

    private var message: some View {
        Text(text)
            .font(Theme.font(Config.bodyFontSize))
            .lineSpacing(Config.messageLineSpacing)
            .foregroundStyle(Theme.message)
    }
}
