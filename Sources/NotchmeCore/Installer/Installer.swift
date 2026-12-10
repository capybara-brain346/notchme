import Foundation

public enum InstallResult: Equatable, Sendable {
    case installed, unchanged, removed
    case skipped(String)     // agent not found on this Mac
    case failed(String)      // e.g. invalid JSON: file left as it was
}

struct InstallError: Error {
    let message: String
}

public enum Installer {
    /// Copy notch-hook to Config.hookPath (stable path, so moving the app does not break hooks).
    public static func installHookBinary(from url: URL) throws {
        try FileWrite.write(Data(contentsOf: url), to: Config.hookPath, backup: false, mode: 0o755)
    }

    /// Write our hook entries for every agent found on this Mac. Runs at every app start; skips unchanged files.
    /// `home` is injectable so tests run against a temp directory.
    @discardableResult
    public static func installAll(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String: InstallResult] {
        run(home: home, install: true)
    }

    /// Remove only our entries (command contains Config.hookMarker) from every agent config.
    @discardableResult
    public static func uninstallAll(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String: InstallResult] {
        run(home: home, install: false)
    }

    private static func run(home: URL, install: Bool) -> [String: InstallResult] {
        var results: [String: InstallResult] = [:]

        for spec in Config.installSpecs {
            guard FileManager.default.fileExists(atPath: home.appendingPathComponent(spec.detect).path) else {
                results[spec.source] = .skipped("\(spec.detect) not found")
                continue
            }

            do {
                let changed = try apply(spec, home: home, install: install)
                results[spec.source] = changed ? (install ? .installed : .removed) : .unchanged
            } catch let error as InstallError {
                results[spec.source] = .failed(error.message)
            } catch {
                results[spec.source] = .failed(error.localizedDescription)
            }
        }

        return results
    }

    /// Returns true when a file changed.
    private static func apply(_ spec: InstallSpec, home: URL, install: Bool) throws -> Bool {
        switch spec.format {
        case .kimiToml:
            return try KimiToml.apply(spec, home: home, install: install)
        case .clineFiles:
            return try ClineHooks.apply(spec, home: home, install: install)
        case .opencodePlugin:
            return try OpenCodeInstall.apply(spec, home: home, install: install)
        default:
            var changed = false

            if let approvals = spec.approvalsPath {
                changed = try JSONHooks.apply(spec, events: spec.events.filter { !$0.blocks }, path: spec.path, home: home, install: install)
                changed = try JSONHooks.apply(spec, events: spec.events.filter { $0.blocks }, path: approvals, home: home, install: install) || changed
            } else {
                changed = try JSONHooks.apply(spec, events: spec.events, path: spec.path, home: home, install: install)
            }

            // Uninstall leaves the flag: the user may use Codex hooks of their own.
            if install, let toml = spec.featuresToml {
                changed = try CodexFeatures.enable(home.appendingPathComponent(toml)) || changed
            }

            return changed
        }
    }

    /// `"<hookPath>" --source <src> [--event <Name>] [--block]`, with the path shell-escaped by backslashes.
    /// Not wrapped in quotes: the marker "notch-hook --source" must stay a plain substring of the command.
    static func command(_ spec: InstallSpec, event: HookEvent?) -> String {
        var cmd = "\(shellEscape(Config.hookPath.path)) --source \(spec.source)"
        if let event, spec.passEvent { cmd += " --event \(event.name)" }
        if event?.blocks == true { cmd += " --block" }
        return cmd
    }

    private static func shellEscape(_ s: String) -> String {
        s.map { ($0.isASCII && ($0.isLetter || $0.isNumber)) || "/._-+:@%,=".contains($0) ? String($0) : "\\\($0)" }.joined()
    }
}
