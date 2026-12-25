import Foundation
import NotchmeCore

/// Reads theme.json each second, applies it, and writes theme-status.txt for the agent that edits it.
/// It writes only beside a theme.json: it never makes the folder.
@MainActor
final class ThemeWatcher {
    private let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(Config.themeFilePath)
    private let status = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(Config.themeStatusPath)
    /// The bytes of the last read. The outer nil is "not read yet", the inner one "no file".
    private var last: Data??
    private var timer: Timer?
    private var reported: [String] = []
    private(set) var hasError = false
    var onApply: () -> Void = {}

    func start() {
        check()

        timer = Timer.scheduledTimer(withTimeInterval: Config.themePollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.check() }
        }
        timer?.tolerance = Config.themePollTolerance
    }

    private func check() {
        let data = read()
        let changed = data != last
        // A rejected file is parsed again: the font that it names can be installed later.
        guard changed || hasError else { return }

        last = data

        guard let data else {
            hasError = false
            try? FileManager.default.removeItem(at: status)
            apply(ThemeValues())
            return
        }

        switch ThemeParser.parse(data, usableFont: Theme.isUsable) {
        case .success(let values):
            hasError = false
            apply(values)
            report(["OK"], force: changed)

        // The last good theme stays.
        case .failure(let error):
            hasError = true
            report(error.lines, force: changed)
        }
    }

    private func apply(_ values: ThemeValues) {
        guard values != LiveTheme.shared.values else { return }

        LiveTheme.shared.values = values
        onApply()
    }

    private func report(_ lines: [String], force: Bool) {
        guard force || lines != reported else { return }

        reported = lines

        do { try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: status, options: .atomic) }
        catch { NSLog("Notchme: cannot write the theme status: \(error)") }
    }

    /// nil without a file, empty when it cannot be read. At most one byte over the limit: a huge file must not fill the memory.
    private func read() -> Data? {
        let target = file.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: target.path) else { return nil }

        // Only a regular file: opening a pipe would block the app.
        guard (try? target.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true,
              let handle = try? FileHandle(forReadingFrom: target) else { return Data() }
        defer { try? handle.close() }

        return (try? handle.read(upToCount: Config.themeMaxFileBytes + 1)) ?? Data()
    }
}
