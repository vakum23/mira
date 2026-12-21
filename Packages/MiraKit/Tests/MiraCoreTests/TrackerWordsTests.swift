import Testing
@testable import MiraCore

/// UX review W6, P6, W21.
@Suite("Tracker words") struct TrackerWordsTests {
    @Test func theToastSaysWhatWasAddedAndTheTotal() {
        #expect(TrackerWords.added(2, unit: "km", total: 14, goal: 20, daily: false) == "+2 · 14 of 20 km")
        #expect(TrackerWords.added(1, unit: "glasses", total: 3, goal: nil, daily: true) == "+1 · 3 glasses today")
        #expect(TrackerWords.added(1, unit: "glasses", total: 3, goal: 8, daily: true) == "+1 · 3 of 8 glasses today")
        #expect(TrackerWords.added(5, unit: nil, total: 140, goal: nil, daily: false) == "+5 · 140 in all")
        #expect(TrackerWords.step(2.5) == "+2.5")
    }

    @Test func everyTileStyleIsExplained() {
        for s in TileStyle.allCases {
            #expect(!s.about(for: .number).isEmpty && !s.about(for: .thing).isEmpty)
        }
        #expect(TileStyle.widget.label(for: .number) == "Number and Add button")
    }

    @Test func theWelcomeGroupsByWhereThingsWereFiled() {
        let today = LocalDay(year: 2026, month: 12, day: 21)!
        #expect(WelcomeGroup.of(nil, today: today) == .anytime)
        #expect(WelcomeGroup.of(today, today: today) == .today)
        #expect(WelcomeGroup.of(today.adding(days: 6), today: today) == .week)
        #expect(WelcomeGroup.of(today.adding(days: 70), today: today) == .later)
    }
}
