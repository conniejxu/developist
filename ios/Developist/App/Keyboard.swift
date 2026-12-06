import SwiftUI
import UIKit

/// Closing the keyboard everywhere in the app:
/// - tap anywhere outside a text field (buttons and links still work), and
/// - drag a list or scroll view down (the keyboard follows your finger).
/// Installed once per window, so it covers every screen and sheet.
enum Keyboard {
    static func install() {
        NotificationCenter.default.addObserver(forName: UIWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? UIWindow else { return }
            MainActor.assumeIsolated { TapToDismiss.attach(to: window) }
        }
    }

    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

@MainActor
private final class TapToDismiss: NSObject, UIGestureRecognizerDelegate {
    static let shared = TapToDismiss()

    static func attach(to window: UIWindow) {
        if window.gestureRecognizers?.contains(where: { $0.name == "developist.dismissKeyboard" }) == true { return }
        let tap = UITapGestureRecognizer(target: shared, action: #selector(tapped))
        tap.name = "developist.dismissKeyboard"
        tap.cancelsTouchesInView = false
        tap.requiresExclusiveTouchType = false
        tap.delegate = shared
        window.addGestureRecognizer(tap)
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        g.view?.endEditing(true)
    }

    /// Don't close the keyboard when the tap lands in a text field (that would
    /// fight with moving to the next field) or on the keyboard's own toolbar.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v = touch.view
        while let view = v {
            if view is UITextField || view is UITextView { return false }
            v = view.superview
        }
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

extension View {
    /// Lets a drag on this screen's scroll content pull the keyboard down.
    func keyboardDismissable() -> some View {
        scrollDismissesKeyboard(.interactively)
    }
}
