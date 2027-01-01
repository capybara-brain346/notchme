import Testing
import Foundation
@testable import NotchmeCore

struct InstallerTests {
    let home: URL

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-installer-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    func make(_ dir: String, file: String? = nil, text: String = "") throws -> URL {
        let d = home.appendingPathComponent(dir)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let f = d.appendingPathComponent(file ?? "x")
        if file != nil { try text.write(to: f, atomically: true, encoding: .utf8) }
        return f
    }

    func json(_ url: URL) throws -> NSDictionary {
        try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! NSDictionary
    }

    @Test func claudeKeepsUserHooksAndRoundTrips() throws {
        let user = #"{"model":"opus","hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo user"}]}]}}"#
        let file = try make(".claude", file: "settings.json", text: user)
        let original = try json(file)

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        let hooks = try #require(json(file)["hooks"] as? [String: Any])
        #expect((hooks["PreToolUse"] as? [Any])?.count == 2)
        #expect(hooks["SessionEnd"] != nil)
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains("--source claude --block"))
        #expect(FileManager.default.fileExists(atPath: file.path + ".notchme-backup"))

        #expect(Installer.installAll(home: home)["claude"] == .unchanged)

        #expect(Installer.uninstallAll(home: home)["claude"] == .removed)
        #expect(try json(file) == original)
    }

    @Test func claudeAddsTheTurnEndHooksAndDropsAnOldEntryOfOurs() throws {
        let old = #"{"hooks":{"PreCompact":[{"matcher":"","hooks":[{"type":"command","command":"/old/notch-hook --source claude"}]}]}}"#
        let file = try make(".claude", file: "settings.json", text: old)

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        let hooks = try #require(json(file)["hooks"] as? [String: Any])
        #expect(hooks["StopFailure"] != nil)
        #expect(hooks["Interrupt"] != nil)
        #expect(hooks["PreCompact"] == nil)
    }

    @Test func theThemeSkillFollowsTheHooksAndTheThemeFileStays() throws {
        _ = try make(".claude", file: "settings.json", text: "{}")
        let theme = try make(".config/notchme", file: "theme.json", text: "{}")
        let skill = home.appendingPathComponent(Config.claudeThemeSkillPath)
        let yes = [Config.claudeThemeSkillPath: true, Config.themeSkillPath: true]
        let atStart = Installer.installAll(home: home, skills: yes)

        #expect(try String(contentsOf: skill, encoding: .utf8) == ThemeSkill.text)
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(Config.themeSkillPath).path))
        #expect(Installer.installAll(home: home, skills: yes)["claude"] == .unchanged)

        try FileManager.default.removeItem(at: skill)
        #expect(Installer.repair(atStart, home: home, skills: yes)["claude"] == .installed)
        #expect(FileManager.default.fileExists(atPath: skill.path))

        #expect(Installer.uninstallAll(home: home)["claude"] == .removed)
        #expect(!FileManager.default.fileExists(atPath: skill.deletingLastPathComponent().path))
        #expect(FileManager.default.fileExists(atPath: theme.path))
    }

    @Test func anAgentOtherThanClaudeCodeGetsTheSharedThemeSkill() throws {
        let skill = home.appendingPathComponent(Config.themeSkillPath)
        let yes = [Config.themeSkillPath: true]

        _ = Installer.installAll(home: home, skills: yes)
        #expect(!FileManager.default.fileExists(atPath: skill.path))

        _ = try make(".codex")
        let atStart = Installer.installAll(home: home, skills: yes)
        #expect(try String(contentsOf: skill, encoding: .utf8) == ThemeSkill.text)
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(".claude").path))

        try FileManager.default.removeItem(at: skill)
        _ = Installer.repair(atStart, home: home, skills: yes)
        #expect(FileManager.default.fileExists(atPath: skill.path))

        _ = Installer.uninstallAll(home: home)
        #expect(!FileManager.default.fileExists(atPath: skill.deletingLastPathComponent().path))
    }

    @Test func aSkillOfTheUserStaysAndDoesNotFailTheHooks() throws {
        _ = try make(".claude", file: "settings.json", text: "{}")
        let skill = try make(".claude/skills/notchme-theme", file: "SKILL.md", text: "mine")

        #expect(Installer.installAll(home: home, skills: [Config.claudeThemeSkillPath: true])["claude"] == .installed)
        #expect(Installer.uninstallAll(home: home)["claude"] == .removed)
        #expect(try String(contentsOf: skill, encoding: .utf8) == "mine")
    }

    @Test func aThemeSkillFileNeedsItsOwnYes() throws {
        _ = try make(".claude", file: "settings.json", text: "{}")
        _ = try make(".codex")
        let claude = home.appendingPathComponent(Config.claudeThemeSkillPath)
        let shared = home.appendingPathComponent(Config.themeSkillPath)

        let atStart = Installer.installAll(home: home)
        _ = Installer.repair(atStart, home: home)
        #expect(!FileManager.default.fileExists(atPath: claude.path))
        #expect(!FileManager.default.fileExists(atPath: shared.path))

        let pending = Installer.pendingSkills(atStart, skills: [:])
        #expect(pending.map(\.path) == [Config.claudeThemeSkillPath, Config.themeSkillPath])
        #expect(pending.map(\.sources) == [["claude"], ["codex"]])

        let yes = [Config.themeSkillPath: true]
        _ = Installer.installAll(home: home, skills: yes)
        #expect(FileManager.default.fileExists(atPath: shared.path))
        #expect(!FileManager.default.fileExists(atPath: claude.path))
        #expect(Installer.pendingSkills(atStart, skills: yes).map(\.path) == [Config.claudeThemeSkillPath])

        // An older version wrote the file without a question: it stays until the answer is no.
        let old = try make(".claude/skills/notchme-theme", file: "SKILL.md", text: Config.fileMarker)
        _ = Installer.installAll(home: home)
        #expect(FileManager.default.fileExists(atPath: old.path))
        _ = Installer.installAll(home: home, skills: [Config.claudeThemeSkillPath: false])
        #expect(!FileManager.default.fileExists(atPath: old.path))
    }

    @Test func repairBringsBackARemovedHookAndKeepsTheUsersOwn() throws {
        let file = try make(".claude", file: "settings.json", text: "{}")
        let atStart = Installer.installAll(home: home)

        // Another program replaces our Stop entry with its own.
        var root = try json(file) as! [String: Any]
        var hooks = root["hooks"] as! [String: Any]
        hooks["Stop"] = [["hooks": [["type": "command", "command": "echo user"]]]]
        root["hooks"] = hooks
        try JSONSerialization.data(withJSONObject: root).write(to: file)

        #expect(Installer.repair(atStart, home: home)["claude"] == .installed)

        let repaired = try String(contentsOf: file, encoding: .utf8)
        #expect((try json(file)["hooks"] as? [String: [Any]])?["Stop"]?.count == 2)
        #expect(repaired.contains("echo user"))

        // Nothing to repair: the file is not written again.
        #expect(Installer.repair(atStart, home: home)["claude"] == .unchanged)

        // Another program can be in the middle of a write.
        try Data().write(to: file)
        #expect(Installer.repair(atStart, home: home) == atStart)
        #expect(try Data(contentsOf: file).isEmpty)
    }

    @Test func invalidJSONIsRefusedAndUntouched() throws {
        let file = try make(".claude", file: "settings.json", text: "{ \"hooks\": // comment\n")

        guard case .failed = Installer.installAll(home: home)["claude"] else {
            Issue.record("expected .failed")
            return
        }

        #expect(try String(contentsOf: file, encoding: .utf8) == "{ \"hooks\": // comment\n")
    }

    @Test func symlinkedConfigStaysASymlink() throws {
        let real = try make("dotfiles", file: "settings.json", text: "{}")
        let dir = try make(".claude").deletingLastPathComponent()
        let link = dir.appendingPathComponent("settings.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != nil)
        #expect(try String(contentsOf: real, encoding: .utf8).contains(Config.hookMarker))
    }

    /// Codex trusts a hook by its position, so a start of the app must not move our entry.
    @Test func codexKeepsThePositionAndReadsTheTrust() throws {
        let file = try make(".codex", file: "config.toml").deletingLastPathComponent().appendingPathComponent("hooks.json")
        #expect(Installer.installAll(home: home)["codex"] == .installed)
        #expect(!CodexTrust.isTrusted(home: home))

        // Codex warns about a longer timeout on these two events.
        let written = try #require(json(file)["hooks"] as? [String: [[String: Any]]])
        let timeouts = ["SessionEnd", "Interrupt", "Stop"].map { (written[$0]?.first?["hooks"] as? [[String: Any]])?.first?["timeout"] as? Int }
        #expect(timeouts == [Config.codexCappedHookTimeout, Config.codexCappedHookTimeout, Config.nonBlockingHookTimeout])

        // The user adds a group after ours.
        var root = try json(file) as! [String: Any]
        var hooks = root["hooks"] as! [String: Any]
        hooks["Stop"] = hooks["Stop"] as! [Any] + [["hooks": [["type": "command", "command": "echo user"]]]]
        root["hooks"] = hooks
        try JSONSerialization.data(withJSONObject: root).write(to: file)

        #expect(Installer.installAll(home: home)["codex"] == .unchanged)

        // One record for each group of ours: PreToolUse has two.
        let records = hooks.flatMap { event, groups in
            let name = event.replacing(#/([a-z])([A-Z])/#) { "\($0.1)_\($0.2)" }.lowercased()
            let ours = (groups as! [Any]).indices.filter { JSONHooks.isOurs((groups as! [Any])[$0]) }

            return ours.map { "[hooks.state.\"\(file.path):\(name):\($0):0\"]\ntrusted_hash = \"sha256:abc\"\n" }
        }
        let config = file.deletingLastPathComponent().appendingPathComponent("config.toml")
        try records.joined(separator: "\n").write(to: config, atomically: true, encoding: .utf8)

        #expect(CodexTrust.isTrusted(home: home))

        try records.dropLast().joined(separator: "\n").write(to: config, atomically: true, encoding: .utf8)
        #expect(!CodexTrust.isTrusted(home: home))
    }

    /// An install from before the question hook: its group stays at its position, and Codex must trust the new one.
    @Test func codexUpgradeAddsTheQuestionGroupAndAsksForTrustAgain() throws {
        let file = try make(".codex", file: "config.toml").deletingLastPathComponent().appendingPathComponent("hooks.json")
        #expect(Installer.installAll(home: home)["codex"] == .installed)

        var root = try json(file) as! [String: Any]
        var hooks = root["hooks"] as! [String: Any]
        let plain = (hooks["PreToolUse"] as! [NSDictionary])[0]
        let user: NSDictionary = ["hooks": [["type": "command", "command": "echo user"]]]
        hooks["PreToolUse"] = [plain, user]
        root["hooks"] = hooks
        try JSONSerialization.data(withJSONObject: root).write(to: file)

        let config = file.deletingLastPathComponent().appendingPathComponent("config.toml")
        let records = hooks.keys.map { event in
            let name = event.replacing(#/([a-z])([A-Z])/#) { "\($0.1)_\($0.2)" }.lowercased()
            return "[hooks.state.\"\(file.path):\(name):0:0\"]\ntrusted_hash = \"sha256:abc\"\n"
        }
        try records.joined(separator: "\n").write(to: config, atomically: true, encoding: .utf8)

        #expect(Installer.installAll(home: home)["codex"] == .installed)

        let groups = try #require((json(file)["hooks"] as? [String: [NSDictionary]])?["PreToolUse"])
        #expect(Array(groups.prefix(2)) == [plain, user])
        #expect(groups.count == 3 && groups.last?["matcher"] as? String == Config.codexQuestionTool)
        let handler = (groups.last?["hooks"] as? [[String: Any]])?.first
        #expect((handler?["command"] as? String)?.hasSuffix("--source codex --block") == true)
        #expect(handler?["timeout"] as? Int == Config.blockingHookTimeout)
        #expect(!CodexTrust.isTrusted(home: home))

        #expect(Installer.installAll(home: home)["codex"] == .unchanged)
        #expect(Installer.uninstallAll(home: home)["codex"] == .removed)
        #expect((try json(file)["hooks"] as? [String: [NSDictionary]]) == ["PreToolUse": [user]])
    }

    @Test func geminiTimeoutsAreInMilliseconds() throws {
        let file = try make(".gemini", file: "settings.json", text: "{}")
        #expect(Installer.installAll(home: home)["gemini"] == .installed)

        let hooks = try #require(json(file)["hooks"] as? [String: [[String: Any]]])
        let handler = try #require(hooks["BeforeTool"]?.first?["hooks"] as? [[String: Any]])
        #expect(handler.first?["timeout"] as? Int == Config.nonBlockingHookTimeout * 1000)
    }

    @Test func antigravityAddsItsGroupNextToTheOtherOnes() throws {
        let user = #"{"cmux":{"Stop":[{"type":"command","command":"echo cmux"}]}}"#
        let file = try make(".gemini/config", file: "hooks.json", text: user)
        _ = try make(".gemini/antigravity-cli")
        let original = try json(file)

        #expect(Installer.installAll(home: home)["antigravity"] == .installed)
        #expect(Installer.installAll(home: home)["antigravity"] == .unchanged)

        let root = try #require(json(file) as? [String: [String: [[String: Any]]]])
        #expect(root["cmux"] as NSDictionary? == original["cmux"] as? NSDictionary)
        #expect(root["notchme"]?["Stop"]?.first?["type"] as? String == "command")
        #expect(root["notchme"]?["PreInvocation"]?.first?["timeout"] as? Int == Config.nonBlockingHookTimeout)
        #expect(root["notchme"]?["PreToolUse"]?.first?["hooks"] != nil)

        #expect(Installer.uninstallAll(home: home)["antigravity"] == .removed)
        #expect(try json(file) == original)
    }

    @Test func grokInstallsItsHooksNextToUserHooksAndRoundTrips() throws {
        let user = #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo user"}]}]}}"#
        let file = try make(".grok/hooks", file: "notchme.json", text: user)
        let other = try make(".grok/hooks", file: "cmux.json",
                             text: #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo cmux"}]}]}}"#)
        let original = try json(file)
        let originalOther = try json(other)

        #expect(Installer.installAll(home: home)["grok"] == .installed)

        let hooks = try #require(json(file)["hooks"] as? [String: [NSDictionary]])
        let expected = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse",
                        "PostToolUseFailure", "PermissionDenied", "Notification", "Stop", "StopFailure",
                        "StopCancelled", "SubagentStart", "SubagentStop"]
        #expect(Set(hooks.keys) == Set(expected))
        #expect(hooks["Stop"]?.count == 2)

        for name in expected {
            let group = try #require(hooks[name]?.first(where: { JSONHooks.isOurs($0) }), "\(name)")
            let handler = try #require((group["hooks"] as? [[String: Any]])?.first)
            let command = try #require(handler["command"] as? String)
            let timeout = try #require(handler["timeout"] as? Int)

            if name == "PreToolUse" {
                #expect(command.hasSuffix("--source grok --block"))
                #expect(timeout == Config.blockingHookTimeout)
            } else {
                #expect(command.hasSuffix("--source grok"))
                #expect(!command.contains("--block"))
                #expect(timeout == Config.nonBlockingHookTimeout)
            }
        }

        #expect(Installer.installAll(home: home)["grok"] == .unchanged)
        #expect(try json(other) == originalOther)

        #expect(Installer.uninstallAll(home: home)["grok"] == .removed)
        #expect(try json(file) == original)
        #expect(try json(other) == originalOther)
    }

    @Test func theOpenCodePluginOfAnOlderVersionIsRemovedWithItsFolder() throws {
        let file = try make(".config/opencode/plugins/notchme", file: "tui.ts", text: Config.fileMarker + "\nexport default {}\n")

        #expect(Installer.installAll(home: home)["opencode"] == .installed)
        #expect(!FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
        #expect(Installer.uninstallAll(home: home)["opencode"] == .removed)
    }

    @Test func ourFileIsWrittenAndRemovedButAForeignOneStays() throws {
        let contents = Config.fileMarker + "\nexport default 1\n"
        let spec = InstallSpec(source: "sample", detect: ".sample", path: ".sample/ext/notchme/index.ts", format: .file(contents))
        let folder = home.appendingPathComponent(".sample/ext/notchme")
        let file = folder.appendingPathComponent("index.ts")
        _ = try make(".sample")

        #expect(Installer.run([spec], home: home, install: true)["sample"] == .installed)
        #expect(Installer.run([spec], home: home, install: true)["sample"] == .unchanged)
        #expect(try String(contentsOf: file, encoding: .utf8) == contents)
        #expect(Installer.run([spec], home: home, install: false)["sample"] == .removed)
        #expect(!FileManager.default.fileExists(atPath: folder.path))

        _ = try make(".sample/ext/notchme", file: "index.ts", text: "the user's file")

        for install in [true, false] {
            guard case .failed = Installer.run([spec], home: home, install: install)["sample"] else {
                Issue.record("expected .failed")
                return
            }
        }
        #expect(try String(contentsOf: file, encoding: .utf8) == "the user's file")
    }
}
