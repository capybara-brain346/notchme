import SwiftUI
import NotchmeCore

/// One session: its row, and when selected its details in the same card.
struct SessionRow: View {
    let session: Session
    @ObservedObject var store: Store
    let selected: Bool
    let action: () -> Void
    @LocalState private var hovered = false

    private var name: String { session.title ?? session.repo ?? Config.agent(session.source)?.name ?? session.source }

    /// nil when the name already is the repository.
    private var repo: String? { session.title == nil ? nil : session.repo }

    var body: some View {
        let card = RoundedRectangle(cornerRadius: Config.cardCornerRadius)

        VStack(spacing: 0) {
            line

            if selected {
                SessionDetail(session: session, store: store).transition(Fade())
            }
        }
        // The border keeps its room when closed, so that nothing moves by a point.
        .padding(1)
        .background(card.fill(selected ? Theme.card : .clear))
        // The details must stay inside while the card changes height.
        .clipShape(card)
        .overlay(card.strokeBorder(selected ? Theme.border : .clear))
        // The row moves as one: an age that changes during the move would appear at its end position.
        .geometryGroup()
    }

    /// The row, which opens the card, and beside it the actions.
    private var line: some View {
        HStack(spacing: Config.rowSpacing) {
            row

            RowActions(session: session, name: name, store: store)
        }
        .padding(.trailing, Config.rowPadding)
        .background(RoundedRectangle(cornerRadius: Config.rowCornerRadius).fill(hovered ? Theme.hover : .clear))
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .motion(hovered)
    }

    private var row: some View {
        Button(action: action) {
            HStack(spacing: Config.rowSpacing) {
                AgentIcon(source: session.source, size: Config.rowIconSize)

                Text(name)
                    .font(Theme.font(Config.bodyFontSize, .medium))
                    .lineLimit(1)
                    .padding(.leading, 2)
                    .layoutPriority(2)

                // Takes the free space, so it also truncates first. The minimum keeps a squeezed name from being half a letter.
                Text(repo ?? "")
                    .font(Theme.font(Config.bodyFontSize))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .frame(minWidth: repo == nil ? 0 : Config.rowRepoMinWidth, maxWidth: .infinity, alignment: .leading)

                tail
                age
                StatusBadge(state: session.state, size: Config.rowBadgeSize)
            }
            .padding(.leading, Config.rowPadding)
            .frame(height: Config.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel("\(name), \(session.state.label)")
    }

    /// The kind of the pending request, else a stop in progress, the error, or what a working session does now.
    @ViewBuilder private var tail: some View {
        if let request = store.requests.first(where: { $0.event.session == session.id }) {
            badge(request.event.kind)
        } else if session.isRunning, session.stopRequestedAt != nil {
            activity("Stopping…")
        } else if session.state == .failed, let result = session.result, !result.isEmpty {
            activity(result, font: Theme.font(Config.smallFontSize), color: Theme.red, maxWidth: Config.rowErrorMaxWidth)
        } else if session.state == .working, let doing = session.nowDoing, !doing.isEmpty {
            activity(doing)
        }
    }

    private func activity(_ text: String, font: Font = Theme.mono(Config.smallFontSize), color: Color = Theme.secondary,
                          maxWidth: CGFloat = Config.rowActivityMaxWidth) -> some View {
        CapWidth(maxWidth: maxWidth) {
            Text(text)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .layoutPriority(1)
    }

    private func badge(_ kind: EventKind) -> some View {
        let label = switch kind {
        case .question: "Question"
        case .plan: "Plan"
        default: "Permission"
        }

        return Text(label)
            .font(Theme.font(Config.badgeFontSize, .medium))
            .padding(.horizontal, 8)
            .frame(height: 20)
            .overlay(RoundedRectangle(cornerRadius: Config.requestBadgeCornerRadius).strokeBorder(Theme.strongBorder))
            .fixedSize()
    }

    private var age: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            // From 1 s: zero would show as "0h 0m 0s".
            Text(Duration.seconds(Int(max(1, session.runTime(at: context.date))))
                .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2,
                                  zeroValueUnits: .show(length: 1))))
        }
        .font(Theme.font(Config.smallFontSize).monospacedDigit())
        .foregroundStyle(Theme.secondary)
        .contentTransition(.identity)
        .frame(minWidth: Config.rowAgeMinWidth, alignment: .trailing)
        .fixedSize()
    }
}
