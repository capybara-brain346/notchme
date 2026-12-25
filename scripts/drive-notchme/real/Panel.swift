// The Panel of the installed app, which also shows the user's own sessions: no button is pressed unless the open card
// or the button label carries the marker of a session that this script started.
import AppKit
import ApplicationServices
import Vision

let stateLabels = ["needs you", "working", "done", "failed", "stopped"]     // Theme.swift

struct Row {
    let element: Element
    let name: String
    let state: String
}

func buttons(_ label: String) -> [Element] {
    panelElements().filter { $0.role == kAXButtonRole && $0.labels.contains(label) }
}

func rows() -> [Row] {
    panelElements().filter { $0.role == kAXButtonRole }.compactMap { element in
        for label in element.labels {
            for state in stateLabels where label.hasSuffix(", \(state)") {
                return Row(element: element, name: String(label.dropLast(state.count + 2)), state: state)
            }
        }
        return nil
    }
}

func panelText() -> [String] {
    panelElements().filter { $0.role != kAXButtonRole }.flatMap(\.labels)
}

/// Text of the open card, a notice, or a card heading. Row labels are buttons, so they do not count.
func textShows(_ text: String) -> Bool { panelText().contains { $0.contains(text) } }

var panelIsOpen: Bool { !rows().isEmpty || textShows("No agent sessions") }

private var pointerBefore: CGPoint?
/// Set when hover did not open the Panel and a click on the strip did. Such a Panel gets no exit event either.
private(set) var openedByClick = false

/// Opens the Panel by hover, when no request holds it open. `closePanel` puts the pointer back.
func openPanel() throws {
    if panelIsOpen { return }

    let agents = ["Claude Code", "Codex", "Gemini CLI", "Antigravity CLI", "OpenCode", "Pi"]
    let strip = panelElements().first { element in element.labels.contains { label in agents.contains { label.hasPrefix($0 + ": ") } } }
    let screen = NSScreen.screens[0]
    let target = strip?.frame.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: screen.frame.midX, y: 5)

    if pointerBefore == nil { pointerBefore = CGEvent(source: nil)?.location }
    // Out first: hover needs the pointer to enter.
    movePointer(to: CGPoint(x: target.x, y: target.y + 200))
    movePointer(to: target)

    if (try? waitFor("hover", 1.5) { panelIsOpen ? true : nil }) == nil {
        // Only the strip, and only Notchme's: `click` checks the owner. It opens the Panel and nothing else.
        try click("strip", at: target)
        if !openedByClick { print("     NOTE: hover did not open the Panel; a click on the strip did") }
        openedByClick = true
    }
    _ = try waitFor("open Panel") { panelIsOpen ? true : nil }
    // With no exit events the Panel stays open, so the pointer can go back at once.
    if openedByClick { restorePointer() }
    pause(armDelay)
}

func restorePointer() {
    guard let back = pointerBefore else { return }

    movePointer(to: back)
    pointerBefore = nil
}

/// A Panel that hover opened closes when the pointer leaves. One that a click opened closes only when its content
/// shrinks away from the pointer: open our card, put the pointer at the bottom, and close the card again.
func closePanel() {
    guard openedByClick, panelIsOpen, let mine = started.first(where: { $0.row != nil })?.row?.element else {
        restorePointer()
        return
    }

    let before = CGEvent(source: nil)?.location
    mine.press()
    pause(armDelay)
    let bottom = panelElements().filter { $0.role != kAXWindowRole && $0.role != kAXGroupRole }.compactMap { $0.frame?.maxY }.max() ?? 0
    movePointer(to: CGPoint(x: NSScreen.screens[0].frame.midX, y: bottom - 2))
    mine.press()
    pause(Double(4))
    if let before { movePointer(to: before) }
    restorePointer()
}

// MARK: One session's rows and cards

extension Agent {
    /// The marker is in the work folder name, which is the repository name, and it starts each first prompt.
    func owns(_ name: String) -> Bool { name.contains(marker) || titles.contains(name) }

    var row: Row? { rows().first { owns($0.name) } }

    func findRow() throws -> Row? {
        try openPanel()
        refreshTitles()
        return row
    }

    @discardableResult
    func waitRow(_ state: String, _ limit: TimeInterval = agentWait) throws -> Row {
        try waitFor("row of \(marker) in state \(state)", limit) { try findRow().flatMap { $0.state == state ? $0 : nil } }
    }

    func waitNoRow(_ limit: TimeInterval = exitWait) throws {
        _ = try waitFor("row of \(marker) to go away", limit) { () -> Bool? in
            try openPanel()
            refreshTitles()
            return row == nil ? true : nil
        }
    }

    /// Opens this session's card until it shows `token`. A request holds the Panel open and selects the first one.
    func card(_ token: String, heading: String, _ limit: TimeInterval = agentWait) throws {
        _ = try waitFor("card \"\(heading)\" with \(token)", limit) { () -> Bool? in
            if textShows(token), textShows(heading) { return true }

            try openPanel()
            refreshTitles()

            if let row, row.state == "needs you" {
                row.element.press()
                pause(armDelay)
            }
            pause(0.5)
            return textShows(token) && textShows(heading) ? true : nil
        }
        pause(armDelay)
    }

    /// An answer button of the open card. `token` proves that the card is ours; check it again just before the press.
    func press(_ label: String, card token: String) throws {
        let button: Element = try waitFor("enabled button \"\(label)\"") {
            let found = buttons(label)
            return found.count == 1 && found[0].isEnabled ? found[0] : nil
        }
        try expect(textShows(token), "the open card does not show \(token): \"\(label)\" not pressed")
        button.press()
    }

    /// An option of a question: its label is "title" or "title, description".
    func choose(_ option: String, card token: String) throws {
        let button: Element = try waitFor("option \"\(option)\"") {
            panelElements().first { e in e.role == kAXButtonRole && e.labels.contains { $0 == option || $0.hasPrefix(option + ", ") } }
        }
        try expect(textShows(token), "the open card does not show \(token): \"\(option)\" not pressed")
        button.press()
        pause(0.3)
    }

    /// "Stop", "Kill" or "Clear" of this session's row.
    func rowAction(_ verb: String) throws -> Element {
        try openPanel()
        refreshTitles()
        guard let row else { throw Failure(text: "no row of \(marker)") }

        let found = buttons("\(verb) \(row.name)")
        try expect(found.count == 1, "\(found.count) buttons \"\(verb) \(row.name)\"")
        return found[0]
    }

    func pressRow(_ verb: String) throws {
        let button = try rowAction(verb)
        try expect(button.isEnabled, "\(verb) is disabled")
        button.press()
    }

    /// Opens the card of a session without a request, until it shows `text`. A press toggles the card.
    func openDetails(showing text: String) throws {
        _ = try waitFor("\"\(text)\" in the open card", 15) { () -> Bool? in
            if textShows(text) { return true }

            try openPanel()
            guard let row else { throw Failure(text: "no row of \(marker)") }

            row.element.press()
            pause(1.5)
            return textShows(text) ? true : nil
        }
    }

    /// The words on screen in this session's row: its activity and time are not in the accessibility label.
    func rowText(_ capture_: String) throws -> String {
        try openPanel()
        refreshTitles()
        guard let frame = row?.element.frame else { throw Failure(text: "no row of \(marker)") }

        return try ocr(try capture(capture_), crop: frame)
    }
}

/// Text in the part `crop` (screen coordinates) of a capture of the Panel window.
func ocr(_ path: String, crop: CGRect) throws -> String {
    let bounds = try panelWindow().bounds
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Failure(text: "cannot read \(path)") }

    let scale = CGFloat(image.width) / bounds.width
    let part = crop.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
    let rect = CGRect(x: part.minX * scale, y: part.minY * scale, width: part.width * scale, height: part.height * scale)
    guard let cut = image.cropping(to: rect) else { throw Failure(text: "row is outside the Panel window") }

    let request = VNRecognizeTextRequest()
    request.usesLanguageCorrection = false
    request.recognitionLanguages = ["en-US"]
    try VNImageRequestHandler(cgImage: cut).perform([request])
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
}
