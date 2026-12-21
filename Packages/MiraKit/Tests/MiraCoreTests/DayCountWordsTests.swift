import Testing
@testable import MiraCore

struct DayCountWordsTests {
    @Test func oneStory() {
        #expect(DayCountWords.list(total: 36, done: 0) == "36 on your list")
        #expect(DayCountWords.list(total: 36, done: 2) == "34 on your list · 2 done")
        #expect(DayCountWords.list(total: 36, done: 36) == "36 done")
        #expect(DayCountWords.plan(open: 37, timed: 1) == "37 to do today: 36 on your list, 1 at a set time")
        #expect(DayCountWords.plan(open: 5, timed: 0) == "5 to do today")
        // The Schedule's "1 at a set time" and the list's "36 on your list" add up to the day's "37 to do".
        let rows: [(DayRowKind, Int?)] = [(.event, 600), (.task, 700)] + Array(repeating: (.task, nil), count: 36)
        struct R: DayRow { var rowKind: DayRowKind; var start: Int?; var done = false; var isBand = false }
        let s = DaySummary(rows.map { R(rowKind: $0.0, start: $0.1) })
        #expect(s.scheduleLine == "1 event · 1 at a set time")
        #expect(s.headline == "1 event · 37 to do")
    }
}
