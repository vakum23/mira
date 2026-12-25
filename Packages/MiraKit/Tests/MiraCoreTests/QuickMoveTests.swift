import Testing
@testable import MiraCore

/// "Tomorrow" is the real tomorrow, and a task is never offered the day it's already on (review R).
struct QuickMoveTests {
    let today = LocalDay(year: 2026, month: 12, day: 24)!
    var tomorrow: LocalDay { today.adding(days: 1) }

    @Test func noDayMovesToTomorrow() {
        #expect(QuickMove.choice(for: nil, today: today) == .tomorrow)
        #expect(QuickMove.choice(for: nil, today: today).target(today: today) == tomorrow)
        #expect(QuickMove.offers(.today, for: nil, today: today))
        #expect(QuickMove.offers(.tomorrow, for: nil, today: today))
    }

    @Test func todayMovesToTomorrow() {
        #expect(QuickMove.choice(for: today, today: today) == .tomorrow)
        #expect(QuickMove.choice(for: today, today: today).label == "Tomorrow")
        #expect(!QuickMove.offers(.today, for: today, today: today))
    }

    @Test func tomorrowOffersTodayInstead() {
        let move = QuickMove.choice(for: tomorrow, today: today)
        #expect(move == .today)
        #expect(move.label == "Today")
        #expect(move.target(today: today) == today)
        #expect(!QuickMove.offers(.tomorrow, for: tomorrow, today: today))
    }

    @Test func pastDayMovesToTheRealTomorrow() {
        let past = today.adding(days: -3)
        let move = QuickMove.choice(for: past, today: today)
        #expect(move == .tomorrow)
        #expect(move.target(today: today) == tomorrow, "not the past day + 1")
    }

    @Test func laterDayMovesToTheRealTomorrow() {
        let later = today.adding(days: 5)
        let move = QuickMove.choice(for: later, today: today)
        #expect(move == .tomorrow)
        #expect(move.target(today: today) == tomorrow, "not the later day + 1")
        #expect(move.target(today: today) != later)
    }
}
