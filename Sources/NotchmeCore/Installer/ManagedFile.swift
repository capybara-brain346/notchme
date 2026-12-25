import Foundation

/// One file that is ours: an extension that an agent loads, or a plugin of an older version.
enum ManagedFile {
    /// Returns true when the file changed. A file without our marker line is not ours and stays as it is.
    static func apply(_ contents: String, to url: URL, install: Bool) throws -> Bool {
        let old = try FileWrite.read(url)

        if let old, !String(decoding: old, as: UTF8.self).contains(Config.fileMarker) {
            throw InstallError(message: "\(url.path) is not from Notchme: left untouched")
        }

        if install { return try FileWrite.write(Data(contents.utf8), to: url, backup: false) }
        guard old != nil else { return false }

        let fm = FileManager.default
        try fm.removeItem(at: url)

        // The folder is ours too, when nothing else is in it.
        let folder = url.deletingLastPathComponent()
        if (try? fm.contentsOfDirectory(atPath: folder.path))?.isEmpty == true { try? fm.removeItem(at: folder) }

        return true
    }
}
