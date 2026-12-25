// Eyes: the accessibility tree and window captures.
import AppKit
import ApplicationServices

/// The Notchme under test.
var appPid: pid_t = 0
var captureDir = ".build/drive-notchme"

struct Failure: Error { let text: String }

func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

func waitFor<T>(_ what: String, _ limit: TimeInterval = waitLimit, _ find: () throws -> T?) throws -> T {
    let end = Date().addingTimeInterval(limit)

    while Date() < end {
        if let found = try find() { return found }
        pause(0.1)
    }
    throw Failure(text: "no \(what) after \(Int(limit)) s")
}

func expect(_ ok: Bool, _ text: String) throws {
    if !ok { throw Failure(text: text) }
}

struct Element {
    let ref: AXUIElement

    func value(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(ref, name as CFString, &value) == .success ? value : nil
    }

    var role: String { value(kAXRoleAttribute) as? String ?? "" }
    var children: [Element] { (value(kAXChildrenAttribute) as? [AXUIElement] ?? []).map(Element.init) }
    var isEnabled: Bool { value(kAXEnabledAttribute) as? Bool ?? true }

    var labels: [String] {
        [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { value($0) as? String }.filter { !$0.isEmpty }
    }

    var frame: CGRect? {
        guard let p = value(kAXPositionAttribute), let s = value(kAXSizeAttribute) else { return nil }

        var origin = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &origin)
        AXValueGetValue(s as! AXValue, .cgSize, &size)
        return CGRect(origin: origin, size: size)
    }

    func press() { AXUIElementPerformAction(ref, kAXPressAction as CFString) }

    var tree: [Element] { [self] + children.flatMap(\.tree) }
}

/// Every element of the Panel. The menu bar item is not a window.
func panelElements() -> [Element] {
    let root = Element(ref: AXUIElementCreateApplication(appPid))
    let windows = (root.value(kAXWindowsAttribute) as? [AXUIElement] ?? []).map(Element.init)

    return (windows.isEmpty ? root.children.filter { $0.role == kAXWindowRole } : windows).flatMap(\.tree)
}

func find(role: String? = nil, _ matches: (String) -> Bool) -> Element? {
    panelElements().first { (role == nil || $0.role == role) && $0.labels.contains(where: matches) }
}

func shows(_ text: String) throws {
    _ = try waitFor("text \"\(text)\" in the Panel") { find { $0.contains(text) } }
}

/// The window of the Panel: the large one; the menu bar item is the other one.
func panelWindow() throws -> (id: Int, bounds: CGRect) {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let bounds = { (w: [String: Any]) in
        CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary) ?? .zero
    }
    let panel = windows.filter { $0[kCGWindowOwnerPID as String] as? Int32 == appPid }.max { bounds($0).height < bounds($1).height }

    guard let panel, let id = panel[kCGWindowNumber as String] as? Int else { throw Failure(text: "no Panel window to capture") }
    return (id, bounds(panel))
}

@discardableResult
func capture(_ name: String) throws -> String {
    let path = "\(captureDir)/\(name).png"
    let tool = Process()
    tool.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    tool.arguments = ["-x", "-o", "-l", "\(try panelWindow().id)", path]
    try tool.run()
    tool.waitUntilExit()
    try expect(tool.terminationStatus == 0, "screencapture failed")
    return path
}
