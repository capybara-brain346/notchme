import SwiftUI
import NotchmeCore

/// State icon, drawn on a 24 x 24 grid.
struct StatusBadge: View {
    let state: SessionState
    let size: CGFloat

    private var scale: CGFloat { size / 24 }

    /// Small icons need a heavier line.
    private var line: CGFloat { size < 13 ? 3 : 2.4 }

    var body: some View {
        ZStack {
            switch state {
            case .needsYou:
                circle(11.5).fill(state.color)
                stroke(Theme.background, 3) { $0.addLines([CGPoint(x: 12, y: 6.4), CGPoint(x: 12, y: 12.8)]) }
                path { $0.addEllipse(in: CGRect(x: 10.2, y: 15.5, width: 3.6, height: 3.6)) }.fill(Theme.background)

            case .working:
                Spinner(size: size, lineWidth: line * scale, color: state.color)
                    .allowsHitTesting(false)

            case .done:
                ring
                stroke(state.color, line) { $0.addLines([CGPoint(x: 8, y: 12.4), CGPoint(x: 10.8, y: 15.2), CGPoint(x: 16, y: 9.6)]) }

            case .failed:
                ring
                stroke(state.color, line) {
                    $0.addLines([CGPoint(x: 9, y: 9), CGPoint(x: 15, y: 15)])
                    $0.addLines([CGPoint(x: 15, y: 9), CGPoint(x: 9, y: 15)])
                }

            case .stopped:
                ring
                path { $0.addRoundedRect(in: CGRect(x: 8.6, y: 8.6, width: 6.8, height: 6.8), cornerSize: CGSize(width: 1, height: 1)) }
                    .fill(state.color)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.label)
    }

    private var ring: some View {
        circle(9.8).stroke(state.color, lineWidth: line * scale)
    }

    private func path(_ draw: (inout Path) -> Void) -> Path {
        Path(draw).applying(CGAffineTransform(scaleX: scale, y: scale))
    }

    private func circle(_ radius: CGFloat) -> Path {
        path { $0.addEllipse(in: CGRect(x: 12 - radius, y: 12 - radius, width: 2 * radius, height: 2 * radius)) }
    }

    private func stroke(_ color: Color, _ width: CGFloat, _ draw: (inout Path) -> Void) -> some View {
        path(draw).stroke(color, style: StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round))
    }
}

/// The agent's mark, from the SVG in Config.
struct AgentIcon: View {
    let source: String
    let size: CGFloat

    @MainActor private static var cache: [String: NSImage] = [:]

    private var image: NSImage? {
        if let cached = Self.cache[source] { return cached }
        guard let svg = Config.agent(source)?.icon, let image = NSImage(data: Data(svg.utf8)) else { return nil }

        Self.cache[source] = image
        return image
    }

    var body: some View {
        let tinted = Config.agent(source)?.tinted == true

        Group {
            if let image {
                Image(nsImage: image).renderingMode(tinted ? .template : .original).resizable().foregroundStyle(Theme.text)
            } else {
                Image(systemName: "terminal").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
