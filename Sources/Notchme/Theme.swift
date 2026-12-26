import SwiftUI
import CoreText
import Observation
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

/// The theme that is on the screen. Observable by hand: a view that reads it in its body redraws on a change.
/// Written on the main thread only.
final class LiveTheme: Observable, @unchecked Sendable {
    static let shared = LiveTheme()

    private let registrar = ObservationRegistrar()
    private var stored = ThemeValues()

    var values: ThemeValues {
        get {
            registrar.access(self, keyPath: \.values)
            return stored
        }
        set { registrar.withMutation(of: self, keyPath: \.values) { stored = newValue } }
    }
}

/// The look of the Panel. A value read outside a view body (a Shape, a CALayer) does not track: pass it as an input.
enum Theme {
    private static var values: ThemeValues { LiveTheme.shared.values }

    // MARK: Colors

    static var background: Color { Color(hex: values.backgroundColor) }
    static var card: Color { Color(hex: values.cardColor) }
    static var hover: Color { Color(hex: values.hoverColor) }
    static var ghostHover: Color { Color(hex: values.ghostHoverColor) }
    static var border: Color { Color(hex: values.borderColor) }
    static var strongBorder: Color { Color(hex: values.strongBorderColor) }
    static var stripBorder: Color { Color(hex: values.stripBorderColor) }
    static var radio: Color { Color(hex: values.radioColor) }
    static var text: Color { Color(hex: values.textColor) }
    static var primaryHover: Color { Color(hex: values.primaryHoverColor) }
    static var secondary: Color { Color(hex: values.secondaryColor) }
    static var message: Color { Color(hex: values.messageColor) }
    static var blue: Color { Color(hex: values.blueColor) }
    static var green: Color { Color(hex: values.greenColor) }
    static var yellow: Color { Color(hex: values.yellowColor) }
    static var red: Color { Color(hex: values.redColor) }
    static let notch = Color(hex: Config.notchColor)          // the cover over the hardware notch
    static let dockZone = Color(hex: Config.dockZoneColor)

    static var colorScheme: ColorScheme { values.isDark ? .dark : .light }

    // MARK: Sizes

    static var countFontSize: CGFloat { values.countFontSize }
    static var badgeFontSize: CGFloat { values.badgeFontSize }
    static var smallFontSize: CGFloat { values.smallFontSize }
    static var bodyFontSize: CGFloat { values.bodyFontSize }
    static var expandedCornerRadius: CGFloat { values.expandedCornerRadius }
    static var cardCornerRadius: CGFloat { values.cardCornerRadius }
    static var rowCornerRadius: CGFloat { values.rowCornerRadius }
    static var controlCornerRadius: CGFloat { values.controlCornerRadius }
    static var requestBadgeCornerRadius: CGFloat { values.requestBadgeCornerRadius }
    static var expandedWidth: CGFloat { values.expandedWidth }
    static var rowHeight: CGFloat { values.rowHeight }
    static var rowSpacing: CGFloat { values.rowSpacing }
    static var stackSpacing: CGFloat { values.stackSpacing }
    static var springDuration: TimeInterval { values.springDuration }

    /// The one spring of the Panel; none with Reduce Motion.
    static func spring(_ reduceMotion: Bool) -> Animation? {
        reduceMotion || springDuration == 0 ? nil : .snappy(duration: springDuration)
    }

    // MARK: Fonts

    /// Registers the bundled fonts for this process.
    static func registerFonts() {
        let folder = Bundle.main.resourceURL?.appendingPathComponent(Config.fontsFolder)
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }

        for file in files where file.pathExtension == "woff2" {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }

    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let (name, custom): (String, NSFont.Weight) = switch weight {
        case .medium: (Config.fontMedium, .medium)
        case .semibold: (Config.fontSemiBold, .semibold)
        default: (Config.fontRegular, .regular)
        }

        if let family = values.font, let font = familyFont(family, size, custom) { return Font(font as CTFont) }

        return bundled(name, size) ?? .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat) -> Font {
        if let family = values.monoFont, let font = familyFont(family, size, .regular) { return Font(font as CTFont) }

        return bundled(Config.monoFontRegular, size) ?? .system(size: size, design: .monospaced)
    }

    /// An installed text font that can show a command: it draws each printable ASCII character, each one different, and it is
    /// not a symbol font (Symbol, Webdings), which would show a command as pictures.
    static func isUsable(_ family: String) -> Bool {
        guard NSFontManager.shared.availableFontFamilies.contains(family),
              let font = familyFont(family, Config.bodyFontSize, .regular).map({ $0 as CTFont }) else { return false }

        let style = CTFontGetSymbolicTraits(font).rawValue & CTFontSymbolicTraits.classMaskTrait.rawValue
        guard style != CTFontStylisticClass.classSymbolic.rawValue else { return false }

        var characters = Array(UInt16(32)...126)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        guard CTFontGetGlyphsForCharacters(font, &characters, &glyphs, characters.count) else { return false }

        // A font can have a glyph that draws nothing. Only the space may.
        var bounds = [CGRect](repeating: .zero, count: glyphs.count)
        CTFontGetBoundingRectsForGlyphs(font, .horizontal, glyphs, &bounds, glyphs.count)

        guard !bounds.dropFirst().contains(where: \.isEmpty) else { return false }

        // Phosphate draws "d" as "D": `git branch -d` and `-D` would look the same on an approval card.
        let paths = glyphs.dropFirst().compactMap { CTFontCreatePathForGlyph(font, $0, nil) }

        return !paths.indices.contains { paths[..<$0].contains(paths[$0]) }
    }

    private static func familyFont(_ family: String, _ size: CGFloat, _ weight: NSFont.Weight) -> NSFont? {
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family, .traits: [NSFontDescriptor.TraitKey.weight: weight]])

        return NSFont(descriptor: descriptor, size: size)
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
