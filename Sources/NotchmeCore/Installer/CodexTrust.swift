import Foundation

/// Codex skips a hook until the user trusts it (/hooks in Codex). Read only.
public enum CodexTrust {
    /// True when Codex's config holds a trust record for each of our hooks.
    /// shortcut: a text scan that does not verify the hash, so a changed hook still looks trusted; compute Codex's hash if users see that.
    public static func isTrusted(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        guard let spec = Config.installSpecs.first(where: { $0.source == "codex" }),
              case .hooks(let events, _) = spec.format else { return false }

        let file = home.appendingPathComponent(spec.path)
        let config = file.deletingLastPathComponent().appendingPathComponent("config.toml")

        guard let hooks = (try? JSONHooks.readRoot(file))?["hooks"] as? [String: Any],
              let text = try? String(contentsOf: config, encoding: .utf8) else { return false }

        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }

        return events.allSatisfy { event in
            // Codex names a hook by file, event, position of its group and position in the group.
            guard let group = (hooks[event.name] as? [Any])?.firstIndex(where: {
                JSONHooks.isOurs($0) && ($0 as? [String: Any])?["matcher"] as? String == event.matcher
            }) else { return false }

            let header = "[hooks.state.\"\(file.path):\(snakeCase(event.name)):\(group):0\"]"
            guard let start = lines.firstIndex(of: header) else { return false }

            return lines[(start + 1)...].prefix { !$0.hasPrefix("[") }.contains { $0.hasPrefix("trusted_hash") }
        }
    }

    /// "PermissionRequest" -> "permission_request".
    private static func snakeCase(_ name: String) -> String {
        name.replacing(#/([a-z])([A-Z])/#) { "\($0.1)_\($0.2)" }.lowercased()
    }
}
