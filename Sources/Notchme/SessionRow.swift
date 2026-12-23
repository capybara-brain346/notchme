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
            row

            if selected {
                SessionDetail(session: session, store: store).fadeIn()
            }
        }
        // The border keeps its room when closed, so that nothing moves by a point.
        .padding(1)
        .background(card.fill(selected ? Theme.card : .clear))
        .overlay(card.strokeBorder(selected ? Theme.border : .clear))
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
            .padding(.horizontal, Config.rowPadding)
            .frame(height: Config.rowHeight)
            .background(RoundedRectangle(cornerRadius: Config.rowCornerRadius).fill(hovered ? Theme.hover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .motion(hovered)
        .help(name)
        .accessibilityLabel("\(name), \(session.state.label)")
    }

    /// The kind of the pending request, else what a working session does now.
    @ViewBuilder private var tail: some View {
        if let request = store.requests.first(where: { $0.event.session == session.id }) {
            badge(request.event.kind)
        } else if session.state == .working, let doing = session.nowDoing, !doing.isEmpty {
            CapWidth(maxWidth: Config.rowActivityMaxWidth) {
                Text(doing)
                    .font(Theme.mono(Config.smallFontSize))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)
        }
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
            Text(Duration.seconds(Int(max(0, context.date.timeIntervalSince(session.updatedAt))))
                .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 1)))
        }
        .font(Theme.font(Config.smallFontSize).monospacedDigit())
        .foregroundStyle(Theme.secondary)
        .frame(minWidth: Config.rowAgeMinWidth, alignment: .trailing)
        .fixedSize()
    }
}
