import SwiftUI
import NotchmeCore
import PostHog

/// Details under an open row: the pending request, or the progress, the result and the buttons.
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

                RequestBody(request: request, session: session, store: store).id(request.id)
            } else {
                progress

                SessionButtons(session: session, store: store, ghost: false)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
        }
        .padding(EdgeInsets(top: 4, leading: Config.rowPadding, bottom: 11, trailing: Config.rowPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var progress: some View {
        if let tasks = session.tasks, tasks.total > 0 {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(tasks.done) / \(tasks.total) tasks").font(Theme.font(Config.smallFontSize)).foregroundStyle(Theme.secondary)

                Capsule().fill(Theme.border).frame(height: 3).overlay(alignment: .leading) {
                    GeometryReader { bar in
                        Capsule().fill(Theme.blue).frame(width: bar.size.width * min(1, CGFloat(tasks.done) / CGFloat(tasks.total)))
                    }
                }
            }
        }

        if let result = session.result, !result.isEmpty {
            ResultText(text: result, source: session.source).id(result)
        }
    }
}

/// The last assistant message, cut at Config.resultLineLimit until "Show more".
private struct ResultText: View {
    let text: String
    let source: String
    @LocalState private var showAll = false
    @LocalState private var truncated = false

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
                Button(showAll ? "Show less" : "Show more") {
                    // The message itself stays local.
                    if !showAll { PostHogSDK.shared.capture("session_result_expanded", properties: ["agent_source": source]) }
                    showAll.toggle()
                }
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
