import Foundation
import SwiftUI
import Testing
import MiraCore
import MiraDesign

/// The final recheck (Dec 21): what can be worked out from numbers. Sheets, focus and the iPad's
/// narrow-window shell are checked on a device.
@Suite("Final recheck")
struct FinalRecheckTests {
    static let widths: [CGFloat] = [320, 375, 440]

    @Test("Quick Add #37, N4, #9: a measured sheet offers its own height only, so the keyboard can't send it to full height")
    func sheetHeight() {
        #expect(SheetFit.detents(content: 0) == [.medium])
        let fit = SheetFit.detents(content: 300)
        #expect(fit == [.height(312)])
        #expect(!fit.contains(.large))
    }

    @Test("F6: the back link trims only the empty part of its tap height, never the word")
    func backLinkTrim() {
        // Default size: the word is ~17 pt tall, 13.5 pt free above and below; 10 tucks away.
        #expect(MiraBackLink.trimmed(10, lineHeight: 17) == 10)
        // Large: 30 pt tall leaves 7 each side.
        #expect(MiraBackLink.trimmed(10, lineHeight: 30) == 7)
        // AX5: the word fills more than the 44 points; nothing is trimmed, so "Today" keeps its y.
        #expect(MiraBackLink.trimmed(10, lineHeight: 62) == 0)
    }

    @Test("F3: a countdown's big words are single words, and \"Passed\" fits its tile once shrunk, at every size")
    func countdownWord() {
        let today = LocalDay(year: 2026, month: 12, day: 21)!
        let passed = DayCount.words(LocalDay(year: 2026, month: 12, day: 5)!, since: false, today: today)
        #expect(passed.big == "Passed")
        #expect(!DayCount.words(today, since: false, today: today).big.contains(" "))
        for w in Self.widths {
            for step in SmallPhoneFitTests.steps {
                let grid = Double(w - 32)
                let cols = TileGrid.columns(width: grid, most: 2, largeText: step >= 7)
                let tile = CGFloat(TileGrid.width(span: 1, columns: cols, of: grid)) - 28
                let word = TextMeasure.width("Passed", .serif, size: SmallPhoneFitTests.scaled(44, step: step))
                // The tile's `.minimumScaleFactor(0.45)`.
                #expect(word * 0.45 <= tile, "\(w) wide, step \(step): \(word * 0.45) > \(tile)")
            }
        }
    }

    @Test("Schedule #8, Q20: titles grow to AX1 while the hour numbers stop at xxxLarge")
    func scheduleTypeCaps() {
        // Callout (the 15.5-point title's style): 16 at Large, 22 at xxxLarge, 26 at AX1.
        #expect(TypeStep.factor(for: 15.5, at: .large) == 1)
        #expect(TypeStep.factor(for: 15.5, at: .xxxLarge) == 22.0 / 16)
        #expect(TypeStep.factor(for: 15.5, at: .accessibility1) == 26.0 / 16)
        #expect(TypeStep.factor(for: 17, at: .xxxLarge) == 23.0 / 17)
        // Every word of a long title fits a full-width line at AX1 on every iPhone (375 and up):
        // the title column is the width less the page, card, gutter and time.
        let size = 15 * TypeStep.factor(for: 15.5, at: .accessibility1)
        let word = TextMeasure.widestWord("exfoliating interview preparation", .serif, size: size)
        for w: CGFloat in [375, 440] {
            let column = w - 32 - 40 - (40 * 23 / 17 * 0.95 + 10) - 22 - 34 * 22 / 12
            #expect(word <= column, "\(w): \(word) > \(column)")
        }
        // 320 points (an iPad's Slide Over only): a long word is wider than the column at AX1 and
        // is cut at the column edge, as before this change.
        withKnownIssue("320-point window: an 11-letter word at AX1 is wider than the schedule's title column") {
            let column: CGFloat = 320 - 32 - 40 - (40 * 23 / 17 * 0.95 + 10) - 22 - 34 * 22 / 12
            #expect(word <= column)
        }
    }

    @Test("R5: tab rows shrink toward their default size to show every word, and no further")
    func tabRows() {
        let rows: [[String]] = [["Day", "Week", "Month", "Year"], ["Projects", "Habits", "Anytime"],
                                ["Projects", "Areas", "Habits", "Anytime"], ["Schedule", "To do", "Habits"]]
        for w in Self.widths {
            for words in rows {
                let tight = words.count > 3
                let base: CGFloat = tight ? 18 : 21
                let gap: CGFloat = tight ? 14 : 22
                for step in SmallPhoneFitTests.steps {
                    let wanted = SmallPhoneFitTests.scaled(base, step: step)
                    let size = SectionTabsFit.size(words: words, width: w - 32, wanted: wanted, floor: base, gap: gap)
                    #expect(size <= wanted && size >= min(wanted, base))
                    let needed = WordBarFit.needed(words: words, size: size, extra: 4, fixed: 0, gap: gap)
                    if w >= 375 {
                        // Every iPhone: each row fits whole, at every size.
                        #expect(needed <= w - 32, "\(words) at \(w), step \(step)")
                    } else if needed > w - 32 {
                        // 320 (an iPad's Slide Over): Vision's four words are wider than the row
                        // even at the default size; they stay at it, and the row scrolls with
                        // faded edges.
                        #expect(size == min(wanted, base), "\(words) at \(w), step \(step)")
                    }
                }
            }
        }
    }

    @Test("R5: the weekly reset's first line fits one line at its smallest (0.45), so the box is two lines")
    func weeklyReset() {
        for w in Self.widths {
            let room = w - 32 - 28 - 13 - 8
            for step in SmallPhoneFitTests.steps {
                let text = TextMeasure.width("Weekly reset · Wednesday", .serifItalic, size: SmallPhoneFitTests.scaled(14, step: step))
                #expect(text * 0.45 <= room, "\(w), step \(step): \(text * 0.5) > \(room)")
            }
        }
    }
}
