import Foundation

/// Cline runs one executable file per event. We write only files that are ours.
enum ClineHooks {
    static func apply(_ spec: InstallSpec, home: URL, install: Bool) throws -> Bool {
        var changed = false

        for event in spec.events {
            let url = home.appendingPathComponent(spec.path).appendingPathComponent(event.name)
            let existing = try? String(contentsOf: url, encoding: .utf8)

            // Shortcut: a user's own hook file of the same name is skipped, not merged.
            if let existing, !existing.contains(Config.hookMarker) { continue }

            if install {
                changed = try FileWrite.write(Data(script(spec).utf8), to: url, backup: false, mode: 0o755) || changed
            } else if existing != nil {
                try FileManager.default.removeItem(at: url)
                changed = true
            }
        }

        return changed
    }

    /// Cline needs valid JSON on stdout at once: notch-hook runs in the background and its output is dropped.
    private static func script(_ spec: InstallSpec) -> String {
        """
        #!/bin/bash
        INPUT=$(cat)
        printf '%s' "$INPUT" | \(Installer.command(spec, event: nil)) >/dev/null 2>&1 &
        printf '{"cancel":false}'

        """
    }
}

/// OpenCode loads every file in its plugins folder, so we write our plugin file and nothing else.
enum OpenCodeInstall {
    static func apply(_ spec: InstallSpec, home: URL, install: Bool) throws -> Bool {
        let url = home.appendingPathComponent(spec.path).appendingPathComponent(OpenCodePlugin.fileName)

        if install {
            return try FileWrite.write(Data(OpenCodePlugin.source.utf8), to: url, backup: false)
        }

        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        try FileManager.default.removeItem(at: url)
        return true
    }
}
