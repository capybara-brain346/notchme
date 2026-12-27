import Foundation

public enum InstallResult: Equatable, Sendable {
    case installed, unchanged, removed
    case skipped(String)     // agent not found on this Mac
    case failed(String)      // e.g. invalid JSON: file left as it was

    /// Our hooks or file are in place.
    public var isInstalled: Bool { self == .installed || self == .unchanged }
}

struct InstallError: Error {
    let message: String
}

public enum Installer {
    /// Copy notch-hook to Config.hookPath (stable path, so moving the app does not break hooks).
    public static func installHookBinary(from url: URL) throws {
        try FileWrite.write(Data(contentsOf: url), to: Config.hookPath, backup: false, mode: 0o755)
    }

    /// Write our hook entries or files for every agent found on this Mac. Runs at every app start; skips unchanged files.
    /// `home` is injectable so tests run against a temp directory.
    /// `skills`: the user's answer for each theme skill path. A skill file is written only after a yes.
    @discardableResult
    public static func installAll(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        skills: [String: Bool] = [:]
    ) -> [String: InstallResult] {
        run(home: home, install: true, skills: skills)
    }

    /// Run again for every agent in `results`: another program can remove a hook, and the user can install an agent
    /// while the app runs. Empty `results` (after an uninstall) installs nothing.
    public static func repair(
        _ results: [String: InstallResult],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        skills: [String: Bool] = [:]
    ) -> [String: InstallResult] {
        let specs = Config.installSpecs.filter { spec in
            // An empty file can be another program in the middle of a write: leave it until the next run.
            let size = try? home.appendingPathComponent(spec.path).resourceValues(forKeys: [.fileSizeKey]).fileSize
            return results[spec.source] != nil && size != 0
        }

        return results.merging(run(specs, home: home, install: true, skills: skills)) { $1 }
    }

    /// The theme skill files that still need the user's answer, each with the installed agents that read it.
    public static func pendingSkills(
        _ results: [String: InstallResult],
        skills: [String: Bool]
    ) -> [(path: String, sources: [String])] {
        let installed = Config.installSpecs.map(\.source).filter { results[$0]?.isInstalled == true }
        let files = [
            (path: Config.claudeThemeSkillPath, sources: installed.filter { $0 == "claude" }),
            (path: Config.themeSkillPath, sources: installed.filter { $0 != "claude" }),
        ]

        return files.filter { !$0.sources.isEmpty && skills[$0.path] == nil }
    }

    /// Remove only our entries (command contains Config.hookMarker) and our files from every agent.
    @discardableResult
    public static func uninstallAll(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String: InstallResult] {
        run(home: home, install: false)
    }

    static func run(
        _ specs: [InstallSpec] = Config.installSpecs,
        home: URL,
        install: Bool,
        skills: [String: Bool] = [:]
    ) -> [String: InstallResult] {
        var results: [String: InstallResult] = [:]

        for spec in specs {
            guard FileManager.default.fileExists(atPath: home.appendingPathComponent(spec.detect).path) else {
                results[spec.source] = .skipped("\(spec.detect) not found")
                continue
            }

            do {
                let url = home.appendingPathComponent(spec.path)
                var changed = switch spec.format {
                case .hooks(let events, let unit):
                    try JSONHooks.apply(spec, events, unit: unit, to: url, install: install)
                case .file(let contents):
                    try ManagedFile.apply(contents, to: url, install: install)
                case .retired:
                    // Mostly no file is there, and the menu must still show "removed" after an uninstall.
                    try ManagedFile.apply("", to: url, install: false) || !install
                }
                if spec.source == "claude" {
                    changed = try StatusLine.apply(to: url, home: home, install: install) || changed
                    changed = applyThemeSkill(Config.claudeThemeSkillPath, home: home, install: install, skills: skills) || changed
                }
                results[spec.source] = changed ? (install ? .installed : .removed) : .unchanged
            } catch let error as InstallError {
                results[spec.source] = .failed(error.message)
            } catch {
                results[spec.source] = .failed(error.localizedDescription)
            }
        }

        // The shared skill is for the other agents: Claude Code does not read it.
        if !install || results.contains(where: { $0.key != "claude" && $0.value.isInstalled }) {
            _ = applyThemeSkill(Config.themeSkillPath, home: home, install: install, skills: skills)
        }

        return results
    }

    /// Returns true when the file changed. Only logs an error: a skill that fails must not show an agent as failed.
    /// An install writes the file after a yes, removes our copy after a no (older versions did not ask), and does
    /// nothing without an answer. An uninstall removes our copy.
    private static func applyThemeSkill(_ path: String, home: URL, install: Bool, skills: [String: Bool]) -> Bool {
        guard let wanted = install ? skills[path] : false else { return false }

        do {
            return try ManagedFile.apply(ThemeSkill.text, to: home.appendingPathComponent(path), install: wanted)
        } catch {
            NSLog("Notchme: cannot change the theme skill: \(error)")
            return false
        }
    }

    /// `"<hookPath>" --source <src> [--block]`, with the path shell-escaped by backslashes.
    /// Not wrapped in quotes: the marker "notch-hook --source" must stay a plain substring of the command.
    static func command(_ spec: InstallSpec, event: HookEvent) -> String {
        var cmd = "\(shellEscape(Config.hookPath.path)) --source \(spec.source)"
        if event.blocks { cmd += " --block" }
        return cmd
    }

    static func shellEscape(_ s: String) -> String {
        s.map { ($0.isASCII && ($0.isLetter || $0.isNumber)) || "/._-+:@%,=".contains($0) ? String($0) : "\\\($0)" }.joined()
    }
}
