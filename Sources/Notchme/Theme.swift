import SwiftUI
import CoreText
import NotchmeCore

extension SessionState {
    var color: Color {
        switch self {
        case .working: Theme.blue
        case .needsYou: Theme.yellow
        case .done: Theme.green
        case .failed: Theme.red
        case .stopped: Theme.secondary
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

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

enum Theme {
    static let background = Color(hex: Config.backgroundColor)
    static let card = Color(hex: Config.cardColor)
    static let hover = Color(hex: Config.hoverColor)
    static let ghostHover = Color(hex: Config.ghostHoverColor)
    static let border = Color(hex: Config.borderColor)
    static let strongBorder = Color(hex: Config.strongBorderColor)
    static let stripBorder = Color(hex: Config.stripBorderColor)
    static let radio = Color(hex: Config.radioColor)
    static let text = Color(hex: Config.textColor)
    static let primaryHover = Color(hex: Config.primaryHoverColor)
    static let secondary = Color(hex: Config.secondaryColor)
    static let message = Color(hex: Config.messageColor)
    static let blue = Color(hex: Config.blueColor)
    static let green = Color(hex: Config.greenColor)
    static let yellow = Color(hex: Config.yellowColor)
    static let red = Color(hex: Config.redColor)
    static let dockZone = Color(hex: Config.dockZoneColor)

    /// The one spring of the Panel; none with Reduce Motion.
    static func spring(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: Config.springDuration)
    }

    // MARK: Fonts

    /// Registers the bundled fonts for this process.
    static func registerFonts(in folder: URL? = Bundle.main.resourceURL?.appendingPathComponent(Config.fontsFolder)) {
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }

        for file in files where file.pathExtension == "woff2" {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }

    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name = switch weight {
        case .medium: Config.fontMedium
        case .semibold: Config.fontSemiBold
        default: Config.fontRegular
        }

        return bundled(name, size) ?? .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat) -> Font {
        bundled(Config.monoFontRegular, size) ?? .system(size: size, design: .monospaced)
    }

    /// nil without the font files (`swift run` has no app bundle).
    private static func bundled(_ name: String, _ size: CGFloat) -> Font? {
        NSFont(name: name, size: size) == nil ? nil : .custom(name, fixedSize: size)
    }
}

/// The spring on `value` changes.
private struct Motion<V: Equatable>: ViewModifier {
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(Theme.spring(reduceMotion), value: value)
    }
}

/// Fades in and out; a part that leaves takes no click.
struct Fade: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .allowsHitTesting(phase != .didDisappear)
    }
}

extension View {
    func motion<V: Equatable>(_ value: V) -> some View { modifier(Motion(value: value)) }
}

/// Content at its own height up to `maxHeight`, then it scrolls. One copy of the content, so its state survives.
struct CappedScroll<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        CapHeight(maxHeight: maxHeight) {
            ScrollView { content }.scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// A ScrollView asked for its ideal height answers with the content height; cap that.
private struct CapHeight: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: ideal.width, height: min(ideal.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// At most `maxWidth`. Unlike `.frame(maxWidth:)` it does not grow past the width of its content.
struct CapWidth: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(ProposedViewSize(width: min(proposal.width ?? maxWidth, maxWidth), height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
