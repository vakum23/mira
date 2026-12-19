#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// The Today and trackers sweep (Design/audit/sweep-2026-12-19.md), one test per fix.
@MainActor
struct TodaySweepTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    /// Sweep 1: "+4 glasses" twice is 8, not 4 then 12 (each tap used to store the running total).
    @Test func amountLogsAddUp() throws {
        let c = PreviewWorld.commands(context)
        let (h, _) = try c.addHabit(title: "Water", rhythm: .amountPerDay(8), unit: "glasses")
        _ = c.log(h, on: today, value: 4)
        _ = c.log(h, on: today, value: 4)
        #expect(h.valuesByDay[today] == 8)
    }

    /// Sweep 3: a Mon/Wed habit isn't counted on a day it isn't due; weekly ones always count.
    @Test func onlyHabitsDueTodayAreCounted() throws {
        let c = PreviewWorld.commands(context)
        let off = Weekday.allCases.filter { $0 != today.weekday }.prefix(2)
        let (notToday, _) = try c.addHabit(title: "Swim", rhythm: .onDays(Array(off)))
        let (isToday, _) = try c.addHabit(title: "Stretch", rhythm: .onDays([today.weekday]))
        let (weekly, _) = try c.addHabit(title: "Run", rhythm: .timesPerWeek(3))
        let due = queries.habitsDue(on: today).map(\.id)
        #expect(!due.contains(notToday.id))
        #expect(due.contains(isToday.id))
        #expect(due.contains(weekly.id))
    }
}
#endif
