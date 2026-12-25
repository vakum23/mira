import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// No keystroke is ever lost on Add or Save (UX review, Dec 21): the field being typed in gives
/// up the keyboard first, which commits a half-made word, an autocorrection or dictation into its
/// text, and the save runs a moment later, reading the text as it stands.
@MainActor
public enum Typing {
    public static func commit(then action: @escaping @MainActor () -> Void) {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #elseif os(macOS)
        if let window = NSApp.keyWindow, window.firstResponder is NSTextView { window.makeFirstResponder(nil) }
        #endif
        DispatchQueue.main.async { action() }
    }
}

/// The text a field holds right now, kept outside the view's state so a keystroke redraws only
/// the field, not the whole sheet around it (typing lagged in the editor, with its pickers).
@MainActor
public final class LiveText {
    public var value: String
    public init(_ value: String) { self.value = value }
}

/// The editor's title: one line, so Return saves. Keystrokes stay in here and in `live`; the
/// editor reads `live` when it saves.
struct LiveTitleField: View {
    let live: LiveText
    var focus: FocusState<Bool>.Binding
    let flagged: Bool
    let edited: () -> Void
    let submit: () -> Void
    @State private var text: String

    init(live: LiveText, focus: FocusState<Bool>.Binding, flagged: Bool, edited: @escaping () -> Void, submit: @escaping () -> Void) {
        self.live = live
        self.focus = focus
        self.flagged = flagged
        self.edited = edited
        self.submit = submit
        _text = State(initialValue: live.value)
    }

    var body: some View {
        // Wraps as it grows, never sliding sideways (build 14 review, 5.99); Return still submits.
        TextField("Title", text: ReturnKey.binding(Binding(get: { text }, set: { new in
            text = new
            live.value = new
            if flagged { edited() }
        }), onReturn: submit), axis: .vertical)
        .font(MiraTheme.Fonts.title)
        .foregroundStyle(MiraTheme.ink)
        .textFieldStyle(.plain)
        .focused(focus)
        .onSubmit(submit)
    }
}
