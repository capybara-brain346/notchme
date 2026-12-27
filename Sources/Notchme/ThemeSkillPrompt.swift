import AppKit
import NotchmeCore

/// The user's consent for the theme skill, and the saved answers.
@MainActor
enum ThemeSkillPrompt {
    static var answers: [String: Bool] {
        get { UserDefaults.standard.dictionary(forKey: Config.themeSkillChoicesKey) as? [String: Bool] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Config.themeSkillChoicesKey) }
    }

    /// An answer for each file. True only after Yes, a selected box and Install Selected.
    static func ask(_ files: [(path: String, sources: [String])]) -> [String: Bool] {
        let selected = select(files)
        if selected.isEmpty { alert(Config.themeSkillWarningTitle, Config.themeSkillWarningDetails).runModal() }

        return Dictionary(uniqueKeysWithValues: files.map { ($0.path, selected.contains($0.path)) })
    }

    /// The master question, then one dialog with a checkbox for each file.
    private static func select(_ files: [(path: String, sources: [String])]) -> [String] {
        let question = alert(Config.themeSkillQuestion, Config.themeSkillQuestionDetails)
        guard confirm(question, safe: Config.themeSkillNoButton, action: Config.themeSkillYesButton) else { return [] }

        let boxes = files.map { file in
            let agents = file.sources.map { Config.agent($0)?.name ?? $0 }
            let title = Config.themeSkillChoice(agents: agents, path: file.path)

            return NSButton(checkboxWithTitle: title, target: nil, action: nil)
        }

        let stack = NSStackView(views: boxes)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = Config.themeSkillChoiceSpacing
        stack.frame.size = stack.fittingSize // NSAlert takes the size from the frame

        let selection = alert(Config.themeSkillSelectTitle, Config.themeSkillSelectDetails)
        selection.accessoryView = stack

        let confirmed = confirm(selection, safe: Config.themeSkillCancelButton, action: Config.themeSkillInstallButton,
                                focus: boxes.first)
        guard confirmed else { return [] }

        return zip(files, boxes).filter { $0.1.state == .on }.map(\.0.path)
    }

    private static func alert(_ title: String, _ text: String) -> NSAlert {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)

        return a
    }

    /// True only for a click on `action`. Return and Escape press `safe`.
    private static func confirm(_ a: NSAlert, safe: String, action: String, focus: NSView? = nil) -> Bool {
        let safeButton = a.addButton(withTitle: safe)
        a.addButton(withTitle: action)

        // Set it: NSAlert gives a button with the title "Cancel" Escape, not Return.
        safeButton.keyEquivalent = "\r"

        // The keyboard starts at the first checkbox.
        if let focus {
            a.layout()
            a.window.initialFirstResponder = focus
        }

        // A button has one key equivalent, so Escape (key code 53) needs its own handler.
        let escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == 53 else { return event }
            safeButton.performClick(nil)
            return nil
        }
        defer { escape.map(NSEvent.removeMonitor) }

        return a.runModal() == .alertSecondButtonReturn
    }
}
