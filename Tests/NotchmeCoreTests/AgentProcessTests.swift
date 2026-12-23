import Testing
@testable import NotchmeCore

@Suite struct AgentProcessTests {
    @Test func desktopSessionURLAcceptsOnlyDesktopIds() {
        func url(_ id: String) -> String? {
            AgentProcess(term: [Config.claudeDesktopSessionKey: id]).desktopSessionURL?.absoluteString
        }

        #expect(url("local_4609c317-bd48") == "claude://claude.ai/epitaxy/local_4609c317-bd48")
        #expect(url("local_x/../../settings") == nil)
        #expect(AgentProcess().desktopSessionURL == nil)
    }
}
