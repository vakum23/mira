#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraPreviewData

/// Build 13, spec 1.10 and 1.6: the one habit circle. A tap on the circle logs (or unlogs) the
/// day with the shared toast and Undo, on today or a past day; an amount adds its step; a rest day
/// and a day to come have no circle; a day's total can be set and put back. Made-up habits only.
@MainActor
@Suite("The habit circle")
struct HabitCheckTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    /// Thursday, Dec 17 2026.
    let today = LocalDay(iso: "2026-12-17")!
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context, today: { today }) }
    var queries: Queries { Queries(context) }

    func session() -> MiraSession {
        let defaults = UserDefaults(suiteName: "habit-check-\(UUID().uuidString)")!
        let t = today
        return MiraSession(context: context, today: { t }, defaults: defaults)
    }

    func habit(_ title: String, _ rhythm: HabitRhythm, unit: String? = nil) throws -> Habit {
        let (h, _) = try commands.addHabit(title: title, rhythm: rhythm, unit: unit)
        h.startedOn = today.adding(days: -30)
        return h
    }

    // MARK: Marks

    @Test func aCheckHabitTogglesFromItsCircleWithUndoInTheToast() throws {
        let s = session()
        let h = try habit("stretch / ten minutes", .daily)
        #expect(queries.mark(of: h, on: today, today: today) == .open(progress: 0))
        s.tapHabit(h, on: today)
        #expect(queries.mark(of: h, on: today, today: today) == .done)
        #expect(s.toasts.current?.message == "stretch / ten minutes · done")
        s.toasts.performUndo()
        #expect(queries.mark(of: h, on: today, today: today) == .open(progress: 0), "Undo on the toast takes the tick back")
        s.tapHabit(h, on: today)
        s.tapHabit(h, on: today)
        #expect(!queries.isMet(h, on: today), "a second tap on a ticked circle unticks it")
        #expect(s.toasts.current?.message == "stretch / ten minutes · not done")
        s.toasts.performUndo()
        #expect(queries.isMet(h, on: today), "Undo on an untick ticks it again")
    }

    @Test func anAmountHabitAddsItsStepOnEachTap() throws {
        let s = session()
        let h = try habit("pages of a novel", .amountPerDay(20), unit: "pages")
        s.tapHabit(h, on: today)
        #expect(queries.total(of: h, on: today) == 10)
        #expect(s.toasts.current?.message == "pages of a novel · +10 pages")
        #expect(queries.mark(of: h, on: today, today: today) == .open(progress: 0.5))
        s.tapHabit(h, on: today)
        #expect(queries.mark(of: h, on: today, today: today) == .done)
        s.tapHabit(h, on: today)
        #expect(queries.total(of: h, on: today) == 30, "a met amount still adds: it never unlogs")
        s.toasts.performUndo()
        #expect(queries.total(of: h, on: today) == 20)
    }

    @Test func aRestDayHasNoCircleAndSaysWhenItsNext() throws {
        // Mondays and Fridays; today is a Thursday.
        let h = try habit("swim laps", .onDays([.monday, .friday]))
        let mark = queries.mark(of: h, on: today, today: today)
        #expect(mark == .rest(next: today.adding(days: 1)))
        #expect(!mark.isCircle && !mark.logs, "a rest day is a flat dash, nothing to press")
        #expect(HabitCheck.spoken(h, mark: mark, today: today) == "swim laps, rest day, next Friday")
        // "Log anyway" from the row's menu still logs it, with Undo.
        let s = session()
        s.logHabitAnyway(h, on: today)
        #expect(queries.total(of: h, on: today) == 1)
        #expect(s.toasts.current?.message == "swim laps · done")
        s.toasts.performUndo()
        #expect(queries.total(of: h, on: today) == 0)
    }

    @Test func aDayToComeIsFlat() throws {
        let h = try habit("floss", .daily)
        let mark = queries.mark(of: h, on: today.adding(days: 1), today: today)
        #expect(mark == .future)
        #expect(!mark.isCircle)
    }

    @Test func aHealthHabitIsNotTicked() throws {
        let h = try habit("steps outside", .amountPerDay(8000), unit: "steps")
        h.source = .health
        let s = session()
        s.tapHabit(h, on: today)
        #expect(queries.total(of: h, on: today) == 0, "Apple Health fills it; a tap logs nothing")
        if case .health = queries.mark(of: h, on: today, today: today) {} else { Issue.record("a Health habit's mark") }
        #expect(try commands.setTotal(h, on: today, to: 5) == nil)
    }

    @Test func theCirclesWordsForVoiceOver() throws {
        let h = try habit("journal", .daily)
        #expect(HabitCheck.actionLabel(h, mark: .open(progress: 0)) == "Mark journal done")
        #expect(HabitCheck.actionLabel(h, mark: .done) == "Mark journal not done", "never \"Log again\" for a tap that unlogs")
        let w = try habit("glasses of water", .amountPerDay(8), unit: "glasses")
        #expect(HabitCheck.actionLabel(w, mark: .open(progress: 0)) == "Add 4 glasses to glasses of water")
    }

    // MARK: Past days (spec 1.6)

    @Test func aPastDayLogsFromItsCircleAndTheStreakRecounts() throws {
        let s = session()
        let h = try habit("practice scales", .daily)
        _ = commands.log(h, on: today)
        _ = commands.log(h, on: today.adding(days: -2))
        #expect(queries.stats(for: h, today: today).streak == 1, "yesterday was missed")
        let monday = today.adding(days: -3)
        s.tapHabit(h, on: today.adding(days: -1))
        #expect(s.toasts.current?.message == "practice scales · logged for Wed")
        #expect(queries.stats(for: h, today: today).streak == 3, "the streak counts the day logged late")
        s.tapHabit(h, on: monday)
        #expect(queries.isMet(h, on: monday))
        s.tapHabit(h, on: monday)
        #expect(s.toasts.current?.message == "practice scales · not done for Mon")
        s.toasts.performUndo()
        #expect(queries.isMet(h, on: monday))
        #expect(HabitTapWords.dayWord(today.adding(days: -9), today: today) == "Dec 8", "over a week back: the date")
    }

    @Test func aPastDayOfAnAmountOpensItsTotalAndDaysToComeDoNothing() throws {
        let w = try habit("glasses of water", .amountPerDay(8), unit: "glasses")
        let monday = today.adding(days: -3)
        #expect(HabitCheck.actionLabel(w, mark: .open(progress: 0), day: monday, today: today) == "Set glasses of water’s total for Mon, Dec 14")
        #expect(HabitCheck.actionLabel(w, mark: .open(progress: 0), day: today, today: today) == "Add 4 glasses to glasses of water")
        let s = session()
        let tomorrow = today.adding(days: 1)
        #expect(!queries.mark(of: w, on: tomorrow, today: today).logs)
        // The week a habit page shows: Mon to Sun; the days after today are flat.
        let week = (0..<7).map { today.startOfWeek(.monday).adding(days: $0) }
        #expect(week.filter { queries.mark(of: w, on: $0, today: today).logs } == Array(week.prefix(4)))
        _ = s
    }

    // MARK: A day's total (spec 1.9)

    @Test func settingADaysTotalReplacesItAndUndoes() throws {
        let h = try habit("cups of tea", .amountPerDay(4), unit: "cups")
        _ = commands.log(h, on: today, value: 2)
        _ = commands.log(h, on: today, value: 2)
        let undo = try #require(try commands.setTotal(h, on: today, to: 1))
        #expect(queries.total(of: h, on: today) == 1, "a wrong number can be brought down")
        #expect(try commands.setTotal(h, on: today, to: 1) == nil, "the same total changes nothing")
        try undo.revert()
        #expect(queries.total(of: h, on: today) == 4)
        let zero = try #require(try commands.setTotal(h, on: today, to: 0))
        #expect(queries.total(of: h, on: today) == 0)
        try zero.revert()
        #expect(queries.total(of: h, on: today) == 4)
        #expect(throws: DomainError.invalidAmount) { try commands.setTotal(h, on: today, to: -2) }
        #expect(HabitTapWords.total(title: "cups of tea", total: 3, unit: "cups", day: today.adding(days: -1), today: today)
                == "cups of tea · 3 cups for Wed")
        #expect(HabitTapWords.total(title: "cups of tea", total: 10000, unit: nil, day: today, today: today) == "cups of tea · 10,000 today")
    }

    @Test func doneAtIsTheDaysLastLog() throws {
        let h = try habit("make the bed", .daily)
        #expect(queries.doneAt(h, on: today) == nil)
        _ = commands.log(h, on: today)
        #expect(queries.doneAt(h, on: today) != nil)
    }
}
#endif
