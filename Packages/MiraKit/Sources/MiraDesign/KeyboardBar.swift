import SwiftUI
#if os(iOS)
import UIKit
import Combine
#endif

extension View {
    /// While the on-screen keyboard is up on iPhone or iPad, a slim bar sits above it with "Done"
    /// at the right, in Mira's paper and ink (build 14, 5.28). Done gives up the keyboard, which
    /// saves the field being written. Nothing on the Mac, or with an iPad's own keyboard.
    /// Put it on the scroll view, so what's being written stays clear of the bar and the keyboard.
    public func keyboardDoneBar(_ on: Bool = true) -> some View { modifier(KeyboardDoneBar(on: on)) }
}

/// Whether a keyboard frame is the on-screen keyboard: an iPad with its own keyboard still shows
/// a short shortcuts strip, which needs no Done.
public enum OnScreenKeyboard {
    /// Under this, it's a strip, not a keyboard.
    public static let least: CGFloat = 120

    public static func isUp(height: CGFloat, top: CGFloat, screenHeight: CGFloat) -> Bool {
        height >= least && top < screenHeight
    }
}

struct KeyboardDoneBar: ViewModifier {
    let on: Bool
    @State private var up = false

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if on && up { bar }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
                guard let frame = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                let screen = n.object as? UIScreen
                let height = screen?.bounds.height ?? frame.maxY
                up = OnScreenKeyboard.isUp(height: frame.height, top: frame.minY, screenHeight: height)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in up = false }
        #else
        content
        #endif
    }

    private var bar: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Button("Done") { Typing.commit {} }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                .hitArea()
                .accessibilityHint("Closes the keyboard")
        }
        .padding(.horizontal, 12)
        .frame(minHeight: HitSize.full)
        .background(MiraTheme.paper2)
        .edgeRule(.top)
    }
}
