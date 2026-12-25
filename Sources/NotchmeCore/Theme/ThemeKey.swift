import Foundation

/// One key of theme.json. The parser and the skill both read this table.
struct ThemeKey {
    enum Field {
        case color(WritableKeyPath<ThemeValues, UInt32>)
        case font(WritableKeyPath<ThemeValues, String?>, bundled: String)
        case size(WritableKeyPath<ThemeValues, CGFloat>, ClosedRange<CGFloat>)
    }

    let name: String
    let field: Field
    let styles: String           // what it changes, for the skill

    init(_ name: String, _ field: Field, _ styles: String) {
        (self.name, self.field, self.styles) = (name, field, styles)
    }

    static var all: [ThemeKey] {
        [
            ThemeKey("backgroundColor", .color(\.backgroundColor), "open panel, strip, code box, text field"),
            ThemeKey("cardColor", .color(\.cardColor), "open session card; label of the primary button"),
            ThemeKey("hoverColor", .color(\.hoverColor), "hovered row, chosen option"),
            ThemeKey("ghostHoverColor", .color(\.ghostHoverColor), "hovered outline and icon button"),
            ThemeKey("borderColor", .color(\.borderColor), "card, code box and option borders"),
            ThemeKey("strongBorderColor", .color(\.strongBorderColor), "button, badge and text field borders"),
            ThemeKey("stripBorderColor", .color(\.stripBorderColor), "border of the strip"),
            ThemeKey("radioColor", .color(\.radioColor), "unchosen radio and checkbox, hovered option border"),
            ThemeKey("textColor", .color(\.textColor), "main text, primary button, OpenAI and OpenCode icons"),
            ThemeKey("primaryHoverColor", .color(\.primaryHoverColor), "hovered primary button"),
            ThemeKey("secondaryColor", .color(\.secondaryColor), "secondary text, icons of row buttons"),
            ThemeKey("messageColor", .color(\.messageColor), "messages of the agent"),
            ThemeKey("blueColor", .color(\.blueColor), "working"),
            ThemeKey("greenColor", .color(\.greenColor), "done, added lines"),
            ThemeKey("yellowColor", .color(\.yellowColor), "needs you, usage warning"),
            ThemeKey("redColor", .color(\.redColor), "failed, removed lines, Kill"),
            ThemeKey("font", .font(\.font, bundled: "Geist"), "all text except commands"),
            ThemeKey("monoFont", .font(\.monoFont, bundled: "Geist Mono"), "commands, diffs, current activity"),
            ThemeKey("countFontSize", .size(\.countFontSize, Config.countFontSizeRange), "counts in the strip"),
            ThemeKey("badgeFontSize", .size(\.badgeFontSize, Config.badgeFontSizeRange), "request badge of a row"),
            ThemeKey("smallFontSize", .size(\.smallFontSize, Config.smallFontSizeRange), "commands, notes, ages"),
            ThemeKey("bodyFontSize", .size(\.bodyFontSize, Config.bodyFontSizeRange), "names, headings, buttons"),
            ThemeKey("expandedCornerRadius", .size(\.expandedCornerRadius, Config.expandedCornerRadiusRange), "corners of the open panel"),
            ThemeKey("cardCornerRadius", .size(\.cardCornerRadius, Config.cardCornerRadiusRange), "corners of the open card"),
            ThemeKey("rowCornerRadius", .size(\.rowCornerRadius, Config.rowCornerRadiusRange), "corners of the row highlight"),
            ThemeKey("controlCornerRadius", .size(\.controlCornerRadius, Config.controlCornerRadiusRange), "buttons, code box, options"),
            ThemeKey("requestBadgeCornerRadius", .size(\.requestBadgeCornerRadius, Config.requestBadgeCornerRadiusRange), "request badge"),
            ThemeKey("expandedWidth", .size(\.expandedWidth, Config.expandedWidthRange), "width of the open panel"),
            ThemeKey("rowHeight", .size(\.rowHeight, Config.rowHeightRange), "height of a session row"),
            ThemeKey("rowSpacing", .size(\.rowSpacing, Config.rowSpacingRange), "space between the parts of a row"),
            ThemeKey("stackSpacing", .size(\.stackSpacing, Config.stackSpacingRange), "space between the blocks of a card"),
            ThemeKey("springDuration", .size(\.springDuration, Config.springDurationRange), "animation, in seconds; 0 is none"),
        ]
    }
}
