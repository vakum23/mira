import Foundation
import Testing
import CoreGraphics
import MiraCore
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14: the batch 2 and 3 leftovers (2.3 in part, 2.8, 2.12, 2.14, 3.8, 3.9) and the
/// trackers' presses and Delete (5.94, 5.95).
@MainActor
struct Build14LeftoversTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    // 2.3
    @Test func pressingAThingOpensThatThing() throws {
        let cal = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        // Week's all-day bar opens its event, not the day.
        #expect(cal.contains("Button { open(.event(s.event)) } label: {"))
        #expect(!cal.contains("Button { openDay(max(s.from, days[0])) } label: {"))
        // Span chips open their event; deadlines in the day strip and the week open their project.
        #expect(cal.contains("SpanChip(span: s, day: day, open: { open(.event(s.event)) })"))
        #expect(cal.contains("SpanChip(span: s, day: d, open: { open(.event(s.event)) })"))
        #expect(cal.components(separatedBy: "openProject(d.project.id").count == 2)
        #expect(cal.contains("openProject(x.project.id"))
        // This week's lines in Anytime open their thing; words and place tiles open their tracker.
        let vision = try Self.source("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.contains("Button { openLine(l, on: d) } label: {"))
        #expect(vision.contains("session.opening = .entry(item.entry.id)"))
        let tiles = try Self.source("MiraFeatures/Today/TrackerTiles.swift")
        #expect(tiles.contains("WordsTile(tracker: tracker).modifier(OpensTracker(tracker: tracker))"))
        #expect(tiles.contains("PlaceTile(tracker: tracker, today: today).modifier(OpensTracker(tracker: tracker))"))
    }

    // 2.8
    @Test func anytimeRowsSayPickADay() throws {
        #expect(PickADayButton.words == "Pick a day")
        let vision = try Self.source("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(!vision.contains("Button(\"Plan it\")"))
        #expect(vision.contains("PickADayButton(title: e.title) { moving = e }"))
        let today = try Self.source("MiraFeatures/Today/TodayCards.swift")
        #expect(today.contains("PickADayButton(title: entry.title) { picking = entry }"))
        #expect(!today.contains("Button(\"Today\") { session.perform { $0.move(entry, to: .day(today)) } }"))
        // "Today" stays first in the row's menu.
        #expect(today.contains("TaskRowMenuItems(today: { session.perform { $0.move(entry, to: .day(today)) } }"))
    }

    // 2.12
    @Test func swipesAreSidewaysAndClearOfTheEdge() {
        #expect(SwipeRule.row(dx: 90, dy: 10, startX: 100) == .tick)
        #expect(SwipeRule.row(dx: -60, dy: 5, startX: 200) == .reveal)
        #expect(SwipeRule.row(dx: 30, dy: 2, startX: 100) == .none, "too short")
        #expect(SwipeRule.row(dx: 90, dy: 80, startX: 100) == .none, "a scroll, not a swipe")
        #expect(SwipeRule.row(dx: 120, dy: 0, startX: 8) == .none, "the system's back swipe")
        #expect(SwipeRule.page(dx: -80, dy: 4, startX: 200) == 1)
        #expect(SwipeRule.page(dx: 80, dy: 4, startX: 200) == -1)
        #expect(SwipeRule.page(dx: 80, dy: 4, startX: 10) == 0)
        #expect(SwipeRule.page(dx: 30, dy: 0, startX: 200) == 0)
        #expect(TaskSwipe.actions(move: {}, delete: {}).map(\.label) == ["Move", "Delete"])
        #expect(TaskSwipe.actions(today: {}, move: {}, delete: {}).map(\.label) == ["Today", "Move", "Delete"])
        #expect(TaskSwipe.actions(move: {}, delete: {}).last?.destructive == true)
    }

    @Test func swipesAreWiredWhereTheSpecSays() throws {
        let today = try Self.source("MiraFeatures/Today/TodayCards.swift")
        #expect(today.contains(".rowSwipe(tick: toggle, actions: TaskSwipe.actions(move: move, deleteWord: deleteWord, delete: delete))"))
        #expect(today.contains(".pageSwipe { step in session.opening = .day(today.adding(days: step)); openPlace(.calendar) }"))
        let cal = try Self.source("MiraFeatures/Calendar/CalendarKit.swift")
        #expect(cal.contains(".pageSwipe { $0 > 0 ? goNext() : goPrev() }"))
        let vision = try Self.source("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.contains(".rowSwipe(tick:"))
        // Touch screens only: the Mac keeps its pointer.
        let swipe = try Self.source("MiraDesign/Swipe.swift")
        #expect(swipe.components(separatedBy: "@Environment(\\.touchSizes)").count == 3)
    }

    // 2.14
    @Test func phoneProjectsFindByPullingDown() {
        #expect(ProjectsList.phoneFindFrom == 8)
        #expect(!ProjectsList.findsOnPhone(count: 8, finding: true))
        #expect(ProjectsList.findsOnPhone(count: 9, finding: true))
        #expect(!ProjectsList.findsOnPhone(count: 30, finding: false))
        #expect(ProjectsList.pulled(top: 120, rest: 60))
        #expect(!ProjectsList.pulled(top: 80, rest: 60))
        #expect(!ProjectsList.pulled(top: 20, rest: 60), "scrolling up isn't a pull")
    }

    // 3.8
    @Test func aFreeBandOpensItsHours() throws {
        let marks = StationerySchedule.keptOpen([15..<21])
        let open = HourScale(first: 14, last: 23, hourHeight: 50, busy: [21 * 60..<22 * 60], marks: [14 * 60 + 20] + marks)
        #expect(open.folds.isEmpty, "the opened stretch shows its hours")
        let shut = HourScale(first: 14, last: 23, hourHeight: 50, busy: [21 * 60..<22 * 60], marks: [14 * 60 + 20])
        #expect(shut.folds == [15..<21])
        let sched = try Self.source("MiraFeatures/Today/StationerySchedule.swift")
        #expect(sched.contains("Button { openFolds.insert(f) } label: {"))
    }

    // 3.9
    @Test func todayHasADayBackAndADayOn() {
        let thu = LocalDay(year: 2026, month: 12, day: 17)!
        let links = TodayHeader.dayLinks(today: thu)
        #expect(links.map(\.words) == ["‹ Wed", "Fri ›"])
        #expect(links.map(\.day) == [thu.adding(days: -1), thu.adding(days: 1)])
        #expect(links.map(\.said) == ["Open yesterday in Calendar", "Open tomorrow in Calendar"])
    }

    // 5.94
    @Test func pressingATrackerOpensThatTracker() throws {
        #expect(TrackerPress.target(manual: true) == .amount)
        #expect(TrackerPress.target(manual: false) == .settings)
        let grid = try Self.source("MiraFeatures/Today/TrackersGrid.swift")
        // Only the "Add a tracker" tile opens the list of trackers.
        #expect(grid.components(separatedBy: "ui.library = true").count == 2)
        #expect(grid.contains("Button { ui.library = true } label: {\n            VStack(spacing: 4) {\n                LineIcon(.plus"))
        let flow = try Self.source("MiraFeatures/Today/TrackerFlow.swift")
        #expect(flow.contains(".onTapGesture { if let item = session.queries.item(of: tracker) { ui.opened = item } }"))
    }

    // 5.95
    @Test func deleteLivesInTheTrackersOwnSheetAndMenu() throws {
        let builder = try Self.source("MiraFeatures/Today/TrackerBuilder.swift")
        let row = try #require(builder.range(of: "private func row(_ t: Tracker"))
        let rowBody = builder[row.lowerBound...].prefix(1400)
        #expect(!rowBody.contains("Delete tracker"), "the Trackers list keeps order and edit only")
        let sheet = try #require(builder.range(of: "struct TrackerBuilderSheet"))
        #expect(builder[sheet.lowerBound...].contains("Button(\"Delete tracker\") { session.perform { $0.remove(tracker) }; dismiss() }"))
        let grid = try Self.source("MiraFeatures/Today/TrackersGrid.swift")
        #expect(grid.contains("Button(\"Delete tracker\", role: .destructive) { session.perform { $0.remove(t) } }"))
    }
}
