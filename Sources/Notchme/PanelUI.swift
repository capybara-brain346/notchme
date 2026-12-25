import SwiftUI
import NotchmeCore

/// State the SwiftUI views share with the PanelController.
@MainActor
final class PanelUI: ObservableObject {
    /// The two visible parts; body is the strip or the expanded body. The window is transparent beside them, so each tracks hover itself.
    enum Area { case notch, body }

    @Published private(set) var hovering = false
    @Published var selected: String?                  // session whose card is open
    @Published private(set) var opened = false        // held open for a pending request
    @Published private(set) var dragging = false      // the user moves the Panel to another edge: nothing of it shows
    @Published var geometry = NotchGeometry.current()

    var expanded: Bool { hovering || opened }

    /// Whether the pointer is on the black right now; the PanelController knows.
    var pointerInside: () -> Bool = { false }

    /// Lines about agents that cannot work; the AppDelegate knows. Reads files: ask once per open.
    var notices: () -> [String] = { [] }

    private var areas: Set<Area> = []
    private var collapseTask: Task<Void, Never>?
    private var collapseAt: ContinuousClock.Instant?   // set while a collapse is pending

    /// Closes a Panel that hover opened; one that a request holds open shows again after the drop.
    func startDrag() {
        dragging = true
        collapseTask?.cancel()
        collapseAt = nil
        areas = []
        hovering = false
    }

    func endDrag() {
        dragging = false
    }

    /// Counted per area: the enter of one can arrive before the exit of the other.
    func setHover(_ area: Area, _ inside: Bool) {
        guard !dragging else { return }

        guard inside else {
            areas.remove(area)
            if areas.isEmpty { collapse(after: Config.hoverCollapseDelay) }
            return
        }

        areas.insert(area)
        collapseTask?.cancel()
        collapseAt = nil

        // A new open starts with no card. Cleared here, not on close: the closing body must not change.
        if !expanded { selected = nil }
        // Called on each pointer move: publish only a change.
        if !hovering { hovering = true }
    }

    /// The content moved out from under the pointer.
    func pointerLeft() {
        areas = []
        collapse(after: Config.shrinkCollapseDelay)
    }

    /// Keeps the latest deadline: SwiftUI can also report a shrink as an exit, which has the short delay.
    private func collapse(after delay: TimeInterval) {
        guard hovering else { return }

        let deadline = max(collapseAt ?? .now, .now + .seconds(delay))
        collapseAt = deadline
        collapseTask?.cancel()
        collapseTask = Task {
            try? await Task.sleep(until: deadline, clock: .continuous)
            guard !Task.isCancelled else { return }

            collapseAt = nil
            // The pointer can be back with no new enter: SwiftUI did not see it leave.
            if !pointerInside() { hovering = false }
        }
    }

    /// Row click. Closing puts a pending request aside.
    func toggle(_ session: String, hasRequest: Bool) {
        let closing = selected == session
        selected = closing ? nil : session

        if hasRequest { opened = !closing }
    }

    /// A request arrived or went away. Never swaps the card the user is answering.
    func requestsChanged(from old: [UUID], to requests: [PendingRequest]) {
        if opened, requests.contains(where: { $0.event.session == selected }) { return }

        if let added = requests.first(where: { !old.contains($0.id) }) {
            selected = added.event.session
            opened = true
        } else if opened {
            if let next = requests.first { selected = next.event.session }
            opened = !requests.isEmpty
        }
    }
}
