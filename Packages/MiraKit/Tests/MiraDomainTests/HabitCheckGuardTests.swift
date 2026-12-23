import Foundation
import Testing

/// Build 13 (spec 1.10, house rule 1): a habit's circle is one shared control, `HabitCheck`, on
/// every page. This reads the sources so a page can't grow its own ring again, or a "Log it"
/// pill beside a circle that ignores a tap (astrid's bug on Vision › Habits).
@Suite("Habit circle guard")
struct HabitCheckGuardTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let sources = root.appendingPathComponent("Sources")

    static func swiftFiles(under dir: URL) -> [(name: String, text: String)] {
        let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)
        var out: [(String, String)] = []
        while let u = e?.nextObject() as? URL {
            guard u.pathExtension == "swift", let t = try? String(contentsOf: u, encoding: .utf8) else { continue }
            out.append((u.path.replacingOccurrences(of: root.path + "/", with: ""), t))
        }
        return out
    }

    static func read(_ path: String) throws -> String {
        try String(contentsOf: sources.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("Only the shared control draws a habit's ring")
    func onlyTheSharedControlDrawsTheRing() {
        // The habit ring's own colours, used anywhere but the shared control, mean a page drew
        // its own (Theme.swift defines them).
        let ringColours = ["Today.habitTrack", "Today.habitFill", "Today.habitDisc", "Today.habitTick"]
        for (name, text) in Self.swiftFiles(under: Self.sources) where !name.hasSuffix("MiraDesign/HabitCheck.swift") && !name.hasSuffix("Theme.swift") {
            for c in ringColours {
                #expect(!text.contains(c), "\(name) draws a habit ring of its own (\(c)): use HabitCheck")
            }
            #expect(!text.contains("struct CalRing"), "\(name): Calendar's own habit ring is gone; progress is a bar")
            #expect(!text.contains("struct VisionRing"), "\(name): Vision's own ring is gone; HabitCheck or a bar")
        }
    }

    @Test("No page logs a habit itself: every circle goes through the shared control's command")
    func nothingLogsAHabitBesideTheControl() {
        let logs = try! NSRegularExpression(pattern: #"\$0\.(log|tap)\((h|habit)\b|commands\.(log|tap)\((h|habit)\b"#)
        for (name, text) in Self.swiftFiles(under: Self.sources.appendingPathComponent("MiraFeatures")) {
            let n = logs.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
            #expect(n == 0, "\(name) logs a habit itself (\(n)×): use HabitCheck or session.tapHabit")
        }
    }

    @Test("The log pill, Undo today and the wrong VoiceOver words are gone")
    func thePillIsGone() {
        for (name, text) in Self.swiftFiles(under: Self.sources) {
            for gone in ["HabitLogPill", "\"Log it\"", "\"Log one\"", "Undo today", "again\" : \"Log "] {
                #expect(!text.contains(gone), "\(name) still has \(gone)")
            }
        }
    }

    @Test("Every page that shows a habit's circle uses the shared control")
    func everyPageUsesIt() throws {
        let pages = ["MiraFeatures/Vision/HabitsAndAnytime.swift",   // Habits rows, iPad cards, the habit page
                     "MiraFeatures/Calendar/CalendarKit.swift",      // a calendar day's habits
                     "MiraFeatures/Today/TodayCards.swift"]          // Today's Habits card
        for p in pages {
            #expect(try Self.read(p).contains("HabitCheck(habit:"), "\(p) shows habits without the shared circle")
        }
        // The control itself: a button that changes the day through the session, with the right words.
        let control = try Self.read("MiraDesign/HabitCheck.swift")
        #expect(control.contains("session.tapHabit(habit, on: day)"))
        #expect(control.contains("Mark \\(habit.title) not done"))
        #expect(control.contains(".sensoryFeedback(.impact(weight: .light)"))
        #expect(control.contains("Check.reach(size)"), "a 44 pt tap area whatever the drawn size")
    }

    @Test("Tapping the name opens the habit; the circle alone logs (Today's row may log too)")
    func nameOpens() throws {
        let vision = try Self.read("MiraFeatures/Vision/HabitsAndAnytime.swift")
        // The row's name is its own Button(action: open), never wrapped round the circle.
        #expect(!vision.contains("Button(action: open) {\n                HStack(spacing: 12) {\n                    ZStack"))
        #expect(vision.contains("Button(action: open) {\n                VStack(alignment: .leading, spacing: 2)"))
    }

    @Test("Spec 1.6: the week's days are circles to tick on the habit page, the iPad cards and Calendar")
    func weekCirclesEverywhere() throws {
        let vision = try Self.read("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.components(separatedBy: "HabitWeekCircles(habit:").count - 1 >= 3, "habit page week, card week, card rest day")
        #expect(try Self.read("MiraFeatures/Calendar/CalendarKit.swift").contains("HabitWeekCircles(habit: h, days: days, marked: day"))
        #expect(try Self.read("MiraFeatures/Calendar/CalendarPages.swift").contains("HabitWeekCircles(habit: h, days: days, marked: today)"))
        for (name, text) in Self.swiftFiles(under: Self.sources) {
            #expect(!text.contains("struct WeekPips"), "\(name): the week's letters that ignored a tap are gone")
        }
        let control = try Self.read("MiraDesign/HabitCheck.swift")
        // Only days that log are buttons; days to come and rest days are plain letters.
        #expect(control.contains("if mark.logs {"))
    }
}
