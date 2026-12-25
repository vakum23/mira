import SwiftUI

/// Her own words wrap in their field (5.99): a field with `axis: .vertical` grows to more lines
/// instead of sliding sideways and ending in "…". Such a field takes Return as a line break, so
/// this reads it as `TitleField` does (TitleReturn): a typed Return is Return (save, open the next
/// line, move on), and lines pasted in are joined with spaces.
public enum ReturnKey {
    @MainActor
    public static func binding(_ words: Binding<String>, onReturn: @escaping () -> Void) -> Binding<String> {
        Binding(get: { words.wrappedValue }, set: { now in
            let read = TitleReturn.read(now, was: words.wrappedValue)
            words.wrappedValue = read.text
            // After the field has taken the words, as TitleField does.
            if read.returned { onReturn() }
        })
    }
}

/// Whether a keyboard takes room on screen. A hardware keyboard leaves only iOS's thin shortcut
/// bar (about 55 to 75 points); the on-screen keyboard is well over 200.
public enum KeyboardRoom {
    public static let least: CGFloat = 120

    public static func takesRoom(_ frame: CGRect?) -> Bool {
        guard let frame else { return true }
        return frame.height >= least
    }
}
