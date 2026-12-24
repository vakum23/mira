import SwiftUI
import Testing
@testable import MiraDesign

/// Build 14, 5.30: a thing's name wraps instead of being cut off. A 60-letter name, written in
/// the shared title field at a list page's size, takes as much height as the same words set as
/// plain wrapped text, on the smallest iPhone up to the iPad and at every text size, and stays
/// inside its width.
@MainActor
@Suite("Title field fit", .serialized)
struct TitleFieldFitTests {
    static let name = "Things to pack for the long weekend at the lake house in June"

    @Test func theNameIsSixtyLettersAndWrapsOnAPhone() {
        #expect(Self.name.count >= 60)
        let room = 320 - 32 - 8 - HitSize.full * 2
        #expect(TextMeasure.width(Self.name, .serifItalic, size: 30) > room * 2, "the name should need three lines on a phone")
    }

    @Test("A 60-letter name shows whole at every width and text size")
    func aLongNameShowsWhole() {
        var f = Findings(component: "TitleField")
        // The ••• beside it and the page's sides don't grow with the text.
        let chrome: CGFloat = 32 + 8 + HitSize.full
        Host.grid(chrome: chrome) { w, size, scheme, room in
            guard scheme == .light else { return }
            let field = Host.lay(TitleField("Name this list", text: .constant(Self.name), submit: {})
                                    .font(MiraTheme.Fonts.serifItalic(30)).textFieldStyle(.plain),
                                 room: room - HitSize.full, size: size, scheme: scheme)
            let text = Host.lay(Text(Self.name).font(MiraTheme.Fonts.serifItalic(30)).fixedSize(horizontal: false, vertical: true),
                                room: room - HitSize.full, size: size, scheme: scheme)
            f.check(field.size.height >= text.size.height - 2, "name cut off", w: w, size: size,
                    "field \(field.size.height) tall, the words need \(text.size.height)")
            f.check(field.size.width <= room - HitSize.full + 0.5, "past the width", w: w, size: size, "\(field.size.width)")
        }
        f.report()
    }
}
