import SwiftUI

/// A thing's name, written in place or in a sheet: a list, project, page, collection, note or
/// person (build 14, 5.30). It wraps instead of being cut off: a 60-letter name takes three lines
/// on the smallest iPhone, and more at large text rather than hiding any of it. Return saves it:
/// a line break is never added to a name. Style it as a `TextField` (font, ink, field style).
public struct TitleField: View {
    let prompt: String
    @Binding var text: String
    let submit: () -> Void

    public init(_ prompt: String, text: Binding<String>, submit: @escaping () -> Void) {
        self.prompt = prompt
        self._text = text
        self.submit = submit
    }

    public var body: some View {
        // A field that wraps takes Return as a line break, so the break is read here: one typed
        // into her words is Return (save); lines pasted in are joined with spaces.
        TextField(prompt, text: Binding(get: { text }, set: { new in
            let read = TitleReturn.read(new, was: text)
            text = read.text
            // Return saves, then gives up the keyboard, as a one-line field does.
            if read.returned {
                submit()
                Typing.commit {}
            }
        }), axis: .vertical)
        .submitLabel(.return)
        .onSubmit(submit)
    }
}

/// How a name's field reads what she typed (build 14, 5.30).
public enum TitleReturn {
    /// Her words without line breaks, and whether Return was pressed: the one change was a
    /// single line break typed into what was there. A break that came with other text (a paste)
    /// becomes a space.
    public static func read(_ new: String, was old: String) -> (text: String, returned: Bool) {
        guard new.contains(where: \.isNewline) else { return (new, false) }
        let breaks = new.filter(\.isNewline).count
        let without = new.filter { !$0.isNewline }
        if breaks == 1 && without == old { return (old, true) }
        let joined = new.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
        return (joined, false)
    }
}
