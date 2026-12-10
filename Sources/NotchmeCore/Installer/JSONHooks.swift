import Foundation

/// Merges our entries into a JSON hooks file. Shortcut: JSONSerialization sorts keys, so a user file loses its key order
/// (comments never parse and are refused as invalid JSON); upgrade to a text-level editor if users complain.
enum JSONHooks {
    static func apply(_ spec: InstallSpec, events: [HookEvent], path: String, home: URL, install: Bool) throws -> Bool {
        let url = home.appendingPathComponent(path)
        let existed = FileManager.default.fileExists(atPath: url.path)
        let original = try readRoot(url)
        var root = original

        update(&root, spec, events, install: install)

        // Uninstall removes a file that only held our entries.
        if !install, existed, Set(root.keys).isSubset(of: ["version"]) {
            try FileManager.default.removeItem(at: url)
            return true
        }

        if NSDictionary(dictionary: root).isEqual(to: original) { return false }

        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return try FileWrite.write(data + Data("\n".utf8), to: url)
    }

    private static func readRoot(_ url: URL) throws -> [String: Any] {
        guard let data = try? Data(contentsOf: url.resolvingSymlinksInPath()) else { return [:] }
        if data.allSatisfy({ $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }) { return [:] }

        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw InstallError(message: "invalid JSON in \(url.path): left untouched")
        }

        return root
    }

    private static func update(_ root: inout [String: Any], _ spec: InstallSpec, _ events: [HookEvent], install: Bool) {
        if spec.format == .kiro {
            let before = root["hooks"] as? [Any] ?? []
            var list = strip(before)

            if install {
                list += events.map { kiroEntry(spec, $0) }
                if root["version"] == nil { root["version"] = "v1" }
            }

            if list.isEmpty && before.isEmpty { return }
            root["hooks"] = list.isEmpty ? nil : list
            return
        }

        let key = spec.format == .antigravity ? Config.installName : "hooks"
        let before = root[key] as? [String: Any] ?? [:]
        var map = before

        for (event, value) in before {
            guard let list = value as? [Any] else { continue }
            let kept = strip(list)
            map[event] = kept.isEmpty ? nil : kept
        }

        if install {
            for event in events {
                map[event.name] = (map[event.name] as? [Any] ?? []) + [entry(spec, event)]
            }

            if root["version"] == nil, spec.format == .flat || spec.format == .copilot { root["version"] = 1 }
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

    private static func isOurs(_ item: Any) -> Bool {
        guard JSONSerialization.isValidJSONObject([item]),
              let data = try? JSONSerialization.data(withJSONObject: [item]),
              let text = String(data: data, encoding: .utf8) else { return false }

        return text.contains(Config.hookMarker)
    }

    private static func entry(_ spec: InstallSpec, _ event: HookEvent) -> [String: Any] {
        let cmd = Installer.command(spec, event: event)
        let handler: [String: Any] = ["type": "command", "command": cmd, "timeout": event.timeout]

        switch spec.format {
        case .flat:
            return ["command": cmd]
        case .copilot:
            return ["type": "command", "bash": cmd, "timeoutSec": event.timeout]
        case .antigravity:
            // Tool events are wrapped in a matcher group; model events (Stop) are the bare handler, else they never fire.
            guard let matcher = event.matcher else { return handler }
            return ["matcher": matcher, "hooks": [handler]]
        case .nested(let defaultMatcher):
            var group: [String: Any] = ["hooks": [handler]]
            if let matcher = event.matcher ?? defaultMatcher { group["matcher"] = matcher }
            return group
        default:
            return handler
        }
    }

    private static func kiroEntry(_ spec: InstallSpec, _ event: HookEvent) -> [String: Any] {
        ["name": "Notchme \(event.name)", "trigger": event.name,
         "action": ["type": "command", "command": Installer.command(spec, event: event)], "timeout": event.timeout]
    }
}
