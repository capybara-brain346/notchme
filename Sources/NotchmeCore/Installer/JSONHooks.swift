import Foundation

/// Merges our entries into a JSON hooks file. Shortcut: JSONSerialization sorts keys, so a user file loses its key order
/// (comments never parse and are refused as invalid JSON); upgrade to a text-level editor if users complain.
enum JSONHooks {
    /// Returns true when the file changed.
    static func apply(_ spec: InstallSpec, _ events: [HookEvent], unit: TimeoutUnit, to url: URL, install: Bool) throws -> Bool {
        let original = try readRoot(url)
        var root = original
        let wanted = install ? events : []

        update(&root, spec.root, Dictionary(grouping: wanted, by: \.name).mapValues { $0.map { entry(spec, $0, unit: unit) } })

        if NSDictionary(dictionary: root).isEqual(to: original) { return false }

        return try writeRoot(root, to: url)
    }

    static func writeRoot(_ root: [String: Any], to url: URL) throws -> Bool {
        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return try FileWrite.write(data + Data("\n".utf8), to: url)
    }

    static func readRoot(_ url: URL) throws -> [String: Any] {
        guard let data = try FileWrite.read(url) else { return [:] }
        if data.allSatisfy({ $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }) { return [:] }

        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw InstallError(message: "invalid JSON in \(url.path): left untouched")
        }

        return root
    }

    /// `wanted` holds our entries for each event; it is empty to uninstall.
    private static func update(_ root: inout [String: Any], _ key: String, _ wanted: [String: [[String: Any]]]) {
        let before = root[key] as? [String: Any] ?? [:]
        var map = before

        for (event, value) in before where wanted[event] == nil {
            guard let list = value as? [Any] else { continue }

            let kept = strip(list)
            map[event] = kept.isEmpty ? nil : kept
        }

        for (event, entries) in wanted {
            var missing = entries

            // Codex trusts a hook by its position: an entry of ours that is right stays where it is.
            let kept = (map[event] as? [Any] ?? []).compactMap { item -> Any? in
                guard let i = missing.firstIndex(where: { NSDictionary(dictionary: $0).isEqual(item) }) else {
                    return strip([item]).first
                }

                missing.remove(at: i)
                return item
            }

            map[event] = kept + missing
        }

        if !map.isEmpty { root[key] = map } else if !before.isEmpty { root[key] = nil }
    }

    /// Removes our entries. A group {hooks:[...]} keeps the user's handlers and goes away when none are left.
    private static func strip(_ list: [Any]) -> [Any] {
        list.compactMap { item in
            if var group = item as? [String: Any], let inner = group["hooks"] as? [Any] {
                let kept = strip(inner)
                if kept.count == inner.count { return item }
                if kept.isEmpty { return nil }
                group["hooks"] = kept
                return group
            }

            return isOurs(item) ? nil : item
        }
    }

    static func isOurs(_ item: Any) -> Bool {
        guard JSONSerialization.isValidJSONObject([item]),
              let data = try? JSONSerialization.data(withJSONObject: [item]),
              let text = String(data: data, encoding: .utf8) else { return false }

        return text.contains(Config.hookMarker)
    }

    private static func entry(_ spec: InstallSpec, _ event: HookEvent, unit: TimeoutUnit) -> [String: Any] {
        let cmd = Installer.command(spec, event: event)
        let handler: [String: Any] = ["type": "command", "command": cmd, "timeout": event.timeout * unit.rawValue]

        return event.flat ? handler : ["matcher": event.matcher, "hooks": [handler]]
    }
}
