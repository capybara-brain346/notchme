import Foundation

/// Why a theme.json is not applied: one line for each problem, with the key.
public struct ThemeError: Error, Equatable {
    public let lines: [String]
}

/// All or nothing: one bad value rejects the whole file.
public enum ThemeParser {
    /// `usableFont` says whether a font family can show a command: only the app can ask the system.
    public static func parse(_ data: Data, usableFont: (String) -> Bool) -> Result<ThemeValues, ThemeError> {
        func failure(_ lines: [String]) -> Result<ThemeValues, ThemeError> { .failure(ThemeError(lines: lines)) }

        guard data.count <= Config.themeMaxFileBytes else {
            return failure(["theme.json: larger than \(Config.themeMaxFileBytes / 1024) KB"])
        }

        guard case .object(let object) = try? JSONDecoder().decode(JSON.self, from: data) else {
            return failure(["theme.json: not a JSON object"])
        }

        var values = ThemeValues()
        var errors: [String] = []
        let keys = Dictionary(uniqueKeysWithValues: ThemeKey.all.map { ($0.name, $0.field) })

        for (name, raw) in object.sorted(by: { $0.key < $1.key }) {
            // A key is text from the file: it must not add lines to the status file.
            let label = visibleText(name).replacingOccurrences(of: "\n", with: " ")

            switch (keys[name], raw) {
            case (nil, _):
                errors.append("\(label): unknown key")

            case (.color(let path), .string(let text)):
                if let color = color(text) {
                    values[keyPath: path] = color
                } else {
                    errors.append("\(label): needs a color as \"#RRGGBB\"")
                }

            case (.color, _):
                errors.append("\(label): needs a color as \"#RRGGBB\"")

            case (.font(let path, _), .string(let family)):
                if usableFont(family) {
                    values[keyPath: path] = family
                } else {
                    errors.append("\(label): not an installed text font family")
                }

            case (.font, _):
                errors.append("\(label): needs a font family name")

            case (.size(let path, let range), .number(let number)) where range.contains(CGFloat(number)):
                values[keyPath: path] = CGFloat(number)

            case (.size(_, let range), _):
                errors.append("\(label): needs a number from \(text(range.lowerBound)) to \(text(range.upperBound))")
            }
        }

        if errors.isEmpty { errors = contrastErrors(values) }

        return errors.isEmpty ? .success(values) : failure(errors)
    }

    /// The pairs of text and fill that the Panel draws. Also the skill lists them.
    static let contrastRules: [(colors: [String], on: [String], ratio: Double)] = [
        (["textColor", "messageColor", "secondaryColor"], ["backgroundColor", "cardColor", "hoverColor"], Config.themeTextContrast),
        (["textColor"], ["ghostHoverColor"], Config.themeTextContrast),
        // The primary button: cardColor on textColor is the textColor on cardColor above.
        (["cardColor"], ["primaryHoverColor"], Config.themeTextContrast),
        (["greenColor", "redColor"], ["backgroundColor"], Config.themeDiffContrast),
        (["greenColor", "redColor"], ["cardColor"], Config.themeStateContrast),
        (["blueColor", "yellowColor"], ["backgroundColor", "cardColor"], Config.themeStateContrast),
        // The error of a hovered row, and its Kill button.
        (["redColor"], ["hoverColor", "ghostHoverColor"], Config.themeStateContrast),
    ]

    private static func contrastErrors(_ values: ThemeValues) -> [String] {
        let colors = Dictionary(uniqueKeysWithValues: ThemeKey.all.compactMap { key -> (String, UInt32)? in
            guard case .color(let path) = key.field else { return nil }

            return (key.name, values[keyPath: path])
        })

        return contrastRules.flatMap { rule in
            rule.colors.flatMap { name in
                rule.on.compactMap { fill -> String? in
                    let ratio = ThemeValues.contrast(colors[name]!, colors[fill]!)
                    guard ratio < rule.ratio else { return nil }

                    // Rounded down, so that a failed ratio never reads as the limit.
                    return "\(name): contrast \(text((ratio * 100).rounded(.down) / 100)) on \(fill), needs \(text(rule.ratio))"
                }
            }
        }
    }

    /// 10 and not 10.0.
    static func text(_ number: Double) -> String {
        number == number.rounded() ? String(Int(number)) : String(number)
    }

    private static func color(_ text: String) -> UInt32? {
        let digits = text.dropFirst()
        guard text.first == "#", digits.count == 6, digits.allSatisfy(\.isHexDigit) else { return nil }

        return UInt32(digits, radix: 16)
    }
}
