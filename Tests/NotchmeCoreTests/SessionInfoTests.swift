import Testing
import Foundation
@testable import NotchmeCore

struct SessionInfoTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    private func write(_ text: String, to path: String) throws -> String {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)

        return url.path
    }

    @Test func titlePrefersNewestCustomTitleAndSurvivesACutFirstLine() throws {
        defer { try? FileManager.default.removeItem(at: root) }

        // The tail starts inside this line, in the middle of a two-byte character.
        let long = String(repeating: "é", count: Config.titleTailBytes)
        let path = try write("""
        {"type":"user","text":"\(long)"}
        {"type":"custom-title","customTitle":"old name"}
        {"type":"custom-title","customTitle":"new name"}
        {"type":"custom-title","customTitle":"  "}
        {"type":"ai-title","aiTitle":"generated"}

        """, to: "session.jsonl")

        #expect(SessionInfo.read(transcript: path).title == "new name")
        #expect(SessionInfo.read(transcript: path + ".missing").title == nil)
    }

    @Test func modelIsTheNewestReplyOfTheMainThread() throws {
        defer { try? FileManager.default.removeItem(at: root) }

        let path = try write("""
        {"type":"assistant","message":{"model":"claude-sonnet-4-6"}}
        {"type":"assistant","message":{"model":"claude-opus-5-6-20261001"}}
        {"type":"assistant","isSidechain":true,"message":{"model":"claude-haiku-4-5"}}
        {"type":"assistant","message":{"model":"<synthetic>"}}
        {"type":"ai-title","aiTitle":"generated"}

        """, to: "session.jsonl")

        #expect(SessionInfo.read(transcript: path) == (title: "generated", model: "claude-opus-5-6-20261001"))
        #expect(SessionInfo.modelName("claude-opus-5-6-20261001") == "Opus 5.6")
        #expect(SessionInfo.modelName("claude-opus-4-20250514") == "Opus 4")
        #expect(SessionInfo.modelName("gpt-6") == "gpt-6")
    }

    @Test func branchOfARepositoryAndOfADetachedWorktree() throws {
        defer { try? FileManager.default.removeItem(at: root) }

        _ = try write("ref: refs/heads/feature/login\n", to: "app/.git/HEAD")
        _ = try write("0123456789abcdef0123456789abcdef01234567\n", to: "app/.git/worktrees/fix/HEAD")
        _ = try write("gitdir: ../app/.git/worktrees/fix\n", to: "fix/.git")
        _ = try write("", to: "plain/a.txt")

        #expect(SessionInfo.branch(cwd: root.path + "/app") == "feature/login")
        #expect(SessionInfo.branch(cwd: root.path + "/fix") == "0123456")
        #expect(SessionInfo.branch(cwd: root.path + "/plain") == nil)
    }

    @Test func repoFromSubdirectoryAndWorktreeAndNilOutsideGit() throws {
        defer { try? FileManager.default.removeItem(at: root) }

        _ = try write("ref: refs/heads/main\n", to: "app/.git/HEAD")
        _ = try write("", to: "app/Sources/a.swift")
        _ = try write("gitdir: \(root.path)/app/.git/worktrees/feature\n", to: "feature/.git")
        _ = try write("", to: "plain/a.txt")

        #expect(SessionInfo.repo(cwd: root.path + "/app/Sources") == "app")
        #expect(SessionInfo.repo(cwd: root.path + "/feature") == "app")
        #expect(SessionInfo.repo(cwd: root.path + "/plain") == nil)
    }
}
