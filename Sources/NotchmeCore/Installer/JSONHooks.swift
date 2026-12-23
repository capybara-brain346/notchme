import Foundation

/// Merges our entries into a JSON hooks file. Shortcut: JSONSerialization sorts keys, so a user file loses its key order
/// (comments never parse and are refused as invalid JSON); upgrade to a text-level editor if users complain.
enum JSONHooks {
    /// Returns true when the file changed.
    static func apply(_ spec: InstallSpec, _ events: [HookEvent], unit: TimeoutUnit, to url: URL, install: Bool) throws -> Bool {
        let original = try readRoot(url)
        var root = original
        let wanted = install ? events.map { ($0.name, entry(spec, $0, unit: unit)) } : []

        update(&root, spec.root, Dictionary(uniqueKeysWithValues: wanted))

        if NSDictionary(dictionary: root).isEqual(to: original) { return false }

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

    /// `wanted` holds our one entry for each event; it is empty to uninstall.
    private static func update(_ root: inout [String: Any], _ key: String, _ wanted: [String: [String: Any]]) {
        let before = root[key] as? [String: Any] ?? [:]
        var map = before

        for (event, value) in before {
            guard let list = value as? [Any] else { continue }
            // Codex trusts a hook by its position: a list that is already right stays as it is.
            if let entry = wanted[event], holdsOnly(entry, list) { continue }

            let kept = strip(list)
            map[event] = kept.isEmpty ? nil : kept
        }

        for (event, entry) in wanted {
            let list = map[event] as? [Any] ?? []
            if !holdsOnly(entry, list) { map[event] = list + [entry] }
        }

        if !map.isEmpty { root[key] = map } else if !before.isEmpty { root[key] = nil }
    }

    /// True when `entry` is in the list once and nothing else of ours is.
    private static func holdsOnly(_ entry: [String: Any], _ list: [Any]) -> Bool {
        let others = list.filter { !(($0 as? NSDictionary)?.isEqual(to: entry) ?? false) }

        return others.count == list.count - 1 && NSArray(array: strip(others)).isEqual(to: others)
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

        return event.flat ? handler : ["matcher": Config.hookMatcher, "hooks": [handler]]
    }
}
