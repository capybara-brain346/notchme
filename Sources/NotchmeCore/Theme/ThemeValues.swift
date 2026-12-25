import Foundation

/// The look of the Panel: the Config defaults, with the overrides of theme.json.
public struct ThemeValues: Equatable, Sendable {
    public var backgroundColor = Config.backgroundColor
    public var cardColor = Config.cardColor
    public var hoverColor = Config.hoverColor
    public var ghostHoverColor = Config.ghostHoverColor
    public var borderColor = Config.borderColor
    public var strongBorderColor = Config.strongBorderColor
    public var stripBorderColor = Config.stripBorderColor
    public var radioColor = Config.radioColor
    public var textColor = Config.textColor
    public var primaryHoverColor = Config.primaryHoverColor
    public var secondaryColor = Config.secondaryColor
    public var messageColor = Config.messageColor
    public var blueColor = Config.blueColor
    public var greenColor = Config.greenColor
    public var yellowColor = Config.yellowColor
    public var redColor = Config.redColor

    /// Installed font families; nil is the bundled Geist.
    public var font: String?
    public var monoFont: String?

    public var countFontSize = Config.countFontSize
    public var badgeFontSize = Config.badgeFontSize
    public var smallFontSize = Config.smallFontSize
    public var bodyFontSize = Config.bodyFontSize
    public var expandedCornerRadius = Config.expandedCornerRadius
    public var cardCornerRadius = Config.cardCornerRadius
    public var rowCornerRadius = Config.rowCornerRadius
    public var controlCornerRadius = Config.controlCornerRadius
    public var requestBadgeCornerRadius = Config.requestBadgeCornerRadius
    public var expandedWidth = Config.expandedWidth
    public var rowHeight = Config.rowHeight
    public var rowSpacing = Config.rowSpacing
    public var stackSpacing = Config.stackSpacing
    public var springDuration = CGFloat(Config.springDuration)

    public init() {}

    /// White text reads better than black text on the background.
    public var isDark: Bool { Self.contrast(backgroundColor, 0xFFFFFF) >= Self.contrast(backgroundColor, 0x000000) }

    /// WCAG contrast ratio of two 0xRRGGBB colors: 1 to 21.
    public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (x, y) = (luminance(a), luminance(b))

        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private static func luminance(_ color: UInt32) -> Double {
        let linear = [16, 8, 0].map { shift in
            let c = Double(color >> shift & 0xFF) / 255

            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }

        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
