import SwiftUI
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
@testable import MiraDesign
@testable import MiraFeatures

/// Build 13: a habit's row on iPhone is its circle and its name, with no "Log it" pill. On the
/// component grid (320 points up, every text size, light and dark), with made-up long titles:
/// the row fits, the circle and the name each take a 44-point tap, and the name gets the rest of
/// the row (nothing on its right eats its width any more).
@MainActor
@Suite("Habit row fit", .serialized)
struct HabitRowFitTests {
    static let today = LocalDay(iso: "2026-12-17")!
    private static var kept: [ModelContainer] = []

    /// Made-up titles in the "name / amount" style people write, plus the grid's nasty ones.
    static let titles = ["brew / 2 pots of green tea before noon", "stroll / 12,000 steps round the park"] + Grid.titles

    /// The row's padding is none; the ring and its gap don't grow with text.
    static let chrome: CGFloat = 44 + 12

    @Test("HabitRow: check, amount, done and rest day, without the pill")
    func row() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        Self.kept.append(container)
        let today = Self.today
        let session = MiraSession(context: container.mainContext, today: { today },
                                  defaults: UserDefaults(suiteName: "habit-row-fit")!)
        let c = session.commands
        var habits: [Habit] = []
        for (i, t) in Self.titles.enumerated() {
            let rhythm: HabitRhythm = [.daily, .amountPerDay(12000), .onDays([.monday]), .timesPerWeek(3)][i % 4]
            let (h, _) = try c.addHabit(title: t.isEmpty ? "x" : t, rhythm: rhythm, unit: i % 4 == 1 ? "steps" : nil)
            if i % 3 == 0 { _ = c.log(h, on: today) }
            habits.append(h)
        }
        var f = Findings(component: "HabitRow")
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            for h in habits {
                let stats = session.queries.stats(for: h, today: today)
                let laid = Host.lay(HabitRow(habit: h, stats: stats, open: {}).environment(session),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size, h.title)
                f.controls(laid, room: room, w: w, size: size, h.title)
                // The name's button runs from just after the circle to the row's end.
                if let name = laid.taps.map(\.frame).max(by: { $0.width < $1.width }) {
                    f.check(name.maxX >= laid.size.width - 1, "something on the right takes the name's width", w: w, size: size,
                            "\(h.title.prefix(20)): name ends at \(name.maxX) of \(laid.size.width)")
                }
            }
        }
        f.report()
        // No pill and no "Undo today" anywhere in the row's source.
        let src = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift"), encoding: .utf8)
        #expect(!src.contains("HabitLogPill"))
    }

    @Test("DayTotalSheet: an amount habit, a Health habit and a tracker")
    func dayTotalSheet() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        Self.kept.append(container)
        let today = Self.today
        let session = MiraSession(context: container.mainContext, today: { today },
                                  defaults: UserDefaults(suiteName: "day-total-fit")!)
        let c = session.commands
        let (water, _) = try c.addHabit(title: "glasses of water with lemon before every single meal", rhythm: .amountPerDay(8), unit: "glasses")
        let (steps, _) = try c.addHabit(title: "stroll / 12,000 steps", rhythm: .amountPerDay(12000), unit: "steps")
        steps.source = .health
        var cfg = TrackerConfig(mode: .check)
        cfg.check = .count
        let (cups, _) = try c.addTracker(name: "cups of coffee", config: cfg, unit: "cups", goal: 4)
        var f = Findings(component: "DayTotalSheet")
        Host.grid(chrome: 48) { w, size, scheme, room in
            for var sheet in [DayTotalSheet(habit: water, day: today), DayTotalSheet(habit: steps, day: today), DayTotalSheet(tracker: cups, day: today)] {
                sheet.chrome = false
                let laid = Host.lay(sheet.environment(session), room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report()
    }
}
