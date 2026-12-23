import Foundation

/// Human facts about a Session that the hook payload does not carry. Reads files: call off the main thread.
public enum SessionInfo {
    /// The newest title in a Claude transcript (JSONL). A title the user set wins over a generated one.
    public static func title(transcript path: String) -> String? {
        guard let file = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? file.close() }

        let limit = UInt64(Config.titleTailBytes)
        guard let size = try? file.seekToEnd(),
              (try? file.seek(toOffset: size > limit ? size - limit : 0)) != nil,
              let tail = try? file.readToEnd() else { return nil }

        // shortcut: a custom title older than the tail is not seen; read further back if generated titles replace it.
        let customType = Data(#""custom-title""#.utf8), aiType = Data(#""ai-title""#.utf8)
        var generated: String?

        // Bytes, not String: the first line may start inside a UTF-8 character. It then does not parse.
        for line in tail.split(separator: UInt8(ascii: "\n")).reversed() {
            guard line.range(of: customType) != nil || line.range(of: aiType) != nil,
                  let record = JSON.parse(line) else { continue }

            switch record.first("type") {
            case "custom-title":
                if let t = nonBlank(record.first("customTitle")) { return t }
            case "ai-title":
                generated = generated ?? nonBlank(record.first("aiTitle"))
            default:
                break
            }
        }

        return generated
    }

    /// Name of the git repository that contains `cwd`. A worktree gives the name of its main repository.
    public static func repo(cwd: String) -> String? {
        var dir = URL(fileURLWithPath: cwd, isDirectory: true).standardizedFileURL

        while dir.pathComponents.count > 1 {
            let git = dir.appendingPathComponent(".git")
            var isDirectory: ObjCBool = false

            if FileManager.default.fileExists(atPath: git.path, isDirectory: &isDirectory) {
                if isDirectory.boolValue { return dir.lastPathComponent }
                return mainRepo(gitFile: git, in: dir) ?? dir.lastPathComponent
            }

            dir.deleteLastPathComponent()
        }

        return nil
    }

    // MARK: Private

    private static func nonBlank(_ s: String?) -> String? {
        let t = s?.trimmingCharacters(in: .whitespacesAndNewlines)
        return t?.isEmpty == false ? t : nil
    }

    /// `gitdir: <repo>/.git/worktrees/<name>` -> "<repo>". nil for other forms (submodule).
    private static func mainRepo(gitFile: URL, in dir: URL) -> String? {
        guard let content = try? String(contentsOf: gitFile, encoding: .utf8), content.hasPrefix("gitdir:") else { return nil }

        let value = content.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        let target = value.hasPrefix("/") ? URL(fileURLWithPath: value) : dir.appendingPathComponent(value)
        let parts = Array(target.standardizedFileURL.pathComponents.suffix(4))

        guard parts.count == 4, parts[1] == ".git", parts[2] == "worktrees" else { return nil }
        return parts[0]
    }
}
