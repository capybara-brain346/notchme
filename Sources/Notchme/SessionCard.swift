import SwiftUI
import NotchmeCore

/// One session in the fleet list.
struct SessionCard: View {
    let session: Session
    @ObservedObject var store: Store

    private var running: Bool { session.state == .working || session.state == .needsYou }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(Config.agent(session.source)?.name ?? session.source).font(.headline)
                Text(folderName(session.cwd)).foregroundStyle(.secondary)
                Spacer()
                Text(session.state.label)
                    .font(.caption.bold())
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Capsule().fill(session.state.color.opacity(0.3)))
                    .foregroundStyle(session.state.color)
            }

            if let doing = session.nowDoing, !doing.isEmpty {
                Text(doing).font(.caption.monospaced()).lineLimit(1).foregroundStyle(.secondary)
            }
            if let t = session.tasks {
                Text("\(t.done) / \(t.total) tasks").font(.caption).foregroundStyle(.secondary)
            }
            if let r = session.result, !r.isEmpty {
                Text(r).font(.caption).lineLimit(2)
            }

            // The Kill button appears with time, so re-evaluate once a second.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                HStack {
                    Button("Jump") { Jump.run(process: session.process, cwd: session.cwd, session: session.id, store: store) }
                    if running { Button("Stop") { store.stop(session.id) } }
                    if session.process.pid != nil, store.offersKill(session.id) {
                        Button("Kill") { Killer.confirmAndKill(session, store: store) }.tint(.red)
                    }
                    if !running { Button("Clear") { store.remove(session.id) } }
                }
                .controlSize(.small)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
    }
}

func folderName(_ cwd: String?) -> String {
    cwd.map { ($0 as NSString).lastPathComponent } ?? ""
}
