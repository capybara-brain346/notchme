/// One piece of text that an edit request removes and adds.
public struct Change: Equatable, Sendable {
    public var removed: String?
    public var added: String?
    public var note: String?          // "Edit 1 of 2", "Replaces every match"
}

/// Takes the text of an edit request out of its input, so that the card can draw it as a diff.
/// All that it does not take stays in `rest` and shows as "name: value": nothing hides.
enum EditDiff {
    static func split(_ tool: String?, _ input: JSON?) -> (changes: [Change], rest: JSON?) {
        // Only edit tools: another tool's "content" is not a file change.
        guard let tool, Config.editTools.contains(tool), var rest = input?.object else { return ([], input) }

        var changes = take(&rest).map { [$0] } ?? []
        let list = rest["edits"]?.array ?? []
        let edits = list.enumerated().compactMap { index, edit -> Change? in
            guard var fields = edit.object, var change = take(&fields) else { return nil }

            let number = list.count > 1 ? "Edit \(index + 1) of \(list.count)" : nil
            let notes = [number, change.note, HookPayload.fields(.object(fields))].compactMap { $0 }
            change.note = notes.isEmpty ? nil : notes.joined(separator: "\n")

            return change
        }

        // All or none: with one edit of an unknown shape the whole list stays a field.
        if !edits.isEmpty, edits.count == list.count {
            changes += edits
            rest["edits"] = nil
        }

        return (changes, .object(rest))
    }

    /// Claude's keys, then Pi's. A value that is not a string is left where it is.
    private static func take(_ fields: inout [String: JSON]) -> Change? {
        func text(_ keys: [String]) -> String? {
            guard let key = keys.first(where: { fields[$0]?.string != nil }) else { return nil }

            return fields.removeValue(forKey: key)?.string
        }

        let removed = text(["old_string", "oldText"])
        let added = text(["new_string", "newText", "content", "new_source"])
        guard removed != nil || added != nil else { return nil }

        var change = Change(removed: removed, added: added)

        if let all = fields["replace_all"]?.bool {
            fields["replace_all"] = nil
            if all { change.note = "Replaces every match" }
        }

        return change
    }
}
