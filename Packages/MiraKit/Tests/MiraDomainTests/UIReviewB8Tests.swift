import Foundation
import SwiftUI
import Testing
import MiraCore
import MiraDesign

/// Build 8 UI review: the app-wide fixes made once in the shared pieces.
@Suite("UI review, shared pieces")
struct UIReviewB8Tests {
    static let words = ["Today", "Calendar", "Mira", "Vision", "Library"]
    /// The headline style's size at each Dynamic Type step, xSmall to AX5.
    static let headline: [CGFloat] = [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53]

    @Test("46: the word bar's words never touch each other or the orb, at 320, 375 and 440 wide, at every text size")
    func wordBarFits() {
        for screen: CGFloat in [320, 375, 440] {
            let inner = screen - 28
            for wanted in Self.headline {
                let size = WordBarFit.size(words: Self.words, width: inner, wanted: wanted)
                #expect(size <= wanted)
                #expect(WordBarFit.needed(words: Self.words, size: size) <= inner, "\(screen) wide at \(wanted)")
            }
        }
    }

    @Test("46: at default text the bar keeps its size; it steps down only where it can't fit")
    func wordBarOnlyShrinksWhenNeeded() {
        #expect(WordBarFit.size(words: Self.words, width: 440 - 28, wanted: 17) == 17)
        #expect(WordBarFit.size(words: Self.words, width: 375 - 28, wanted: 17) == 17)
        // xLarge on a 375-point phone ran the words together before.
        #expect(WordBarFit.size(words: Self.words, width: 375 - 28, wanted: 19) < 19)
        // Larger text grows the bar on a wide phone, as far as it fits.
        #expect(WordBarFit.size(words: Self.words, width: 440 - 28, wanted: 21) > 17)
    }

    @Test("51: each hand-sized font grows with the nearest system text style")
    func typeSteps() {
        #expect(TypeStep.style(for: 11) == .caption2)
        #expect(TypeStep.style(for: 12.5) == .footnote)
        #expect(TypeStep.style(for: 15) == .subheadline)
        #expect(TypeStep.style(for: 17) == .body)
        #expect(TypeStep.style(for: 22) == .title2)
        #expect(TypeStep.style(for: 44) == .largeTitle)
    }

    @Test("39: a length that isn't a preset is offered, chosen, in order")
    func durationChoices() {
        #expect(DurationPicker.choices(current: 20) == [15, 20, 30, 45, 60, 90, 120, 180, 240])
        #expect(DurationPicker.choices(current: 30) == [15, 30, 45, 60, 90, 120, 180, 240])
        #expect(DurationPicker.choices(current: nil) == [15, 30, 45, 60, 90, 120, 180, 240])
    }

    @Test("40, 41: chips that wrap share the rows, so none is left alone on the last one")
    func balancedRows() {
        let widths: [CGFloat] = [90, 70, 80, 90, 50]
        let greedy = FlowLayout.rows(widths: widths, spacing: 8, width: 360, balanced: false)
        #expect(greedy.last?.count == 1)
        let even = FlowLayout.rows(widths: widths, spacing: 8, width: 360, balanced: true)
        #expect(even.count == greedy.count)
        #expect((even.last?.count ?? 0) > 1)
        #expect(even.flatMap { Array($0) } == Array(0..<5))
        // One row stays one row.
        #expect(FlowLayout.rows(widths: [40, 40], spacing: 8, width: 360, balanced: true) == [0..<2])
    }

    @Test("10, 28, 29: a count shows once per page, and a card never ends in +1 more")
    func countRules() {
        #expect(CountRules.section(21, page: 21) == nil)
        #expect(CountRules.section(12, page: 21) == 12)
        #expect(CountRules.shown(6, limit: 5) == 6)
        #expect(CountRules.shown(7, limit: 5) == 5)
        #expect(CountRules.shown(3, limit: 5) == 3)
    }

    @Test("42: the emoji in a title or a sentence are found for their dark-mode plate")
    func emojiRuns() {
        #expect(EmojiRuns.ranges(in: "♟️ solve a chess puzzle").count == 1)
        #expect(EmojiRuns.ranges(in: "Next: 🐾🐾 walk at 5.").count == 1)
        #expect(EmojiRuns.ranges(in: "plain words").isEmpty)
        #expect(EmojiRuns.ranges(in: "#1 and 2*3").isEmpty)
    }

    @Test("41: a project's emoji isn't repeated under a task that starts with the same one")
    func sharedEmoji() {
        #expect("♟️ learn chess".withoutEmoji(sharedWith: "♟️ solve a chess puzzle") == "learn chess")
        #expect("🎯 get the job".withoutEmoji(sharedWith: "♟️ play") == "🎯 get the job")
        #expect("learn chess".withoutEmoji(sharedWith: "♟️ play") == "learn chess")
    }

    @Test("Q7: the confirm sheet acts on the first tap only")
    func confirmOnce() {
        var acted = false
        #expect(ConfirmOnce.take(&acted))
        #expect(!ConfirmOnce.take(&acted))
        #expect(acted)
    }

    @Test("R8: one set of words for how far off a day is, on every screen")
    func relativeDays() {
        #expect(RelativeDay.words(days: 0) == "today")
        #expect(RelativeDay.words(days: 1) == "tomorrow")
        #expect(RelativeDay.words(days: 7) == "in 7 days")
        #expect(RelativeDay.words(days: 26) == "in 3 weeks")
        #expect(RelativeDay.words(days: 31) == "in 4 weeks")
        #expect(RelativeDay.words(days: 61) == "in 2 months")
        #expect(RelativeDay.words(days: -1) == "yesterday")
        #expect(RelativeDay.words(days: -5) == "5 days ago")
        let today = LocalDay(year: 2026, month: 12, day: 21)!
        let day = today.adding(days: 9)
        // Due, Year › Ahead and the area's Coming up all say the same thing.
        #expect(Ahead.relative(day, today: today) == "in 9 days")
        #expect(DeadlinePace.label(due: day, today: today) == "in 9 days")
        #expect(RelativeDay.words(day, today: today) == "in 9 days")
    }
}
