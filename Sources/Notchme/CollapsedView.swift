import SwiftUI
import NotchmeCore

extension SessionState {
    var color: Color {
        switch self {
        case .working: .blue
        case .needsYou: .orange
        case .done: .green
        case .failed: .red
        case .stopped: .gray
        }
    }

    var label: String {
        switch self {
        case .working: "working"
        case .needsYou: "needs you"
        case .done: "done"
        case .failed: "failed"
        case .stopped: "stopped"
        }
    }
}

/// Notch-sized black shape: done-count badge left of the notch, one dot per session right of it. No motion except the done pulse.
struct CollapsedView: View {
    @ObservedObject var store: Store
    let geometry: NotchGeometry
    @LocalState private var pulse = false

    private var sessions: [Session] { store.sessions.values.sorted { $0.id < $1.id } }

    var body: some View {
        HStack(spacing: 0) {
            badge.frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 8)
            Color.clear.frame(width: geometry.notchWidth ?? 12)
            dots.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 8)
        }
        .frame(width: geometry.collapsedSize.width, height: geometry.collapsedSize.height)
        .onChange(of: store.lastDoneAt) { _, _ in
            pulse = true
            DispatchQueue.main.async { withAnimation(.easeOut(duration: Config.donePulseDuration)) { pulse = false } }
        }
    }

    @ViewBuilder private var badge: some View {
        if store.doneBadge > 0 {
            Text("\(store.doneBadge)")
                .font(.system(size: 11, weight: .bold))
                .padding(.horizontal, 6)
                .background(Capsule().fill(Color.green))
                .foregroundStyle(.black)
                .scaleEffect(pulse ? 1.6 : 1)
        }
    }

    private var dots: some View {
        HStack(spacing: 4) {
            ForEach(sessions.prefix(Config.maxDots)) { s in
                Circle().fill(s.state.color).frame(width: 8, height: 8)
            }
            if sessions.count > Config.maxDots {
                Text("+\(sessions.count - Config.maxDots)").font(.system(size: 9)).foregroundStyle(.secondary)
            }
        }
    }
}
