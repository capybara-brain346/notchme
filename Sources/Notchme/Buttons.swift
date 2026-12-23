import SwiftUI
import NotchmeCore

/// Button of the Panel.
struct PanelButtonStyle: ButtonStyle {
    enum Variant { case primary, outline, icon }

    let variant: Variant
    var tint = Theme.text            // label color of an outline or a hovered icon button

    func makeBody(configuration: Configuration) -> some View {
        Look(configuration: configuration, style: self)
    }

    private struct Look: View {
        let configuration: Configuration
        let style: PanelButtonStyle
        @Environment(\.isEnabled) private var isEnabled
        @LocalState private var hovered = false

        /// A button can turn disabled under the pointer.
        private var lit: Bool { hovered && isEnabled }

        private var foreground: Color {
            switch style.variant {
            case .primary: Theme.card
            case .outline: style.tint
            case .icon: lit || style.tint != Theme.text ? style.tint : Theme.secondary
            }
        }

        private var fill: Color {
            switch style.variant {
            case .primary: lit ? Theme.primaryHover : Theme.text
            case .outline, .icon: lit ? Theme.ghostHover : .clear
            }
        }

        private var stroke: Color { style.variant == .outline ? Theme.strongBorder : .clear }

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: Config.controlCornerRadius)
            let icon = style.variant == .icon

            configuration.label
                .font(Theme.font(Config.bodyFontSize, .medium))
                .lineLimit(1)
                .foregroundStyle(foreground)
                .padding(.horizontal, icon ? 0 : Config.contentInset)
                .frame(width: icon ? Config.rowActionSize : nil, height: icon ? Config.rowActionSize : Config.buttonHeight)
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(stroke))
                .contentShape(shape)
                .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.7 : 1)
                .onHover { hovered = $0 }
                .motion(lit)
        }
    }
}

/// Icon buttons at the end of a row, in three fixed columns: Stop or Kill, Jump, Clear.
/// The columns never move: after Clear the next row is under the pointer, and a double click must not press its Stop.
struct RowActions: View {
    let session: Session
    let name: String
    let store: Store

    var body: some View {
        HStack(spacing: 0) {
            // The Kill button appears with time, so re-evaluate once a second.
            TimelineView(.periodic(from: .now, by: 1)) { _ in stopOrKill }
                .frame(width: Config.rowActionSize, height: Config.rowActionSize)

            button("Jump to \(name)", "arrow.up.right.square") {
                Jump.run(session, store: store)
            }

            button("Clear \(name)", "xmark") {
                store.remove(session.id)
            }
        }
    }

    /// Empty for a session that does not run.
    @ViewBuilder private var stopOrKill: some View {
        if session.process.pid != nil, store.offersKill(session.id) {
            button("Kill \(name)", "xmark.octagon", tint: Theme.red) { Killer.confirmAndKill(session, store: store) }
        } else if session.isRunning {
            button("Stop \(name)", "stop.circle") {
                store.stop(session.id)
            }
            .disabled(session.stopRequestedAt != nil)
        }
    }

    private func button(_ label: String, _ symbol: String, tint: Color = Theme.text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: Config.rowActionIconSize, weight: .medium))
        }
        .buttonStyle(PanelButtonStyle(variant: .icon, tint: tint))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Answer buttons of a request, on the right. A passive request has Jump instead: only the terminal can answer it.
struct RequestFooter<Answers: View>: View {
    let request: PendingRequest
    let store: Store
    @ViewBuilder let answers: Answers

    var body: some View {
        HStack(spacing: Config.buttonSpacing) {
            if request.event.canAnswer {
                answers
            } else {
                Text("Answer in the terminal").font(Theme.font(Config.smallFontSize)).foregroundStyle(Theme.secondary)

                Spacer(minLength: 0)

                Button("Jump") {
                    if let session = store.sessions[request.event.session] { Jump.run(session, store: store) }
                }
                .buttonStyle(PanelButtonStyle(variant: .primary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, 2)
    }
}
