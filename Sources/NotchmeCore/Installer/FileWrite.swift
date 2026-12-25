import Foundation

enum FileWrite {
    /// nil when the file does not exist. Throws when it exists but cannot be read: never treat that as empty.
    static func read(_ url: URL) throws -> Data? {
        let target = url.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: target.path) else { return nil }

        do { return try Data(contentsOf: target) } catch { throw InstallError(message: "cannot read \(target.path): left untouched") }
    }

    /// Where `write` keeps the copy of a file from before our first write.
    static func backupURL(of url: URL) -> URL {
        URL(fileURLWithPath: url.resolvingSymlinksInPath().path + ".notchme-backup")
    }

    /// Writes at the symlink target through a temp file + rename. Returns false when the bytes are already there.
    /// With `backup`, an existing file is copied once to <file>.notchme-backup before our first write.
    @discardableResult
    static func write(_ data: Data, to url: URL, backup: Bool = true, mode: Int? = nil) throws -> Bool {
        let fm = FileManager.default
        let target = url.resolvingSymlinksInPath()
        let old = try? Data(contentsOf: target)

        if old == data { return false }

        try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)

        if backup, old != nil {
            let copy = backupURL(of: target)
            if !fm.fileExists(atPath: copy.path) { try fm.copyItem(at: target, to: copy) }
        }

        let tmp = target.deletingLastPathComponent().appendingPathComponent(".\(target.lastPathComponent).notchme-tmp")
        try data.write(to: tmp)

        let perm = mode ?? (try? fm.attributesOfItem(atPath: target.path)[.posixPermissions] as? Int)
        if let perm { try fm.setAttributes([.posixPermissions: perm], ofItemAtPath: tmp.path) }

        guard rename(tmp.path, target.path) == 0 else {
            try? fm.removeItem(at: tmp)
            throw InstallError(message: "cannot replace \(target.path)")
        }

        return true
    }
}
