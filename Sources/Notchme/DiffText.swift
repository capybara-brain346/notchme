import SwiftUI
import NotchmeCore

/// Each change as its removed lines in red with "-", then its added lines in green with "+".
func diffText(_ changes: [Change]) -> AttributedString {
    var out = AttributedString()

    func add(_ line: String, _ color: Color) {
        var part = AttributedString(out.characters.isEmpty ? line : "\n" + line)
        part.foregroundColor = color
        out += part
    }

    for change in changes {
        if let note = change.note { add(visibleText(note), Theme.secondary) }

        for (text, sign, color) in [(change.removed, "- ", Theme.red), (change.added, "+ ", Theme.green)] {
            // Before the split: a lone CR must show, not end a line.
            guard let text = text.map(visibleText) else { continue }

            // An empty text still shows: writing nothing to a file is a change.
            let lines = text.isEmpty ? ["(empty)"] : text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
            for line in lines { add(sign + line, color) }
        }
    }

    return out
}
