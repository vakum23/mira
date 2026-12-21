import SwiftUI

/// Draws text with a little room around it. Caveat, the handwriting, leans past its own
/// width, and the last letter was cut ("ends", "thu 17"; Dec 20). It takes no space in the layout.
/// Keep the room small: a title cut short with "…" uses it too.
struct InkRoom: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 4, leading: 3, bottom: 4, trailing: 5) }
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout { context.draw(line) }
    }
}

extension View {
    /// Handwriting keeps its last letter whole. Use after `.font(MiraTheme.Fonts.hand(…)).wholeLetters()`.
    public func wholeLetters() -> some View { textRenderer(InkRoom()) }
}
