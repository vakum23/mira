import Testing
@testable import MiraCore

struct ComesBackTests {
    let thu = LocalDay(iso: "2026-12-17")!

    @Test func saysWhenARepeatComesRound() {
        #expect(ComesBack.label(thu.adding(days: 1), after: thu) == "back tomorrow")
        #expect(ComesBack.label(thu.adding(days: 4), after: thu) == "back \(thu.adding(days: 4).weekday.short)")
        #expect(ComesBack.label(LocalDay(iso: "2027-01-03")!, after: thu) == "back Jan 3")
        #expect(ComesBack.label(nil, after: thu) == nil)
        #expect(ComesBack.label(thu, after: thu) == nil)
    }
}
