import Foundation

/// The Claude Code skill that tells an agent how to write theme.json. Made from the key table, so they cannot disagree.
public enum ThemeSkill {
    public static var text: String {
        let defaults = ThemeValues()

        let rows = ThemeKey.all.map { key in
            let (value, limit) = switch key.field {
            case .color(let path): (String(format: "\"#%06X\"", defaults[keyPath: path]), "\"#RRGGBB\"")
            case .font(_, let bundled): ("\(bundled) (built in)", "installed font family name")
            case .size(let path, let range):
                (ThemeParser.text(defaults[keyPath: path]),
                 "number, \(ThemeParser.text(range.lowerBound)) to \(ThemeParser.text(range.upperBound))")
            }

            return "| `\(key.name)` | \(key.styles) | \(value) | \(limit) |"
        }

        let rules = ThemeParser.contrastRules.map { rule in
            "- \(rule.colors.joined(separator: ", ")) on \(rule.on.joined(separator: ", ")): at least \(ThemeParser.text(rule.ratio))"
        }

        return """
        ---
        name: notchme-theme
        description: >-
          Change the look of Notchme, the agent panel at the MacBook notch: theme, colors, fonts, sizes, corners or
          design. Use when the user asks to change how Notchme or "the notch" looks, for example "make my Notchme
          look like Gruvbox".
        ---

        \(Config.fileMarker)

        # Restyle Notchme

        Edit `~/\(Config.themeFilePath)`. Make the folder and the file if they are not there.
        Notchme reads it each second and redraws at once. No restart.

        ## The file

        - One flat JSON object. Write only the keys that differ from the default.
        - Keep the keys that are already in the file, unless the user asks you to change them.
        - One unknown key or bad value rejects the whole file. The last good theme stays.

        ```json
        {"backgroundColor": "#1D2021", "textColor": "#EBDBB2", "bodyFontSize": 14}
        ```

        ## Keys

        | Key | Styles | Default | Value |
        | --- | --- | --- | --- |
        \(rows.joined(separator: "\n"))

        A font must be installed on this Mac and draw all printable ASCII characters, each one different.
        Symbol fonts and fonts with only capital letters are rejected.

        ## Contrast

        The user must be able to read a command before they allow it. These WCAG contrast ratios are necessary:

        \(rules.joined(separator: "\n"))

        For a light theme, set all 16 colors: the defaults are for a dark one.

        ## Check

        1. Wait 2 seconds after you save.
        2. Read `~/\(Config.themeStatusPath)`. It says `OK`, or one error on each line. Correct the errors and check again.
        3. If `pgrep -x Notchme` prints nothing, the app does not run: the status is old. Tell the user to open Notchme.

        ## Reset

        Delete `~/\(Config.themeFilePath)`. The default look comes back.

        ## Limits

        A theme changes the style only. It cannot move, add or remove parts, or change the layout.
        The black cover over the hardware notch stays black.

        """
    }
}
