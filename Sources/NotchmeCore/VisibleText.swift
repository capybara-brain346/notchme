/// Text from an agent, for a card: invisible and direction-changing characters show as escapes, so that a command
/// cannot look different from what runs. Display only: a reply keeps the text of the agent.
public func visibleText(_ text: String) -> String {
    var out = String.UnicodeScalarView()

    for scalar in text.unicodeScalars {
        let hidden = [.control, .lineSeparator, .paragraphSeparator].contains(scalar.properties.generalCategory)
            && scalar != "\n" && scalar != "\t"
            || scalar.properties.isDefaultIgnorableCodePoint && !Config.joiningScalars.contains { $0.contains(scalar.value) }

        if hidden {
            out.append(contentsOf: "\\u{\(String(scalar.value, radix: 16, uppercase: true))}".unicodeScalars)
        } else {
            out.append(scalar)
        }
    }

    return String(out)
}
