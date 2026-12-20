#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain

/// Feature review parts 10 and 11 (widgets, the Watch): the rules the widgets, Siri and the
/// Watch now share with Today.
@MainActor
struct WidgetsWatchReviewTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    var commands: Commands { Commands(context: context, today: { Self.day }) }
    static let day = LocalDay(iso: "2026-12-17")!

    func defaults() -> UserDefaults { UserDefaults(suiteName: "mira-test-\(UUID())")! }

    /// Widgets 5 / architect 4: one tap rule. A tick ticks and unticks; an amount habit adds its
    /// step every time; a habit read from Apple Health takes no tap.
    @Test func oneTapForAHabit() throws {
        let c = commands
        let (tick, _) = try c.addHabit(title: "stretch", rhythm: .daily)
        #expect(c.tap(tick, on: Self.day) != nil)
        #expect(queries.stats(for: tick, today: Self.day).isDoneToday)
        #expect(c.tap(tick, on: Self.day)?.message == "Not done")
        #expect(!queries.stats(for: tick, today: Self.day).isDoneToday)

        let (water, _) = try c.addHabit(title: "water", rhythm: .amountPerDay(8))
        _ = c.tap(water, on: Self.day)
        _ = c.tap(water, on: Self.day)
        #expect(queries.stats(for: water, today: Self.day).todayValue == 8)

        let (steps, _) = try c.addHabit(title: "steps", rhythm: .amountPerDay(10_000))
        steps.sourceRaw = HabitSource.health.rawValue
        #expect(c.tap(steps, on: Self.day) == nil)
        #expect((steps.logs ?? []).isEmpty)
    }

    /// Architect 5: a yes/no answered Yes then No reads as No, as on Today.
    @Test func theLatestAnswerCounts() async throws {
        var yesNo = TrackerConfig(); yesNo.mode = .check; yesNo.check = .yesNo
        let (t, _) = try commands.addTracker(name: "Flossed", config: yesNo)
        #expect(queries.answer(t, on: Self.day) == nil)
        _ = commands.log(t, on: Self.day, value: 1)
        try? await Task.sleep(for: .milliseconds(5))
        _ = commands.log(t, on: Self.day, value: 0)
        #expect(queries.answer(t, on: Self.day) == 0)
        #expect(t.total(on: Self.day) == 1, "the sum would have said yes")
    }

    /// Widgets 1: Health and calendar readings reach the widgets for today only.
    @Test func readingsAreSharedForOneDay() {
        let d = defaults()
        let id = UUID()
        #expect(TrackerReadings.save([id: 9_240], day: "2026-12-17", d))
        #expect(!TrackerReadings.save([id: 9_240], day: "2026-12-17", d), "nothing changed, nothing to reload")
        #expect(TrackerReadings.load(day: "2026-12-17", d)[id] == 9_240)
        #expect(TrackerReadings.load(day: "2026-12-18", d).isEmpty, "yesterday's steps aren't today's")
    }

    /// Widgets 14: the Today widget shows the sky Today read, or none.
    @Test func theSkyIsSharedForOneDay() {
        let d = defaults()
        #expect(SkyShare.line(day: "2026-12-17", d) == nil)
        SkyShare.save(day: "2026-12-17", temperature: 57, summary: "Clear and bright", d)
        #expect(SkyShare.line(day: "2026-12-17", d) == "57° · Clear and bright")
        #expect(SkyShare.line(day: "2026-12-18", d) == nil)
    }

    /// Watch A4: the Watch's nudge comes from her saved settings: reminders off means no card.
    @Test func theWatchNudgeFollowsHerSettings() throws {
        let (vet, _) = try commands.add(EntryDraft(kind: .task, title: "call the vet", day: Self.day, startMinute: 15 * 60, durationMinutes: 30))
        let on = queries.plannedNudges(today: Self.day, minuteNow: 14 * 60, settings: .standard, preferences: Preferences())
        #expect(on.contains { $0.kind == .reminder && $0.subjectID == vet.id.uuidString })
        var off = NudgeSettings.standard
        off.enabled.remove(.reminder)
        let none = queries.plannedNudges(today: Self.day, minuteNow: 14 * 60, settings: off, preferences: Preferences())
        #expect(!none.contains { $0.kind == .reminder })
    }
}
#endif
