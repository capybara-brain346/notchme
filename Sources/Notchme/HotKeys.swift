import SwiftUI
import Carbon.HIToolbox
import NotchmeCore

/// Global shortcuts for one card at a time. Carbon hot keys need no Accessibility permission.
@MainActor
private final class HotKeys {
    static let shared = HotKeys()

    private var owner: UUID?
    private var refs: [EventHotKeyRef] = []
    private var actions: [UInt32: () -> Void] = [:]
    private var pressed: Set<UInt32> = []
    private var installed = false

    func register(owner: UUID, _ keys: [(Config.Shortcut, () -> Void)]) {
        unregister()

        // Control-Option is the VoiceOver modifier: its own commands must not answer a card.
        guard !NSWorkspace.shared.isVoiceOverEnabled else { return }

        install()
        self.owner = owner

        for (index, (shortcut, action)) in keys.enumerated() {
            let id = EventHotKeyID(signature: 0x4E74_4D65, id: UInt32(index))     // "NtMe"
            var ref: EventHotKeyRef?

            guard RegisterEventHotKey(shortcut.keyCode, Config.shortcutModifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr,
                  let ref else { continue }

            refs.append(ref)
            actions[id.id] = action
        }
    }

    /// Nothing happens when another card holds the keys by now.
    func unregister(owner: UUID) {
        if self.owner == owner { unregister() }
    }

    private func unregister() {
        for ref in refs { UnregisterEventHotKey(ref) }
        (owner, refs, actions, pressed) = (nil, [], [:], [])
    }

    /// Acts on the release of a key that went down while registered: once per press, never by key repeat.
    fileprivate func handle(_ id: UInt32, released: Bool) {
        if !released {
            pressed.insert(id)
        } else if pressed.remove(id) != nil {
            actions[id]?()
        }
    }

    private func install() {
        guard !installed else { return }

        let kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }

        installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let (number, released) = (id.id, GetEventKind(event) == UInt32(kEventHotKeyReleased))
            // Carbon calls on the main thread.
            MainActor.assumeIsolated { HotKeys.shared.handle(number, released: released) }

            return noErr
        }, kinds.count, kinds, nil, nil) == noErr
    }
}

/// Allow, Deny and Always allow by keyboard, only while this permission card is open and can be answered.
struct PermissionHotKeys: ViewModifier {
    let request: PendingRequest
    @ObservedObject var store: Store
    @EnvironmentObject private var ui: PanelUI
    let deny: () -> Decision

    func body(content: Content) -> some View {
        content
            // A change of the requests: off at once, on again after the same delay as for a click.
            .task(id: store.requests.map(\.id)) {
                HotKeys.shared.unregister(owner: request.id)
                guard request.event.canAnswer else { return }

                try? await Task.sleep(for: .seconds(Config.requestArmDelay))
                if !Task.isCancelled { HotKeys.shared.register(owner: request.id, keys) }
            }
            .onDisappear { HotKeys.shared.unregister(owner: request.id) }
    }

    private var keys: [(Config.Shortcut, () -> Void)] {
        var keys = [(Config.allowShortcut, decide { .allow }), (Config.denyShortcut, decide(deny))]
        if request.event.canAlwaysAllow { keys.append((Config.alwaysAllowShortcut, decide { .alwaysAllow })) }

        return keys
    }

    /// The card can be closed or covered before it disappears: act only on the request that is shown.
    private func decide(_ decision: @escaping () -> Decision) -> () -> Void {
        { [store, ui, request] in
            let session = request.event.session
            guard !ui.dragging, ui.expanded, ui.selected == session,
                  store.requests.first(where: { $0.event.session == session })?.id == request.id else { return }

            store.decide(request.id, decision())
        }
    }
}
