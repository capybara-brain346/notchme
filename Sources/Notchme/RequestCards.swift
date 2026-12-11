import SwiftUI
import NotchmeCore

/// One pending request: header (agent, "1 of N", Jump) + a body by kind.
struct RequestCard: View {
    let request: PendingRequest
    let position: Int
    let total: Int
    @ObservedObject var store: Store

    private var event: Event { request.event }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Config.agent(event.source)?.name ?? event.source).font(.headline)
                Text(folderName(event.cwd)).foregroundStyle(.secondary)
                Spacer()
                if total > 1 { Text("\(position) of \(total)").font(.caption).foregroundStyle(.secondary) }
                Button("Jump") { Jump.run(process: event.process, cwd: event.cwd, session: event.session, store: store) }
                    .controlSize(.small)
            }

            if request.displayOnly {
                displayOnly
            } else {
                switch event.kind {
                case .question: QuestionBody(request: request, store: store)
                case .plan: PlanBody(request: request, store: store)
                default: PermissionBody(request: request, store: store)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.18)))
    }

    /// The agent cannot take an answer from us (event.canAnswer == false).
    private var displayOnly: some View {
        VStack(alignment: .leading, spacing: 8) {
            if event.kind == .question {
                ForEach(event.questions, id: \.id) { Text($0.text) }
            } else if let d = event.detail {
                CodeText(text: d, maxHeight: 120)
            }
            HStack {
                Text("Answer in terminal").foregroundStyle(.secondary)
                Spacer()
                Button("Dismiss") { store.dismiss(request.id) }.controlSize(.small)
            }
        }
    }
}

/// Monospaced, scrollable, selectable text (full commands, plan text).
struct CodeText: View {
    let text: String
    var maxHeight: CGFloat = 160

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 12, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        }
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.4)))
    }
}

private struct PermissionBody: View {
    let request: PendingRequest
    @ObservedObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(request.event.tool ?? "Permission request").font(.subheadline.bold())
            if let d = request.event.detail { CodeText(text: d) }
            if let cwd = request.event.cwd { Text(cwd).font(.caption).foregroundStyle(.secondary).lineLimit(1) }

            HStack {
                Button("Allow") { store.decide(request.id, .allow) }.tint(.green)
                Button("Deny") { store.decide(request.id, .deny) }.tint(.red)
                Button("Always allow") { store.decide(request.id, .alwaysAllow) }
            }
        }
    }
}

private struct PlanBody: View {
    let request: PendingRequest
    @ObservedObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Plan").font(.subheadline.bold())
            if let d = request.event.detail { CodeText(text: d, maxHeight: 260) }

            HStack {
                Button("Approve") { store.decide(request.id, .allow) }.tint(.green)
                Button("Keep planning") { store.decide(request.id, .deny) }
            }
        }
    }
}

private struct QuestionBody: View {
    let request: PendingRequest
    @ObservedObject var store: Store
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
        VStack(alignment: .leading, spacing: 10) {
            ForEach(questions, id: \.id) { q in
                VStack(alignment: .leading, spacing: 4) {
                    if let h = q.header { Text(h).font(.caption.bold()).foregroundStyle(.secondary) }
                    Text(q.text).font(.subheadline.bold())

                    ForEach(q.options, id: \.label) { o in
                        OptionRow(title: o.label, detail: o.description, on: (picked[q.id] ?? []).contains(o.label), multi: q.multiSelect) {
                            choose(q, o.label)
                        }
                    }
                    if q.allowsOther {
                        OptionRow(title: "Other", detail: nil, on: otherOn.contains(q.id), multi: q.multiSelect) { toggleOther(q) }
                        if otherOn.contains(q.id) {
                            TextField("Your answer", text: Binding(get: { otherText[q.id] ?? "" }, set: { otherText[q.id] = $0 }))
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }
            }

            Button("Submit") {
                store.decide(request.id, .answer(Dictionary(questions.map { ($0.id, answer($0)) }, uniquingKeysWith: { $1 })))
            }
            .disabled(!questions.allSatisfy { !answer($0).isEmpty })
        }
    }
}

private struct OptionRow: View {
    let title: String
    let detail: String?
    let on: Bool
    let multi: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: on ? (multi ? "checkmark.square.fill" : "largecircle.fill.circle") : (multi ? "square" : "circle"))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                    if let d = detail { Text(d).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
