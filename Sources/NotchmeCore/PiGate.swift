import Foundation

/// Which Pi tool calls need an approval. Pi has no permission prompts of its own.
public enum PiGate: String, CaseIterable, Sendable {
    case off, dangerous, writes, all

    public var label: String {
        switch self {
        case .off: "Off"
        case .dangerous: "Dangerous commands"
        case .writes: "Commands and file changes"
        case .all: "Every tool"
        }
    }

    /// The choice from the status menu.
    public static var current: PiGate {
        UserDefaults.standard.string(forKey: Config.piGateKey).flatMap(PiGate.init) ?? Config.piGateDefault
    }

    /// `tool` is the name after the Adapter's alias table ("Bash", "Edit", "Write").
    public func asks(_ tool: String, _ input: JSON?) -> Bool {
        switch self {
        case .off: false
        case .dangerous: tool == "Bash" && Self.isDangerous(input?["command"]?.string ?? "")
        case .writes: Config.piWriteTools.contains(tool)
        case .all: true
        }
    }

    static func isDangerous(_ command: String) -> Bool {
        Config.dangerousCommands.contains { command.range(of: $0, options: .regularExpression) != nil }
    }
}
