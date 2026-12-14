import SwiftUI
import UIKit

/// Невидимий responder: системна клавіатура (insertText) і фізична клавіатура (presses) → сторінка на моніторі.
struct KeyCapture: UIViewRepresentable {
    @EnvironmentObject var model: AppModel
    var active: Bool

    func makeUIView(context: Context) -> KeyCaptureUIView {
        let v = KeyCaptureUIView(); v.model = model; return v
    }
    func updateUIView(_ v: KeyCaptureUIView, context: Context) {
        v.model = model
        let soft = model.keyboardOn
        if v.softKeyboard != soft { v.softKeyboard = soft; v.reloadInputViews() }
        DispatchQueue.main.async {
            if active { if !v.isFirstResponder { v.becomeFirstResponder() } }
            else if v.isFirstResponder { v.resignFirstResponder() }
        }
    }
}

final class KeyCaptureUIView: UIView, UIKeyInput {
    weak var model: AppModel?
    var softKeyboard = false
    private let empty = UIView(frame: .zero)

    override var canBecomeFirstResponder: Bool { true }
    override var inputView: UIView? { softKeyboard ? nil : empty }
    override var inputAccessoryView: UIView? { nil }

    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    var smartInsertDeleteType: UITextSmartInsertDeleteType = .no

    var hasText: Bool { true }
    func insertText(_ text: String) {
        guard let m = model else { return }
        if text == "\n" { m.monitor.key("Enter") }
        else if text == "\t" { m.monitor.key("Tab") }
        else { m.monitor.type(text) }
    }
    func deleteBackward() { model?.monitor.key("Backspace") }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard let m = model else { return super.pressesBegan(presses, with: event) }
        m.hardwareKeyboard = true
        var handled = false
        for p in presses {
            guard let key = p.key else { continue }
            handled = true
            var mods = m.mods
            if key.modifierFlags.contains(.command) { mods.insert(.cmd) }
            if key.modifierFlags.contains(.control) { mods.insert(.ctrl) }
            if key.modifierFlags.contains(.alternate) { mods.insert(.alt) }
            let shift = key.modifierFlags.contains(.shift)
            let named: [UIKeyboardHIDUsage: String] = [
                .keyboardUpArrow: "ArrowUp", .keyboardDownArrow: "ArrowDown", .keyboardLeftArrow: "ArrowLeft", .keyboardRightArrow: "ArrowRight",
                .keyboardEscape: "Escape", .keyboardTab: "Tab", .keyboardReturnOrEnter: "Enter", .keyboardDeleteOrBackspace: "Backspace",
            ]
            if let n = named[key.keyCode] {
                let prev = m.mods; m.mods = mods
                m.monitor.key(n)
                if !prev.isEmpty { m.mods = [] }
                continue
            }
            if key.keyCode == .keyboardSpacebar, mods.isEmpty { m.monitor.type(" "); continue }
            let chars = key.charactersIgnoringModifiers
            if chars.isEmpty { continue }
            if !mods.isEmpty { m.monitor.shortcut(chars.lowercased(), mods: mods); m.mods = [] }
            else { m.monitor.type(shift ? key.characters : chars) }
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {}
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {}
}
