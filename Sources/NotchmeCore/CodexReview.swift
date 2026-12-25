import Foundation

/// Reads a Codex rollout: does an automatic reviewer decide the approvals of the current turn?
/// notch-hook compiles this file too (a symlink in its folder): it must need only Foundation.
enum CodexReview {
    /// false on any doubt (no file, no record, unreadable record, unknown value): then the user is asked.
    static func isAutomatic(rollout path: String, tailBytes: Int, reviewers: Set<String>) -> Bool {
        guard let file = FileHandle(forReadingAtPath: path) else { return false }
        defer { try? file.close() }

        guard let size = try? file.seekToEnd(),
              (try? file.seek(toOffset: size - min(size, UInt64(tailBytes)))) != nil,
              let tail = try? file.readToEnd() else { return false }

        // Newest first: the last turn_context record is the one of the current turn.
        for line in tail.split(separator: 0x0A).reversed() where line.range(of: Data("turn_context".utf8)) != nil {
            // A record that is cut or half written must not let an older one answer.
            guard let record = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else { return false }
            // Another record can only mention the name.
            guard record["type"] as? String == "turn_context" else { continue }

            let reviewer = (record["payload"] as? [String: Any])?["approvals_reviewer"] as? String

            return reviewer.map(reviewers.contains) ?? false
        }

        return false
    }
}
