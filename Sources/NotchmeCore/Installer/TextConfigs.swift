import Foundation

/// Kimi keeps hooks in TOML: we append one marked block of [[hooks]] tables and remove exactly that block.
enum KimiToml {
    private static let begin = "# >>> notchme hooks (managed block, do not edit)"
    private static let end = "# <<< notchme hooks"

    static func apply(_ spec: InstallSpec, home: URL, install: Bool) throws -> Bool {
        let url = home.appendingPathComponent(spec.path)
        let text = try FileWrite.readText(url)
        var result = removeBlock(text)

        if install {
            result += result.isEmpty ? "" : (result.hasSuffix("\n") ? "\n" : "\n\n")
            result += block(spec)
        }

        if result == text { return false }

        return try FileWrite.write(Data(result.utf8), to: url)
    }

    private static func block(_ spec: InstallSpec) -> String {
        let tables = spec.events.map { event -> String in
            var t = "[[hooks]]\nevent = \(quote(event.name))\ncommand = \(quote(Installer.command(spec, event: event)))\ntimeout = \(event.timeout)\n"
            if let matcher = event.matcher { t += "matcher = \(quote(matcher))\n" }
            return t
        }

        return ([begin] + tables + [end]).joined(separator: "\n") + "\n"
    }

    private static func removeBlock(_ text: String) -> String {
        guard let start = text.range(of: begin), let stop = text.range(of: end, range: start.upperBound..<text.endIndex) else { return text }

        var from = start.lowerBound
        var to = stop.upperBound

        // Also drop the blank separator line install added before the block.
        if text[..<from].hasSuffix("\n\n") { from = text.index(before: from) }
        if text[to...].hasPrefix("\n") { to = text.index(after: to) }

        return text.replacingCharacters(in: from..<to, with: "")
    }

    private static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}

/// Codex ignores hooks.json unless config.toml has features.hooks = true. Minimal line edit; the rest of the file stays.
enum CodexFeatures {
    static func enable(_ url: URL) throws -> Bool {
        let text = try FileWrite.readText(url)

        guard let updated = enabled(in: text) else {
            throw InstallError(message: "\(url.path) defines features in a layout we do not edit: set features.hooks = true yourself")
        }

        if updated == text { return false }
        return try FileWrite.write(Data(updated.utf8), to: url)
    }

    /// nil when the file has a layout we refuse to edit (inline table or dotted keys).
    static func enabled(in text: String) -> String? {
        var lines = text.components(separatedBy: "\n")
        var inFeatures = false
        var insertAt: Int?

        for (i, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("[") {
                // Ignore whitespace and a trailing comment; any other spelling of the table is refused, not duplicated.
                let head = String(line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]).filter { !$0.isWhitespace }
                if head.replacingOccurrences(of: "\"", with: "") == "[features]", head != "[features]" { return nil }

                inFeatures = head == "[features]"
                if inFeatures { insertAt = i + 1 }
                continue
            }

            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }

            let key = parts[0]
            if key == "features" || (key.hasPrefix("features.") && !key.hasPrefix("features.hooks")) { return nil }

            guard (inFeatures && (key == "hooks" || key == "codex_hooks")) || key == "features.hooks" else { continue }
            if parts[1].hasPrefix("true") { return text }

            lines[i] = "\(key) = true"
            return lines.joined(separator: "\n")
        }

        if let at = insertAt {
            lines.insert("hooks = true", at: at)
            return lines.joined(separator: "\n")
        }

        let gap = text.isEmpty ? "" : (text.hasSuffix("\n") ? "\n" : "\n\n")
        return text + gap + "[features]\nhooks = true\n"
    }
}
