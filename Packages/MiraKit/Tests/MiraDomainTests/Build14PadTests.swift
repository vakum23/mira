#if canImport(SwiftData)
import Foundation
import SwiftUI
import Testing
import MiraCore
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, last batch part 3, the iPad (5.73 to 5.81).
@MainActor
@Suite("Build 14 iPad")
struct Build14PadTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    /// The text of a declaration, up to the next top-level one.
    static func body(of decl: String, in src: String) throws -> Substring {
        let start = try #require(src.range(of: decl))
        let rest = src[start.upperBound...]
        let end = rest.range(of: "\nstruct ")?.lowerBound ?? rest.range(of: "\n/// ")?.lowerBound ?? rest.endIndex
        return rest[..<end]
    }

    static func task(_ id: String, at start: Int? = nil, done: Bool = false) -> CalLine {
        CalLine(id: id, title: id, start: start, duration: 30, glyph: .task, done: done)
    }

    // MARK: 5.73

    /// Every task counted in the day's heading is somewhere on the page, on today too: the card
    /// said "6 to do" and showed the two with a time.
    @Test("5.73 Calendar's day lists every task, today included")
    func everyTaskIsOnTheDay() {
        let lines = [Self.task("standup", at: 9 * 60), Self.task("lunch", at: 12 * 60),
                     Self.task("email"), Self.task("laundry"), Self.task("call mum"), Self.task("read"),
                     CalLine(id: "dinner", title: "dinner", start: 19 * 60, duration: 60, glyph: .event)]
        let tasks = Set(lines.filter { $0.glyph == .task }.map(\.id))
        for style in [CalendarView.DayStyle.agenda, .blocks, .journal] {
            let shown = Set((DayPage.mainTasks(style: style, lines) + DayPage.sideTasks(style: style, lines)).map(\.id))
            #expect(shown == tasks, "\(style)")
        }
        // Beside Blocks, today's side holds what has no set time.
        let side = DayPage.beside(style: .blocks, lines) ?? []
        #expect(Set(DayPage.sideTasks(style: .blocks, lines).map(\.id)) == ["email", "laundry", "call mum", "read"])
        #expect(DayPage.todaySideTitle(side) == "No set time")
        #expect(DayPage.todaySideTitle(lines) == "To do")
    }

    @Test("5.73 Today's side lists its tasks on iPad and Mac, links in one line under them")
    func todaySideIsDrawn() throws {
        let src = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        let first = try Self.body(of: "private func sideFirst(", in: src)
        #expect(first.contains("DueOnDayCard(day: day, lines: lines, open: open, title: Self.todaySideTitle(lines))"))
        // The Mac no longer skips the side list on today.
        #expect(!src.contains("if let rest = beside(lines), day != today"))
        // Open Today and Plan tomorrow are one line, not a card of two rows.
        let links = try Self.body(of: "struct TodayLinks: View {", in: src)
        #expect(!links.contains("Card {"))
        #expect(TodayLinks.words == ["Open Today", "Plan tomorrow"])
        // Where one line doesn't fit (the largest text in the iPad's side), they stack instead of
        // widening the page past the screen.
        #expect(links.contains("ViewThatFits(in: .horizontal)"))
        // Calendar's scales, views and gear: one row where it fits, else two (largest text, iPad).
        let kit = try Self.source("MiraFeatures/Calendar/CalendarKit.swift")
        let head = try Self.body(of: "private var wideHead: some View {", in: kit)
        #expect(head.contains("ViewThatFits(in: .horizontal)"))
        let side = try Self.body(of: "private func side(_ lines: [CalLine])", in: src)
        let list = try #require(side.range(of: "sideFirst(rest)"))
        let line = try #require(side.range(of: "TodayLinks("))
        #expect(list.lowerBound < line.lowerBound)
    }

    // MARK: 5.74

    @Test("5.74 Inbox in portrait: what's waiting comes first")
    func inboxWaitingFirst() throws {
        #expect(InboxView.portraitOrder.first == .waiting)
        #expect(Set(InboxView.portraitOrder) == [.waiting, .filed, .miraDid])
        let src = try Self.source("MiraFeatures/Inbox/InboxView.swift")
        #expect(src.contains("ForEach(Self.portraitOrder"))
    }

    // MARK: 5.75

    @Test("5.75 Earlier has no tick while something in it is open, and names it first")
    func earlierNamesTheOpenOne() {
        let folded = [SchedEntry(id: "a", title: "morning routine", start: 360, duration: 30, glyph: .routine),
                      SchedEntry(id: "b", title: "team standup", start: 400, duration: 15, glyph: .event),
                      SchedEntry(id: "c", title: "lunch", start: 420, duration: 30, glyph: .task)]
        let open = StationerySchedule.earlierOpen(folded)
        #expect(open?.id == "c")
        #expect(StationerySchedule.earlierRest(folded, open: open!) == "lunch · 2 more")
        let alone = [SchedEntry(id: "c", title: "lunch", start: 420, duration: 30, glyph: .loop)]
        #expect(StationerySchedule.earlierRest(alone, open: alone[0]) == "lunch")
        // All done: no open one, so the tick and the titles come back.
        let done = folded.map { e in var e = e; e.done = true; return e }
        #expect(StationerySchedule.earlierOpen(done) == nil)
    }

    @Test("5.75 The fold line draws its tick only when nothing in it is open")
    func earlierTickIsConditional() throws {
        let src = try Self.source("MiraFeatures/Today/StationerySchedule.swift")
        let fold = try Self.body(of: "private var foldLine: some View {", in: src)
        #expect(fold.contains("else if open == nil { LineIcon(.check, size: 12) }"))
        #expect(fold.contains("Button { toggle(open) }"))
    }

    // MARK: 5.76

    @Test("5.76 Week: a task's box ticks, timed or not; the row says No set time")
    func weekBoxesTick() throws {
        #expect(WeekTaskBox.ticks(Self.task("email")))
        #expect(!WeekTaskBox.ticks(CalLine(id: "e", title: "e", start: 60, duration: 30, glyph: .event)))
        #expect(WeekGrid.noSetTime == "No set time")
        let src = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        #expect(!src.contains(#"rowLabel("NO TIME")"#))
        let untimed = try Self.body(of: "private func untimed(_ d: LocalDay", in: src)
        #expect(untimed.contains("WeekTaskBox(line: t, size: 8) { tick(t) }"))
        let block = try Self.body(of: "struct WeekBlock: View {", in: src)
        #expect(!block.contains("LineGlyph("))
        #expect(block.contains("WeekTaskBox(line: line, size: 8, tick: tick)"))
        let box = try Self.body(of: "struct WeekTaskBox: View {", in: src)
        #expect(box.contains("Button(action: tick)"))
    }

    // MARK: 5.77

    @Test("5.77 Month habits keep the row of days and drop the bar")
    func monthHabitsHaveNoBar() throws {
        let src = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        let card = try Self.body(of: "struct MonthHabitsCard: View {", in: src)
        #expect(!card.contains("ProgressLine("))
        #expect(card.contains("ForEach(days, id: \\.self)"))
    }

    // MARK: 5.78

    @Test("5.78 Calendar calls the notebook Pages, card and link alike")
    func pagesEverywhere() throws {
        #expect(CalStyleNames.label(CalendarView.DayStyle.journal.rawValue) == "Pages")
        #expect(WrittenCard.title == "Pages")
        #expect(WrittenCard.link == "Pages →")
        let src = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        #expect(!src.contains(#"CalCardHead("Written""#))
        #expect(!src.contains(#""Journal →""#))
    }

    // MARK: 5.79

    @Test("5.79 Next step says which milestone it's in, or nothing")
    func nextStepMilestone() throws {
        #expect(ProjectPage.milestoneLine("find a venue") == "In find a venue")
        #expect(ProjectPage.milestoneLine(nil) == nil)
        #expect(ProjectPage.milestoneLine("  ") == nil)
        let src = try Self.source("MiraFeatures/Vision/VisionView.swift")
        #expect(!src.contains(#"Text("· \(m.title)")"#))
    }

    // MARK: 5.80

    @Test("5.80 Lists come first, five, then N more")
    func listsFirst() throws {
        for (count, all, rows, more) in [(3, false, 3, 0), (5, false, 5, 0), (12, false, 5, 7), (12, true, 12, 0)] {
            let cut = ListsShelf.shown(count, all: all)
            #expect(cut.rows == rows && cut.more == more, "\(count) lists, all: \(all)")
        }
        #expect(ListsShelf.rowHeight >= HitSize.full)
        let src = try Self.source("MiraFeatures/Library/CollectionsAndPeople.swift")
        let list = try Self.body(of: "struct CollectionsList: View {", in: src)
        let shelf = try #require(list.range(of: "if hasLists { ListsShelf("))
        let grid = try #require(list.range(of: "LazyVGrid("))
        #expect(shelf.lowerBound < grid.lowerBound)
    }

    // MARK: 5.81

    @Test("5.81 On iPad a row's right edge stops clear of the +")
    func padRowsClearTheAdd() {
        let base = MiraLayout.padP.pageInsets(top: 18, bottom: 28)
        for layout in [MiraLayout.padP, .padL] {
            let e = PagePadding.clearOfAdd(layout.pageInsets(top: 18, bottom: 28), layout: layout, addShows: true)
            #expect(e.trailing >= FloatingAdd.padInset + FloatingAdd.size)
            #expect(e.leading == base.leading)
            // No + on the page: the usual edge.
            #expect(PagePadding.clearOfAdd(base, layout: layout, addShows: false).trailing == base.trailing)
        }
        // iPhone keeps its width; the Mac has no floating +.
        let phone = MiraLayout.phone.pageInsets(top: 8, bottom: 28)
        #expect(PagePadding.clearOfAdd(phone, layout: .phone, addShows: true).trailing == phone.trailing)
    }
}
#endif
