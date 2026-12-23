import SwiftUI
import NotchmeCore
import PostHog

/// Button of the Panel.
struct PanelButtonStyle: ButtonStyle {
    enum Variant { case primary, outline, ghost }

    let variant: Variant
    var tint = Theme.text            // label color of an outline or a hovered ghost button
    var width: CGFloat?

    func makeBody(configuration: Configuration) -> some View {
        Look(configuration: configuration, style: self)
    }

    private struct Look: View {
        let configuration: Configuration
        let style: PanelButtonStyle
        @Environment(\.isEnabled) private var isEnabled
        @LocalState private var hovered = false

        private var foreground: Color {
            switch style.variant {
            case .primary: Theme.card
            case .outline: style.tint
            case .ghost: hovered || style.tint != Theme.text ? style.tint : Theme.secondary
            }
        }

        private var fill: Color {
            switch style.variant {
            case .primary: hovered ? Theme.primaryHover : Theme.text
            case .outline, .ghost: hovered ? Theme.ghostHover : .clear
            }
        }

        private var stroke: Color { style.variant == .outline ? Theme.strongBorder : .clear }

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: Config.controlCornerRadius)

            configuration.label
                .font(Theme.font(Config.bodyFontSize, .medium))
                .lineLimit(1)
                .foregroundStyle(foreground)
                .padding(.horizontal, style.variant == .ghost ? 8 : Config.contentInset)
                .frame(width: style.width, height: Config.buttonHeight)
                .background(shape.fill(fill))
                .overlay(shape.strokeBorder(stroke))
                .contentShape(shape)
                .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.7 : 1)
                .onHover { hovered = $0 && isEnabled }
                .motion(hovered)
        }
    }
}

/// Jump, then Stop or Clear, then Kill. Outline buttons for a session with no request, ghost buttons in a request footer.
struct SessionButtons: View {
    let session: Session
    let store: Store
    let ghost: Bool

    private var running: Bool { session.state == .working || session.state == .needsYou }

    var body: some View {
        // The Kill button appears with time, so re-evaluate once a second.
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack(spacing: ghost ? 0 : Config.buttonSpacing) {
                button("Jump", "arrow.up.right.square") {
                    track("session_jumped")
                    Jump.run(process: session.process, cwd: session.cwd, session: session.id, store: store)
                }

                if running {
                    button("Stop", "stop.circle") {
                        track("session_stop_requested")
                        store.stop(session.id)
                    }
                } else {
                    button("Clear", "xmark") {
                        track("session_cleared")
                        store.remove(session.id)
                    }
                }

                if session.process.pid != nil, store.offersKill(session.id) {
                    button("Kill", "xmark.octagon", tint: Theme.red) { Killer.confirmAndKill(session, store: store) }
                }
            }
        }
    }

    /// Call before the action: Jump and Stop remove the pending request.
    @MainActor
    private func track(_ event: String) {
        PostHogSDK.shared.capture(event, properties: [
            "agent_source": session.source,
            "session_state": session.state.rawValue,
            "had_pending_request": store.requests.contains { $0.event.session == session.id },
        ])
    }

    private func button(_ label: String, _ symbol: String, tint: Color = Theme.text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: ghost ? 6 : 7) {
                Image(systemName: symbol).font(.system(size: Config.buttonIconSize, weight: .medium))
                Text(label)
            }
        }
        .buttonStyle(PanelButtonStyle(variant: ghost ? .ghost : .outline, tint: tint, width: ghost ? nil : Config.soloButtonWidth))
    }
}

/// Session buttons on the left, answer buttons on the right; two rows when one is too narrow.
struct RequestFooter<Answers: View>: View {
    let session: Session
    let store: Store
    @ViewBuilder let answers: Answers

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                tools
                Spacer(minLength: Config.buttonSpacing)
                HStack(spacing: Config.buttonSpacing) { answers }
            }

            VStack(alignment: .trailing, spacing: Config.buttonSpacing) {
                tools.frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Config.buttonSpacing) { answers }
            }
        }
        .padding(.top, 2)
    }

    /// The first icon lines up with the text above, not the hover box.
    private var tools: some View {
        SessionButtons(session: session, store: store, ghost: true).padding(.leading, -8)
    }
}
