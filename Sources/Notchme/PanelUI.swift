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
    @Published var geometry = NotchGeometry.current()

    var expanded: Bool { hovering || opened }

    private var areas: Set<Area> = []
    private var collapseTask: Task<Void, Never>?

    /// Counted per area: the enter of one can arrive before the exit of the other.
    func setHover(_ area: Area, _ inside: Bool) {
        if inside { areas.insert(area) } else { areas.remove(area) }
        updateHover()
    }

    func pointerLeft() {
        areas = []
        updateHover()
    }

    private func updateHover() {
        collapseTask?.cancel()
        if !areas.isEmpty { hovering = true; return }

        collapseTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(Config.hoverCollapseDelay * 1_000_000_000))
            if !Task.isCancelled { hovering = false }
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
