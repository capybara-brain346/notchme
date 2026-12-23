import Foundation

/// The event stream of the OpenCode service: one JSON object in each "data:" line. Comment lines are heartbeats.
/// Only "\n" ends a line: the JSON can hold the other line separators of Unicode, so `AsyncBytes.lines` is not usable.
public struct SSEParser: Sendable {
    private static let prefix = Array("data:".utf8)
    private var line = Data()

    public init() {}

    /// The event that this byte completes, if any.
    public mutating func push(_ byte: UInt8) -> JSON? {
        guard byte == 0x0A else {
            // A longer line is cut, then fails to parse.
            if line.count < Config.socketMaxMessageBytes { line.append(byte) }
            return nil
        }

        defer { line.removeAll(keepingCapacity: true) }
        guard line.starts(with: Self.prefix) else { return nil }

        return JSON.parse(line.dropFirst(Self.prefix.count))
    }
}
