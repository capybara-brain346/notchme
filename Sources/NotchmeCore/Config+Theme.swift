import Foundation

/// The theme file: a flat JSON object of overrides that the app reads while it runs.
extension Config {
    // MARK: Theme files, relative to the home directory

    public static let themeFilePath = ".config/notchme/theme.json"
    /// The app writes here what it thinks of theme.json.
    public static let themeStatusPath = ".config/notchme/theme-status.txt"
    /// The folder that Codex, Gemini CLI, Antigravity CLI, OpenCode and Pi share.
    public static let themeSkillPath = ".agents/skills/notchme-theme/SKILL.md"
    /// Claude Code does not read the shared folder: it gets a copy.
    public static let claudeThemeSkillPath = ".claude/skills/notchme-theme/SKILL.md"

    // MARK: The questions before Notchme adds the theme skill

    /// UserDefaults key of the answers: skill path below home -> yes or no. No entry: not asked.
    public static let themeSkillChoicesKey = "themeSkillChoices"

    public static let themeSkillQuestion = "Add the Notchme theme skill to your coding agents?"
    public static let themeSkillQuestionDetails = """
        The skill tells an agent how to change the look of Notchme. Notchme works without it.

        If you click No, Notchme also removes a copy that an older version added.
        """
    public static let themeSkillNoButton = "No"
    public static let themeSkillYesButton = "Yes"

    public static let themeSkillSelectTitle = "Select the agents that get the theme skill"
    public static let themeSkillSelectDetails = """
        Notchme writes one file for each box that you select.

        If you cancel or do not select a box, Notchme removes a copy that an older version added there.
        """
    public static let themeSkillCancelButton = "Cancel"
    public static let themeSkillInstallButton = "Install Selected"
    public static let themeSkillChoiceSpacing: CGFloat = 12

    public static let themeSkillWarningTitle = "Without the theme skill, it is not easy to change the look of Notchme"
    public static let themeSkillWarningDetails = """
        You still can: tell your agent to edit ~/\(themeFilePath).

        To add the skill later, choose Reinstall hooks in the menu bar item.
        """

    /// The text of one checkbox. More than one agent: they read the same file.
    public static func themeSkillChoice(agents: [String], path: String) -> String {
        "\(agents.joined(separator: ", "))\n\(agents.count > 1 ? "One shared file: " : "")~/\(path)"
    }

    public static let themePollInterval: TimeInterval = 1
    public static let themePollTolerance: TimeInterval = 0.3
    public static let themeMaxFileBytes = 64 * 1024
    public static let themeErrorNotice = "Theme not applied: see ~/\(themeStatusPath)"

    /// The cover over the hardware notch: no theme changes it.
    public static let notchColor: UInt32 = 0x000000

    // MARK: Contrast (WCAG ratio). A theme must not hide the command on an approval card.

    public static let themeTextContrast = 4.5
    public static let themeDiffContrast = 4.0                // removed and added lines
    public static let themeStateContrast = 3.0

    // MARK: Size limits of a theme. Outside them a part of the Panel clips.

    public static let countFontSizeRange: ClosedRange<CGFloat> = 8...11            // the strip is 16 high
    public static let badgeFontSizeRange: ClosedRange<CGFloat> = 9...13            // the badge is 20 high
    public static let smallFontSizeRange: ClosedRange<CGFloat> = 10...16
    public static let bodyFontSizeRange: ClosedRange<CGFloat> = 11...18
    public static let expandedCornerRadiusRange: ClosedRange<CGFloat> = 0...24
    public static let cardCornerRadiusRange: ClosedRange<CGFloat> = 0...20
    public static let rowCornerRadiusRange: ClosedRange<CGFloat> = 0...20
    public static let controlCornerRadiusRange: ClosedRange<CGFloat> = 0...16
    public static let requestBadgeCornerRadiusRange: ClosedRange<CGFloat> = 0...10
    public static let expandedWidthRange: ClosedRange<CGFloat> = 560...900
    public static let rowHeightRange: ClosedRange<CGFloat> = 32...56
    public static let rowSpacingRange: ClosedRange<CGFloat> = 4...16
    public static let stackSpacingRange: ClosedRange<CGFloat> = 4...20
    public static let springDurationRange: ClosedRange<CGFloat> = 0...0.6
}
