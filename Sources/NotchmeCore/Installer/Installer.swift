import Foundation

public enum InstallResult: Equatable, Sendable {
    case installed, unchanged, removed
    case skipped(String)     // agent not found on this Mac
    case failed(String)      // e.g. invalid JSON: file left as it was
}

// Placeholder API: the Installer implementation replaces the bodies.
public enum Installer {
    /// Copy notch-hook to Config.hookPath (stable path, so moving the app does not break hooks).
    public static func installHookBinary(from url: URL) throws {}

    /// Write our hook entries for every agent found on this Mac. Runs at every app start; skips unchanged files.
    @discardableResult
    public static func installAll() -> [String: InstallResult] { [:] }

    /// Remove only our entries (command contains Config.hookMarker) from every agent config.
    @discardableResult
    public static func uninstallAll() -> [String: InstallResult] { [:] }
}
