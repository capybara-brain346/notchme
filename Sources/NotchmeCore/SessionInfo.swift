import Foundation

/// Human facts about a Session that the hook payload does not carry. Reads files: call off the main thread.
public enum SessionInfo {
    /// The newest title and model in a Claude transcript (JSONL). A title the user set wins over a generated one.
    public static func read(transcript path: String) -> (title: String?, model: String?) {
        guard let file = FileHandle(forReadingAtPath: path) else { return (nil, nil) }
        defer { try? file.close() }

        let limit = UInt64(Config.titleTailBytes)
        guard let size = try? file.seekToEnd(),
              (try? file.seek(toOffset: size > limit ? size - limit : 0)) != nil,
              let tail = try? file.readToEnd() else { return (nil, nil) }

        // shortcut: a custom title older than the tail is not seen; read further back if generated titles replace it.
        let customType = Data(#""custom-title""#.utf8), aiType = Data(#""ai-title""#.utf8), modelKey = Data(#""model""#.utf8)
        var custom: String?, generated: String?, model: String?

        // Bytes, not String: the first line may start inside a UTF-8 character. It then does not parse.
        for line in tail.split(separator: UInt8(ascii: "\n")).reversed() {
            if custom != nil, model != nil { break }

            guard custom == nil && (line.range(of: customType) != nil || line.range(of: aiType) != nil)
                    || model == nil && line.range(of: modelKey) != nil,
                  let record = JSON.parse(line) else { continue }

            switch record.first("type") {
            case "custom-title":
                custom = custom ?? nonBlank(record.first("customTitle"))
            case "ai-title":
                generated = generated ?? nonBlank(record.first("aiTitle"))
            case "assistant":
                // Not a subagent's reply, and not one that Claude Code made up itself.
                if model == nil, record["isSidechain"]?.bool != true, let m = record["message"]?.first("model"), m != "<synthetic>" {
                    model = m
                }
            default:
                break
            }
        }

        return (custom ?? generated, model)
    }

    /// "claude-opus-5-6-20261001" -> "Opus 5.6". Any other id or name stays as it is.
    public static func modelName(_ id: String) -> String {
        guard let m = id.firstMatch(of: #/^claude-([a-z]+)-(\d+)(?:-(\d{1,2}))?(?!\d)/#) else { return id }

        return "\(m.1.capitalized) \(m.2)" + (m.3.map { ".\($0)" } ?? "")
    }

    /// Name of the git repository that contains `cwd`. A worktree gives the name of its main repository.
    public static func repo(cwd: String) -> String? {
        guard let found = dotGit(above: cwd) else { return nil }

        if found.isDirectory { return found.dir.lastPathComponent }
        return mainRepo(gitFile: found.git, in: found.dir) ?? found.dir.lastPathComponent
    }

    /// The checked out branch of `cwd`, or the short hash of a detached HEAD.
    public static func branch(cwd: String) -> String? {
        guard let found = dotGit(above: cwd),
              let git = found.isDirectory ? found.git : gitDir(file: found.git, in: found.dir),
              let head = try? String(contentsOf: git.appendingPathComponent("HEAD"), encoding: .utf8) else { return nil }

        let value = head.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("ref: ") else { return value.isEmpty ? nil : String(value.prefix(Config.shortHashLength)) }

        return String(value.dropFirst("ref: ".count)).replacingOccurrences(of: "refs/heads/", with: "")
    }

    // MARK: Private

    private static func nonBlank(_ s: String?) -> String? {
        let t = s?.trimmingCharacters(in: .whitespacesAndNewlines)
        return t?.isEmpty == false ? t : nil
    }

    /// The nearest `.git` at or above `cwd`: a folder, or the file of a worktree. `dir` contains it.
    private static func dotGit(above cwd: String) -> (git: URL, dir: URL, isDirectory: Bool)? {
        var dir = URL(fileURLWithPath: cwd, isDirectory: true).standardizedFileURL

        while dir.pathComponents.count > 1 {
            let git = dir.appendingPathComponent(".git")
            var isDirectory: ObjCBool = false

            if FileManager.default.fileExists(atPath: git.path, isDirectory: &isDirectory) {
                return (git, dir, isDirectory.boolValue)
            }

            dir.deleteLastPathComponent()
        }

        return nil
    }

    /// The folder that a `gitdir: <path>` file points to.
    private static func gitDir(file: URL, in dir: URL) -> URL? {
        guard let content = try? String(contentsOf: file, encoding: .utf8), content.hasPrefix("gitdir:") else { return nil }

        let value = content.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.hasPrefix("/") ? URL(fileURLWithPath: value) : dir.appendingPathComponent(value)
    }

    /// `gitdir: <repo>/.git/worktrees/<name>` -> "<repo>". nil for other forms (submodule).
    private static func mainRepo(gitFile: URL, in dir: URL) -> String? {
        guard let target = gitDir(file: gitFile, in: dir) else { return nil }

        let parts = Array(target.standardizedFileURL.pathComponents.suffix(4))

        guard parts.count == 4, parts[1] == ".git", parts[2] == "worktrees" else { return nil }
        return parts[0]
    }
}
