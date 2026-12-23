import SwiftUI
import NotchmeCore
import PostHog

/// Body of one pending request, by kind, with its footer of buttons.
struct RequestBody: View {
    let request: PendingRequest
    let session: Session
    @ObservedObject var store: Store
    @LocalState private var armed = false

    var body: some View {
        Group {
            switch request.event.kind {
            case .question: QuestionBody(request: request, session: session, store: store)
            case .plan: PlanBody(request: request, session: session, store: store)
            default: PermissionBody(request: request, session: session, store: store)
            }
        }
        // A double click on the previous request must not answer this one.
        .allowsHitTesting(armed)
        .task {
            try? await Task.sleep(nanoseconds: UInt64(Config.requestArmDelay * 1_000_000_000))
            armed = true
        }
    }
}

/// Sends the user's decision and records its kind, never the request's content or the answer text.
@MainActor
private func decide(_ request: PendingRequest, _ decision: Decision, in store: Store) {
    let choice = switch decision {
    case .allow: "allow"
    case .deny: "deny"
    case .alwaysAllow: "always_allow"
    case .answer: "answer"
    case .stop: "stop"
    case .release: "release"
    }

    PostHogSDK.shared.capture("agent_request_answered", properties: [
        "agent_source": request.event.source,
        "request_kind": request.event.kind.rawValue,
        "decision": choice,
        "seconds_waiting": Int(Date().timeIntervalSince(request.createdAt)),
    ])
    store.decide(request.id, decision)
}

private struct Heading: View {
    let text: String

    var body: some View {
        Text(text).font(Theme.font(Config.bodyFontSize, .medium)).frame(minHeight: 18)
    }
}

/// Scrollable, selectable text in a black box: a command (monospaced) or a plan.
private struct TextBox: View {
    let text: String
    let font: Font
    let maxHeight: CGFloat
    @LocalState private var overflows = false

    private var lines: Int {
        text.trimmingCharacters(in: .newlines).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            box

            // macOS hides scrollers until you scroll, so a cut text would look complete.
            if overflows {
                Text(lines > 1 ? "Scroll to see all \(lines) lines" : "Scroll to see it all")
                    .font(Theme.font(Config.smallFontSize))
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    private var box: some View {
        let shape = RoundedRectangle(cornerRadius: Config.controlCornerRadius)

        return CappedScroll(maxHeight: maxHeight) {
            Text(text)
                .font(font)
                .lineSpacing(Config.codeLineSpacing)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Config.contentInset)
                .padding(.vertical, 10 + Config.codeLineSpacing / 2)
                .onGeometryChange(for: Bool.self, of: { $0.size.height > maxHeight }) { overflows = $0 }
        }
        .background(shape.fill(Theme.background))
        .overlay(shape.strokeBorder(Theme.border))
    }
}

private struct PermissionBody: View {
    let request: PendingRequest
    let session: Session
    let store: Store

    private var question: String {
        switch request.event.tool {
        case "Bash": "Run this command?"
        case let tool?: "Allow \(tool)?"
        case nil: "Allow this request?"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Config.stackSpacing) {
            Heading(text: question)

            if let d = request.event.detail {
                TextBox(text: d, font: Theme.mono(Config.smallFontSize), maxHeight: Config.codeMaxHeight)
            }

            RequestFooter(session: session, store: store) {
                Button("Deny") { decide(request, .deny, in: store) }.buttonStyle(PanelButtonStyle(variant: .outline))
                Button("Always allow") { decide(request, .alwaysAllow, in: store) }.buttonStyle(PanelButtonStyle(variant: .outline))
                Button("Allow") { decide(request, .allow, in: store) }.buttonStyle(PanelButtonStyle(variant: .primary))
            }
        }
    }
}

private struct PlanBody: View {
    let request: PendingRequest
    let session: Session
    let store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: Config.stackSpacing) {
            Heading(text: "Approve this plan?")

            if let d = request.event.detail {
                TextBox(text: d, font: Theme.font(Config.bodyFontSize), maxHeight: Config.planMaxHeight)
            }

            RequestFooter(session: session, store: store) {
                Button("Keep planning") { decide(request, .deny, in: store) }.buttonStyle(PanelButtonStyle(variant: .outline))
                Button("Approve") { decide(request, .allow, in: store) }.buttonStyle(PanelButtonStyle(variant: .primary))
            }
        }
    }
}

private struct QuestionBody: View {
    let request: PendingRequest
    let session: Session
    let store: Store
    @LocalState private var picked: [String: [String]] = [:]
    @LocalState private var otherOn: Set<String> = []
    @LocalState private var otherText: [String: String] = [:]

    private var questions: [Question] { request.event.questions }

    /// Chosen labels, plus the free text when "Other" is on and not empty.
    private func answer(_ q: Question) -> [String] {
        let text = (otherText[q.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return (picked[q.id] ?? []) + (otherOn.contains(q.id) && !text.isEmpty ? [text] : [])
    }

    private func choose(_ q: Question, _ label: String) {
        var list = picked[q.id] ?? []

        if q.multiSelect {
            if let i = list.firstIndex(of: label) { list.remove(at: i) } else { list.append(label) }
        } else {
            list = [label]
            otherOn.remove(q.id)
        }
        picked[q.id] = list
    }

    private func toggleOther(_ q: Question) {
        if otherOn.contains(q.id) {
            otherOn.remove(q.id)
        } else {
            otherOn.insert(q.id)
            if !q.multiSelect { picked[q.id] = [] }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Config.stackSpacing) {
            ForEach(questions, id: \.id) { q in
                VStack(alignment: .leading, spacing: 2) {
                    if let h = q.header { Text(h).font(Theme.font(Config.smallFontSize, .medium)).foregroundStyle(Theme.secondary) }
                    Heading(text: q.text)
                }

                options(q)
            }

            RequestFooter(session: session, store: store) {
                Button("Submit") {
                    decide(request, .answer(Dictionary(questions.map { ($0.id, answer($0)) }, uniquingKeysWith: { $1 })), in: store)
                }
                .buttonStyle(PanelButtonStyle(variant: .primary))
                .disabled(!questions.allSatisfy { !answer($0).isEmpty })
            }
        }
    }

    private func options(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(q.options, id: \.label) { o in
                OptionRow(title: o.label, detail: o.description, on: (picked[q.id] ?? []).contains(o.label), multi: q.multiSelect) {
                    choose(q, o.label)
                }
            }

            if q.allowsOther {
                OptionRow(title: "Other", detail: "Type your own answer", on: otherOn.contains(q.id), multi: q.multiSelect) { toggleOther(q) }

                if otherOn.contains(q.id) {
                    TextField("Your answer", text: Binding(get: { otherText[q.id] ?? "" }, set: { otherText[q.id] = $0 }))
                        .textFieldStyle(.plain)
                        .font(Theme.font(Config.bodyFontSize))
                        .padding(.horizontal, Config.contentInset)
                        .frame(height: Config.textFieldHeight)
                        .background(RoundedRectangle(cornerRadius: Config.controlCornerRadius).fill(Theme.background))
                        .overlay(RoundedRectangle(cornerRadius: Config.controlCornerRadius).strokeBorder(Theme.strongBorder))
                }
            }
        }
    }
}

private struct OptionRow: View {
    let title: String
    let detail: String?
    let on: Bool
    let multi: Bool
    let action: () -> Void
    @LocalState private var hovered = false

    var body: some View {
        let card = RoundedRectangle(cornerRadius: Config.controlCornerRadius)

        Button(action: action) {
            HStack(spacing: 10) {
                mark.frame(width: Config.radioSize, height: Config.radioSize)

                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(Theme.font(Config.bodyFontSize, .medium)).frame(minHeight: 18)

                    if let d = detail {
                        Text(d).font(Theme.font(Config.smallFontSize)).foregroundStyle(Theme.secondary).frame(minHeight: 16)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Config.contentInset)
            .padding(.vertical, 9)
            .background(card.fill(on ? Theme.hover : .clear))
            .overlay(card.strokeBorder(on ? Theme.text : hovered ? Theme.radio : Theme.border))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .motion(hovered)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Radio: a thin ring, or a thick light one. Checkbox: a thin square, or a filled one with a check.
    @ViewBuilder private var mark: some View {
        if multi {
            let square = RoundedRectangle(cornerRadius: 4)

            if on {
                square.fill(Theme.text)
                    .overlay(Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.background))
            } else {
                square.strokeBorder(Theme.radio, lineWidth: 1.5)
            }
        } else if on {
            Circle().fill(Theme.background).overlay(Circle().strokeBorder(Theme.text, lineWidth: 4.5))
        } else {
            Circle().strokeBorder(Theme.radio, lineWidth: 1.5)
        }
    }
}
