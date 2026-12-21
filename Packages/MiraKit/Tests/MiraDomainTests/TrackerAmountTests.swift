#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review W6 and W5: a number logs in one tap and says what it added; a countdown gone by
/// takes a new date.
@MainActor
@Suite("Tracker amounts")
struct TrackerAmountTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    private func runningTotal() throws -> Tracker {
        var c = TrackerConfig(mode: .number)
        c.number = .goal
        c.from = .typed
        return try commands.addTracker(name: "running", config: c, unit: "km", goal: 20).0
    }

    @Test func aTapAddsTheLastAmountOrOne() throws {
        let t = try runningTotal()
        #expect(queries.quickStep(for: t) == 1)
        _ = commands.add(5, to: t, on: today)
        #expect(queries.quickStep(for: t) == 5)
    }

    @Test func theToastSaysWhatWasAddedAndUndoTakesItBack() throws {
        let t = try runningTotal()
        _ = commands.add(5, to: t, on: today.adding(days: -1))
        let u = commands.add(2, to: t, on: today)
        #expect(u.message == "+2 · 7 of 20 km")
        try u.revert()
        #expect(queries.shownValue(of: t, on: today) == 5)
    }

    @Test func aDailyCountSaysToday() throws {
        var c = TrackerConfig(mode: .check)
        c.check = .count
        let t = try commands.addTracker(name: "glasses", config: c, unit: "glasses", goal: 8).0
        #expect(commands.add(1, to: t, on: today).message == "+1 · 1 of 8 glasses today")
    }

    @Test func aPassedCountdownTakesANewDate() throws {
        var c = TrackerConfig(mode: .number)
        c.number = .until
        c.day = today.adding(days: -3)
        let t = try commands.addTracker(name: "trip", config: c, kind: .countdown).0
        t.targetDay = today.adding(days: -3)
        let u = commands.setDay(t, to: today.adding(days: 30))
        #expect(t.config.day == today.adding(days: 30) && t.targetDay == today.adding(days: 30))
        try u.revert()
        #expect(t.config.day == today.adding(days: -3) && t.targetDay == today.adding(days: -3))
    }
}
#endif
