#if canImport(SwiftData)
import CoreGraphics
import Foundation
import Testing
import MiraCore
import MiraDesign
@testable import MiraFeatures

/// UX final recheck: F4 (side by side in a narrow Day › Blocks), still open 4 (Week › Blocks
/// shows fewer days rather than cut chips) and F7 (Plan my day's long list starts folded).
struct FinalRecheckCalendarTests {
    // Still open 4

    @Test func iPadWeekShowsFewerDaysWhenAFirstWordCantFit() {
        // An iPad portrait page about 644 points wide: (644 − 40 − 52) / 7 ≈ 79 a column.
        #expect(PhoneWeekDays.days(page: 644, gutter: 52, need: 60, most: 7, least: 3) == 7)
        #expect(PhoneWeekDays.days(page: 644, gutter: 52, need: 100, most: 7, least: 3) == 5)
        #expect(PhoneWeekDays.days(page: 644, gutter: 52, need: 500, most: 7, least: 3) == 3, "never fewer than three on an iPad")
        // A narrow window: every column must hold a task's checkbox, glyph and "re-schedule".
        let need = WordWidth.whole("re-schedule", serif: 13) + 21 + 16
        let n = PhoneWeekDays.days(page: 388, gutter: 52, need: need, most: 7, least: 3)
        #expect((388 - 40 - 52) / CGFloat(n) >= need || n == 3)
        #expect(n < 7)
    }

    @Test func phoneRuleIsUnchanged() {
        for page in stride(from: CGFloat(280), through: 430, by: 5) {
            for word in [CGFloat(40), 49, 53, 60] {
                let old = PhoneWeekDays.column(page: page, days: 3) >= word ? 3 : 2
                #expect(PhoneWeekDays.days(page: page, word: word) == old)
            }
        }
    }

    @Test func firstWordSkipsTheEmoji() {
        #expect(PhoneWeekDays.firstWord("🔁 re-schedule dentist") == "re-schedule")
        #expect(PhoneWeekDays.firstWord("Quarterly planning") == "Quarterly")
        #expect(PhoneWeekDays.firstWord("🎉") == "🎉")
        #expect(PhoneWeekDays.firstWord("") == "")
    }

    // F4

    @Test func narrowScheduleShowsTwoSideBySide() {
        let word = WordWidth.whole("planner", serif: 15.5)
        // A ~365-point window's schedule leaves about 217 points for blocks: two, not one and "+1".
        #expect(TimeLanes.most(room: 217, word: word) == 2)
        #expect(Int(217 / 120) == 1, "the old rule hid the second")
        #expect(TimeLanes.most(room: 80, word: word) == 1)
        // Very large text needs more room for a lane.
        #expect(TimeLanes.most(room: 217, word: WordWidth.whole("planner", serif: 40)) == 1)
        let places = TimeLanes.place([540..<600, 555..<585], max: TimeLanes.most(room: 217, word: word))
        #expect(places.allSatisfy { $0.lane != nil && $0.more == 0 })
    }

    // F7

    @Test func planMovesFoldStartsFoldedEvenIfOnceOpened() throws {
        let defaults = try #require(UserDefaults(suiteName: "fold-\(UUID())"))
        FoldMemory.set("today.plan.moves", open: true, in: defaults)
        #expect(!FoldMemory.starts("today.plan.moves", startsOpen: false, remembers: false, in: defaults))
        #expect(FoldMemory.starts("today.plan.moves", startsOpen: false, remembers: true, in: defaults), "others still remember")
        #expect(!FoldMemory.starts("other", startsOpen: false, remembers: true, in: defaults))
    }

    // UI R10 at XXL

    @Test func taskBesideAnEventGetsTheWiderShareAtLargeText() {
        let spans = [540..<600, 555..<585]   // a 9:00 event, a 9:15 task
        let places = TimeLanes.place(spans, max: 2)
        let favoured = TimeLanes.firstShare(spans, places: places, wantsRoom: [false, true], favour: 0.62)
        #expect(abs(favoured[0] - 0.38) < 0.001 && abs(favoured[1] - 0.38) < 0.001)
        let even = TimeLanes.firstShare(spans, places: places, wantsRoom: [false, true], favour: 0.5)
        #expect(even == [0.5, 0.5])
        let twoEvents = TimeLanes.firstShare(spans, places: places, wantsRoom: [false, false], favour: 0.62)
        #expect(twoEvents == [0.5, 0.5], "two blocks share evenly")
        let a = TimeLanes.column(lane: 0, of: 2, width: 204, gap: 4, firstShare: 0.38)
        let b = TimeLanes.column(lane: 1, of: 2, width: 204, gap: 4, firstShare: 0.38)
        #expect(abs(a.width - 76) < 0.01 && abs(b.x - 80) < 0.01 && abs(b.width - 124) < 0.01)
        #expect(b.x + b.width <= 204.001, "nothing runs past the column")
        let c = TimeLanes.column(lane: 2, of: 3, width: 208, gap: 4)
        #expect(abs(c.x - 141.333) < 0.01 && abs(c.width - 66.666) < 0.01)
    }

    // UI 5

    @Test func longWordIsClippedNotTheWholeChip() {
        let size: CGFloat = 12.5
        let width = WordWidth.whole("pick", serif: size) + 20
        let clipped = WordWidth.clipWords("pick communications", in: width, serif: size)
        #expect(clipped.hasPrefix("pick "))
        #expect(clipped.hasSuffix("…"))
        #expect(WordWidth.fits(clipped, in: width, serif: size), "every word fits, so the chip keeps two lines")
        #expect(WordWidth.clipWords("pick up", in: width, serif: size) == "pick up")
        #expect(WordWidth.clipWords("anything", in: 0, serif: size) == "anything")
    }

    // UI F4

    @Test func agendaTimeOverTheTitleReadsOnOneLine() {
        #expect(AgendaRow.timeAbove(start: 21 * 60, end: 22 * 60, duration: 60) == "9:00 PM – 10:00 PM")
        #expect(AgendaRow.timeAbove(start: 21 * 60 + 15, end: 21 * 60 + 30, duration: 15) == "9:15 PM")
        #expect(AgendaRow.timeAbove(start: nil, end: 0, duration: 0) == "all day")
    }

    // UI 3

    @Test func weeklyHabitReadsTheSameInDayAndWeek() {
        #expect(HabitPeriod.week(.timesPerWeek(1), metDays: 0, dueDays: 0, times: 0) == "none yet this week")
        #expect(HabitPeriod.week(.timesPerWeek(1), metDays: 0, dueDays: 0, times: 1) == "1 of 1 this week")
    }
}
#endif
