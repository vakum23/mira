import Testing
@testable import MiraCore

struct DaySummaryTests {
    struct Row: DayRow, Equatable {
        var name: String
        var rowKind: DayRowKind = .task
        var start: Int? = nil
        var done = false
        var isBand = false
    }

    /// astrid's day: 6 events, a work block, 15 open tasks and 20 ticked.
    static var full: [Row] {
        (0..<15).map { Row(name: "open \($0)") } + (0..<20).map { Row(name: "done \($0)", done: true) }
            + (0..<6).map { Row(name: "event \($0)", rowKind: .event, start: 1200 - $0 * 60) }
            + [Row(name: "work", rowKind: .event, start: 540, isBand: true)]
    }

    @Test func aFullDayFoldsAndCounts() {
        let s = DaySummary(Self.full)
        #expect(s.headline == "6 events · 15 to do")
        #expect(s.foldsAnyTime)
        #expect(s.anyTime.count == 15 && s.ticked.count == 20 && s.bands.map(\.name) == ["work"])
        #expect(s.timed.map { $0.start! } == [900, 960, 1020, 1080, 1140, 1200])
    }

    @Test func aFullDayCardShowsEventsThenThreeTasks() {
        let c = DaySummary(Self.full).card()
        #expect(c.timed.count == 6)
        #expect(c.tasks.map(\.name) == ["open 0", "open 1", "open 2"])
        #expect(c.more == 12 && c.done == 20)
        let all = DaySummary(Self.full).card(tasks: nil)
        #expect(all.tasks.count == 15 && all.more == 0)
    }

    @Test func fiveOpenTasksShowWithoutAFoldAndSixFold() {
        #expect(!DaySummary((0..<5).map { Row(name: "\($0)") }).foldsAnyTime)
        #expect(DaySummary((0..<6).map { Row(name: "\($0)") }).foldsAnyTime)
        // Ticked ones don't count towards it.
        #expect(!DaySummary((0..<30).map { Row(name: "\($0)", done: $0 >= 5) }).foldsAnyTime)
    }

    @Test func timedTasksCountButTickedOnesLeaveTheCard() {
        let s = DaySummary([Row(name: "a", start: 600), Row(name: "b", start: 660, done: true), Row(name: "walk", rowKind: .loop, start: 700),
                            Row(name: "night", rowKind: .routine, start: 1300)])
        #expect(s.toDo == 2 && s.done == 1)
        #expect(s.timed.count == 4, "the Agenda keeps a ticked thing at its time")
        #expect(s.card().timed.map(\.name) == ["a", "walk", "night"])
    }

    @Test func aLongTaskIsABandAndStillCounts() {
        // A 4-hour task is drawn as a band, but it is still one of the day's tasks: "to do" and
        // Close out's "N of M" (taskCount) must give the same number.
        let s = DaySummary([Row(name: "study", start: 540, isBand: true), Row(name: "move", start: 600, done: true, isBand: true),
                            Row(name: "work", rowKind: .event, start: 540, isBand: true), Row(name: "a")])
        #expect(s.bands.count == 3)
        #expect(s.toDo == 2 && s.done == 1, "the work band is an event, not a task")
        #expect(s.headline == "2 to do")
        #expect(s.scheduleLine == "1 at a set time")
    }

    @Test func wordsForQuietDays() {
        #expect(DaySummary([Row]()).headline == "" && DaySummary([Row]()).isEmpty)
        #expect(DaySummary([Row(name: "a", done: true)]).headline == "1 done")
        #expect(DaySummary([Row(name: "a", rowKind: .event, start: 1)]).headline == "1 event")
        let birthday = DaySummary([Row(name: "birthday", rowKind: .event)])
        #expect(birthday.allDay.count == 1 && birthday.card().timed.count == 1 && !birthday.isEmpty)
    }

    @Test func aMonthCellNeverHidesAnythingWithoutCountingIt() {
        #expect(MonthCellFill(barRows: 0, due: 0, events: 3) == MonthCellFill(barRows: 0, due: 0, events: 3, room: 3))
        for bars in 0...2 { for due in 0...4 { for events in 0...6 {
            let f = MonthCellFill(barRows: bars, hiddenBars: 1, due: due, events: events)
            #expect(bars + f.due + f.events <= 3)
            #expect(f.due + f.events + f.more == due + events + 1)
        } } }
    }

    @Test func barsKeepTheirOwnLines() {
        let d = LocalDay(iso: "2026-12-14")!
        func bar(_ a: Int, _ b: Int) -> ClosedRange<LocalDay> { d.adding(days: a)...d.adding(days: b) }
        #expect(BarLanes.pack([bar(0, 2), bar(1, 1), bar(3, 5), bar(4, 6)]) == [0, 1, 0, 1])
        #expect(BarLanes.pack([bar(2, 2), bar(0, 6)]) == [1, 0])
        #expect(BarLanes.pack([]).isEmpty)
    }

    @Test func aNarrowColumnSaysWhatDidNotFit() {
        let p = TimeLanes.place([600..<660, 600..<660, 600..<660, 630..<700, 720..<750], max: 2)
        #expect(p.map(\.lane) == [0, 1, nil, nil, 0])
        #expect(p[1].more == 2 && p[0].more == 0)
        #expect(p[0].of == 2 && p[4].of == 1)
        #expect(TimeLanes.place([600..<660, 660..<700], max: 2).allSatisfy { $0.lane == 0 && $0.of == 1 })
        // A chain that touches through a neighbour shares one set of columns: none drawn over another.
        let chain = TimeLanes.place([600..<720, 610..<640, 615..<645, 650..<720], max: 3)
        #expect(chain.map(\.lane) == [0, 1, 2, 1])
        #expect(chain.allSatisfy { $0.of == 3 })
        // An event, a timed task and a repeating task at 9 PM, two columns wide: two side by side, "+1".
        let nine = TimeLanes.place([1260..<1320, 1275..<1305, 1275..<1305], max: 2)
        #expect(nine.map(\.lane) == [0, 1, nil] && nine[1].more == 1)
    }

    @Test func anOpenDayStartsAtTheCurrentHour() {
        let h = { ScheduleStart.hour(now: $0, starts: $1, from: 7, to: 23) }
        #expect(h(14 * 60 + 20, []) == 14)
        #expect(h(14 * 60 + 20, [16 * 60]) == 14)
        #expect(h(14 * 60 + 20, [9 * 60, 16 * 60]) == nil, "something came before now, so the page is as it was")
        #expect(h(5 * 60, []) == 7)
        #expect(h(23 * 60 + 30, []) == 21, "never an empty page late at night")
    }
}

/// UX review P1: Today's Schedule counts only what has a time; the list counts the rest.
struct ScheduleLineTests {
    struct R: DayRow { var rowKind: DayRowKind; var start: Int?; var done = false; var isBand = false }
    @Test func theScheduleCountsWhatItShows() {
        var rows = [R(rowKind: .event, start: 600), R(rowKind: .task, start: 700)]
        rows += (0..<36).map { _ in R(rowKind: .task, start: nil) }
        let s = DaySummary(rows)
        #expect(s.headline == "1 event · 37 to do")
        #expect(s.scheduleLine == "1 event · 1 at a set time")
        #expect(DaySummary([R(rowKind: .task, start: 700, done: true)]).scheduleLine == "1 done")
    }

    /// Build 14 review (AC): a name in a month cell takes a second line when the cell has room.
    @Test func monthCellNamesWrapIntoSpareLines() {
        let one = MonthCellFill(barRows: 0, due: 0, events: 1)
        #expect(one.spare == 2 && one.lines(at: 0) == 2)
        let two = MonthCellFill(barRows: 0, due: 1, events: 1)
        #expect(two.spare == 1 && two.lines(at: 0) == 2 && two.lines(at: 1) == 1)
        #expect(MonthCellFill(barRows: 0, due: 0, events: 3).lines(at: 0) == 1)
        // With "+N more" showing, no name wraps: the cell is full.
        #expect(MonthCellFill(barRows: 2, due: 0, events: 3).spare == 0)
    }
}
