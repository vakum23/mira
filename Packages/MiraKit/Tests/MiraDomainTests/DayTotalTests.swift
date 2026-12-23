#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
@testable import MiraFeatures
import MiraPreviewData

/// Build 13, spec 1.9 and 3.12: one "set a day's total" for tracker tiles and amount habits, so a
/// wrong number can be corrected after the toast; Apple Health's numbers can't be typed over; an
/// amount goal is typed, not stepped.
@MainActor
@Suite("A day's total")
struct DayTotalTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    let today = LocalDay(iso: "2026-12-17")!
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context, today: { today }) }
    var queries: Queries { Queries(context) }

    func count(_ name: String) throws -> Tracker {
        var c = TrackerConfig(mode: .check)
        c.check = .count
        return try commands.addTracker(name: name, config: c, unit: "cups", goal: 6).0
    }

    @Test func aTrackersDayTotalIsReplacedAndUndone() throws {
        let t = try count("cups of coffee")
        _ = commands.log(t, on: today, value: 3)
        _ = commands.log(t, on: today, value: 2)
        #expect(queries.dayTotal(of: t, on: today) == 5)
        let undo = try #require(try commands.setTotal(t, on: today, to: 2))
        #expect(queries.dayTotal(of: t, on: today) == 2, "a wrong number brought down, not only added to")
        try undo.revert()
        #expect(queries.dayTotal(of: t, on: today) == 5)
        // Another day's total, then nothing at all.
        let yesterday = today.adding(days: -1)
        _ = try commands.setTotal(t, on: yesterday, to: 4)
        #expect(queries.dayTotal(of: t, on: yesterday) == 4 && queries.dayTotal(of: t, on: today) == 5)
        _ = try commands.setTotal(t, on: yesterday, to: 0)
        #expect(queries.dayTotal(of: t, on: yesterday) == 0)
        #expect(try commands.setTotal(t, on: today, to: 5) == nil, "the same total changes nothing")
        #expect(throws: DomainError.invalidAmount) { try commands.setTotal(t, on: today, to: -1) }
    }

    @Test func aRunningTotalSetsTheDaysShare() throws {
        var c = TrackerConfig(mode: .number)
        c.number = .total
        c.from = .typed
        let t = try commands.addTracker(name: "km cycled", config: c, unit: "km").0
        _ = commands.add(10, to: t, on: today.adding(days: -2))
        _ = commands.add(7, to: t, on: today)
        _ = try commands.setTotal(t, on: today, to: 5)
        #expect(queries.shownValue(of: t, on: today) == 15, "the earlier days stay; only today's share changed")
        #expect(queries.runsOn(t))
    }

    @Test func healthAndCalendarValuesAreNotTyped() throws {
        var c = TrackerConfig(mode: .number)
        c.from = .health
        let t = try commands.addTracker(name: "flights climbed", config: c).0
        #expect(!queries.takesDayTotal(t))
        #expect(try commands.setTotal(t, on: today, to: 3) == nil)
    }

    @Test func whichTrackersTakeADayTotal() throws {
        #expect(queries.takesDayTotal(try count("glasses")))
        var yes = TrackerConfig(mode: .check)
        yes.check = .yesNo
        #expect(!queries.takesDayTotal(try commands.addTracker(name: "flossed", config: yes).0), "a yes or no has no total")
        var until = TrackerConfig(mode: .number)
        until.number = .until
        #expect(!queries.takesDayTotal(try commands.addTracker(name: "a trip", config: until).0))
    }

    @Test func theSheetIsSharedAndTheTilesOpenIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func read(_ p: String) throws -> String { try String(contentsOf: root.appendingPathComponent("Sources/" + p), encoding: .utf8) }
        let today = try read("MiraFeatures/Today/TodayView.swift")
        #expect(today.contains("DayTotalSheet(tracker: t, day: today)"), "a tracker's Set amount opens the shared sheet")
        let tiles = try read("MiraFeatures/Today/TrackerTiles.swift")
        #expect(!tiles.contains("\"Other amount\""), "one word: Set amount")
        #expect(tiles.contains("TileButton(\"Set amount\""))
        let check = try read("MiraDesign/HabitCheck.swift")
        #expect(check.contains("DayTotalSheet(habit: habit, day: day)"), "a long press on an amount habit's circle opens the same sheet")
        let sheet = try read("MiraDesign/DayTotalSheet.swift")
        #expect(sheet.contains("DayPicker("), "the day is the shared themed date picker")
        #expect(sheet.contains("if fromHealth {"), "Apple Health's numbers are shown, not typed")
    }

    // MARK: Spec 3.12

    @Test func anAmountGoalIsTyped() throws {
        #expect(HabitEditSheet.amount(from: "10,000") == 10_000)
        #expect(HabitEditSheet.amount(from: "10000") == 10_000)
        #expect(HabitEditSheet.amount(from: "2,5") == 2.5)
        #expect(HabitEditSheet.amount(from: "2.5") == 2.5)
        #expect(HabitEditSheet.amount(from: "1,234,567") == 1_234_567)
        #expect(HabitEditSheet.amount(from: "") == nil)
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let src = try String(contentsOf: root.appendingPathComponent("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift"), encoding: .utf8)
        #expect(src.contains("NumberField(placeholder: \"10,000\", text: $amountText"))
        #expect(!src.contains("range: 1...100_000"), "no stepper for an amount goal")
    }
}
#endif
