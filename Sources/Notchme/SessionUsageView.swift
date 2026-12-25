import SwiftUI
import NotchmeCore

/// Tokens and cost of one session, at the bottom of its open card.
struct SessionUsageView: View {
    let session: String
    @ObservedObject private var usage = UsageModel.shared

    var body: some View {
        if let parts = usage.snapshot.sessions[session]?.parts, !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(Theme.font(Config.smallFontSize))
                .foregroundStyle(Theme.secondary)
        }
    }
}
