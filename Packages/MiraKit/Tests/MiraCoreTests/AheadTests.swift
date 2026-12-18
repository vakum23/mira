import Testing
@testable import MiraCore

@Suite("Ahead timeline")
struct AheadTests {
    let today = LocalDay(iso: "2026-12-17")!

    func item(_ iso: String, _ t: String) -> AheadItem {
        AheadItem(id: t, day: LocalDay(iso: iso)!, title: t, kind: .soft, detail: "")
    }

    @Test func groupsByMonthMarksTheNewYearAndDropsThePast() {
        let items = [item("2027-01-09", "Mom’s birthday"), item("2026-12-01", "gone"), item("2026-12-25", "Christmas"),
                     item("2027-03-31", "club"), item("2028-06-01", "too far")]
        let (months, more) = Ahead.months(items, today: today)
        #expect(more == 0)
        #expect(months.map(\.id) == ["2026-12", "2027-1", "2027-3"])
        #expect(months.map(\.showsYear) == [false, true, false])
        #expect(months.flatMap(\.items).map(\.title) == ["Christmas", "Mom’s birthday", "club"])
    }

    @Test func aPhoneShowsEightThenSaysHowManyMore() {
        let items = (1...11).map { item(today.adding(days: $0).iso, "t\($0)") }
        let (months, more) = Ahead.months(items, today: today, cap: Ahead.phoneCap)
        #expect(months.flatMap(\.items).count == 8)
        #expect(more == 3)
    }

    @Test func relativeWords() {
        #expect(Ahead.relative(today, today: today) == "today")
        #expect(Ahead.relative(today.adding(days: 1), today: today) == "tomorrow")
        #expect(Ahead.relative(today.adding(days: 8), today: today) == "in 8 days")
        #expect(Ahead.relative(today.adding(days: 23), today: today) == "in 3 weeks")
        #expect(Ahead.relative(today.adding(days: 30), today: today) == "in 4 weeks")
        #expect(Ahead.relative(today.adding(days: 75), today: today) == "in 2 months")
    }
}
