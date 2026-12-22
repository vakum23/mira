import SwiftUI
import MiraCore

/// Mira's guess for a line, drawn one way everywhere a line waits to be filed: the Inbox, the
/// parse review, voice and photo (prototype `guessTag`): a dashed chip with the type's glyph and
/// "type · when · project".
public struct GuessChip: View {
    let text: String

    public init(_ text: String) { self.text = text }

    /// The glyph for a guess's type, as the prototype's `U.glyph` maps it: an event is a dot, a
    /// habit the loop, a note the routine lines, everything else the task square.
    public static func glyph(for guess: String) -> KindGlyph.Kind {
        let g = guess.lowercased()
        if g.hasPrefix("event") { return .event }
        if g.hasPrefix("habit") || g.hasPrefix("mood") { return .habit }
        if g.hasPrefix("note") { return .routine }
        return .task
    }

    public static func glyph(for kind: EntryKind) -> KindGlyph.Kind {
        switch kind {
        case .event: .event
        case .note: .routine
        default: .task
        }
    }

    public var body: some View {
        HStack(spacing: 6) {
            // Into a collection or onto a tracker: their own marks, not a task's square (recheck N15).
            if text.lowercased().hasPrefix("collection") {
                LineIcon(.book, size: 11)
            } else if text.lowercased().hasPrefix("tracker") {
                LineIcon(.data, size: 11)
            } else {
                KindGlyph(Self.glyph(for: text), size: 10)
            }
            Text(text).lineLimit(2)
        }
        .font(MiraTheme.Fonts.inter(12).weight(.medium))
        .foregroundStyle(MiraTheme.ink)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .frame(minHeight: 24)
        .overlay(Capsule().strokeBorder(MiraTheme.suggestedLine, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mira’s guess: \(text)")
    }
}
