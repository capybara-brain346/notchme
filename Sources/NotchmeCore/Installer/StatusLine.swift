import Foundation

/// Wraps the status line of Claude Code, the only place where it gives its rate limits: settings.json runs notch-hook,
/// and notch-hook runs the user's own command.
enum StatusLine {
    private static let key = "statusLine"

    static var command: String { "\(Installer.shellEscape(Config.hookPath.path)) \(Config.statusLineFlag)" }

    /// `url` is Claude's settings.json. Returns true when it changed.
    static func apply(to url: URL, home: URL, install: Bool) throws -> Bool {
        var root = try JSONHooks.readRoot(url)
        let current = root[key]
        let object = current as? [String: Any]
        let isOurs = isOurs(object)
        let saved = home.appendingPathComponent(Config.statusLineFile)

        if install {
            // A lost save loses the user's command: write it again. The settings stay.
            if isOurs, read(saved) == nil, let original = original(inBackupOf: url) { try save(original, to: saved) }

            // Ours stays as it is, so it is never saved as the original. A value of an unknown form stays too.
            guard !isOurs, current == nil || object != nil else { return false }

            // Saved first: a throw here leaves settings.json as it is.
            try save(current, to: saved)

            var wrapped = object ?? ["type": "command"]
            wrapped["command"] = command
            root[key] = wrapped
        } else {
            // The user replaced ours: theirs stays.
            guard isOurs else { return false }

            if let save = read(saved) {
                root[key] = save[key]
            } else {
                root[key] = original(inBackupOf: url)
            }
        }

        return try JSONHooks.writeRoot(root, to: url)
    }

    private static func isOurs(_ statusLine: [String: Any]?) -> Bool {
        (statusLine?["command"] as? String)?.contains(Config.statusLineMarker) == true
    }

    /// nil when the file is missing or holds no JSON object.
    private static func read(_ url: URL) -> [String: Any]? {
        (try? Data(contentsOf: url)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
    }

    /// The user's status line in the copy of settings.json from before our first write. Never ours.
    private static func original(inBackupOf url: URL) -> [String: Any]? {
        let object = read(FileWrite.backupURL(of: url))?[key] as? [String: Any]

        return isOurs(object) ? nil : object
    }

    /// An empty object says that there was no status line, and replaces an older save.
    private static func save(_ original: Any?, to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: original.map { [key: $0] } ?? [:])

        try FileWrite.write(data, to: url, backup: false, mode: Config.statusLineFileMode)
    }
}
