import Foundation
import SwiftUI
import Testing
import MiraCore
import MiraDesign

/// astrid, Dec 21: an area's name wrapped one word per line beside its count and button. The page
/// title now has the whole width at `PageTitleSize`; at 320 and 375 points, default and XXL text,
/// its longest word fits the width, so it never breaks inside a word.
@Suite("Page titles fit a small phone")
struct PageTitleFitTests {
    @Test func aLongAreaOrProjectWordFits() {
        let longest = ["entrepreneurship", "photography", "relationships", "@walling"]
        for w in [CGFloat(320), 375] {
            let inner = w - 32  // page sides
            // Default text (Large, step 3) and XXL (step 5), scaled the way `TypeStep` scales a title.
            for (large, scale) in [(false, CGFloat(1)), (true, CGFloat(34) / 28)] {
                let size = PageTitleSize.base(compact: true, large: large) * scale
                for word in longest {
                    let width = TextMeasure.width(word, .serifItalic, size: size)
                    #expect(width <= inner, "\(word) at \(w) wide, \(large ? "XXL" : "default"): \(width)")
                }
            }
        }
    }

    @Test func iPadAndMacKeepTheFullSize() {
        #expect(PageTitleSize.base(compact: false, large: false) == 44)
        #expect(PageTitleSize.base(compact: true, large: false) < 44)
        #expect(PageTitleSize.isLarge(.xxLarge) && !PageTitleSize.isLarge(.large))
    }
}
