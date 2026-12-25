// One line per sheet id.
import Foundation

private(set) var failures = 0

/// Runs one check. A pass is for every part of the expected result; `partial` names what was not checked.
@discardableResult
func check(_ ids: String, partial: String? = nil, _ body: () throws -> Void) -> Bool {
    do {
        try body()
        note(ids, partial == nil ? "PASS" : "PARTIAL", partial ?? "")
        return true
    } catch {
        failures += 1
        _ = try? capture("\(ids.replacingOccurrences(of: " ", with: "+"))-FAILED")
        note(ids, "FAILED", (error as? Failure)?.text ?? "\(error)")
        // Else the next prompt waits behind a turn or a prompt that the failed check left.
        started.filter { $0.pty.isRunning }.forEach { $0.pty.key("\u{1b}") }
        pause(2)
        return false
    }
}

func note(_ ids: String, _ result: String, _ text: String) {
    for id in ids.split(separator: " ") {
        let line = "\(result.padding(toLength: 7, withPad: " ", startingAt: 0)) \(id) \(text)"
        print(line)

        if let file = FileHandle(forWritingAtPath: "\(captureDir)/results.txt") {
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: Data((line + "\n").utf8))
            try? file.close()
        }
    }
}
