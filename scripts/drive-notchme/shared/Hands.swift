// Hands: the real pointer and keys.
import AppKit
import ApplicationServices

func mouse(_ type: CGEventType, _ point: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
}

/// In steps, as a hand does, so that hover sees the pointer enter and leave.
func movePointer(to end: CGPoint) {
    let start = CGEvent(source: nil)?.location ?? end
    let steps = 15

    for i in 1...steps {
        let t = Double(i) / Double(steps)
        mouse(.mouseMoved, CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t))
        pause(0.01)
    }
}

/// A click must never reach another app: check who owns the point first.
func click(_ what: String, at point: CGPoint) throws {
    movePointer(to: point)
    pause(0.2)

    var hit: AXUIElement?
    var owner: pid_t = 0
    AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit)
    if let hit { AXUIElementGetPid(hit, &owner) }
    try expect(owner == appPid, "\"\(what)\" is covered by another app, no click sent")

    mouse(.leftMouseDown, point)
    pause(0.05)
    mouse(.leftMouseUp, point)
}

/// Presses at `start` and releases at `end`; `atEnd` runs before the release. The same owner check as a click.
func drag(_ what: String, from start: CGPoint, to end: CGPoint, atEnd: () throws -> Void = {}) throws {
    movePointer(to: start)
    pause(0.2)

    var hit: AXUIElement?
    var owner: pid_t = 0
    AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(start.x), Float(start.y), &hit)
    if let hit { AXUIElementGetPid(hit, &owner) }
    try expect(owner == appPid, "\"\(what)\" is covered by another app, no drag sent")

    mouse(.leftMouseDown, start)
    pause(0.05)

    let steps = 15

    for i in 1...steps {
        let t = Double(i) / Double(steps)
        mouse(.leftMouseDragged, CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t))
        pause(0.01)
    }

    // Always releases: a held button would stay down after a failure.
    defer { mouse(.leftMouseUp, end) }
    try atEnd()
}

/// Clicks the button when it stops moving.
func clickButton(_ what: String, _ matches: (String) -> Bool) throws {
    var last: CGRect?
    let frame: CGRect = try waitFor("enabled button \"\(what)\"") {
        guard let button = find(role: kAXButtonRole, matches), button.isEnabled, let now = button.frame else { return nil }
        defer { last = now }
        return now == last ? now : nil
    }

    try click(what, at: CGPoint(x: frame.midX, y: frame.midY))
}

func clickButton(_ label: String) throws { try clickButton(label) { $0 == label } }

/// Scrolls the box under `point` to its end. The same owner check as a click.
func scrollDown(at point: CGPoint) throws {
    movePointer(to: point)
    pause(0.2)

    var hit: AXUIElement?
    var owner: pid_t = 0
    AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit)
    if let hit { AXUIElementGetPid(hit, &owner) }
    try expect(owner == appPid, "the box is covered by another app, no scroll sent")

    CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -2000, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
    pause(0.5)
}

/// Only to Notchme, and only when its text field has the focus.
func type(_ text: String) throws {
    let root = Element(ref: AXUIElementCreateApplication(appPid))
    _ = try waitFor("focus in the text field") { () -> Bool? in
        guard let focused = root.value(kAXFocusedUIElementAttribute) else { return nil }
        return Element(ref: focused as! AXUIElement).role == kAXTextFieldRole ? true : nil
    }

    for unit in text.utf16 {
        for down in [true, false] {
            let key = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
            key?.keyboardSetUnicodeString(stringLength: 1, unicodeString: [unit])
            key?.postToPid(appPid)
        }
        pause(0.02)
    }
}
