import AppKit
import Carbon

final class TranslatorPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let action = Self.editAction(for: event), NSApp.sendAction(action, to: nil, from: self) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private static func editAction(for event: NSEvent) -> Selector? {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        switch (Int(event.keyCode), modifiers) {
        case (kVK_ANSI_X, [.command]): return #selector(NSText.cut(_:))
        case (kVK_ANSI_C, [.command]): return #selector(NSText.copy(_:))
        case (kVK_ANSI_V, [.command]): return #selector(NSText.paste(_:))
        case (kVK_ANSI_A, [.command]): return #selector(NSText.selectAll(_:))
        case (kVK_ANSI_Z, [.command]): return Selector(("undo:"))
        case (kVK_ANSI_Z, [.command, .shift]): return Selector(("redo:"))
        default: return nil
        }
    }
}
