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

        #expect(SessionInfo.title(transcript: path) == "new name")
        #expect(SessionInfo.title(transcript: path + ".missing") == nil)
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
