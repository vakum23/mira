import Foundation
import Testing

/// Build 13 sweep: a check circle, tick box or habit circle is a button that changes something.
/// Anything drawn like one but inert is a trap ("I tapped it and nothing happened").
@Suite("Check-style controls respond")
struct CheckControlGuardTests {
    static let kit = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let repo = kit.deletingLastPathComponent().deletingLastPathComponent()

    static func swiftFiles(_ dir: URL) -> [URL] {
        let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)
        return (e?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
    }

    /// Lines holding `needle`, each with the 16 lines before it (a row button's label can open
    /// that far above its mark).
    static func uses(_ needle: String, in dirs: [URL]) -> [(file: String, line: Int, before: String, text: String)] {
        dirs.flatMap(swiftFiles).flatMap { url -> [(String, Int, String, String)] in
            guard let src = try? String(contentsOf: url, encoding: .utf8) else { return [] }
            let lines = src.components(separatedBy: "\n")
            return lines.indices.compactMap { i in
                guard lines[i].contains(needle), !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("//"),
                      !lines[i].contains("struct ") else { return nil }
                let before = lines[max(0, i - 16)..<i].joined(separator: "\n")
                return (url.lastPathComponent, i + 1, before, lines[i])
            }
        }
    }

    /// A `Check` has an action. The only empty ones are the picked-option marks inside a whole-row
    /// button (choosing a tracker's kind), where the row is the control.
    @Test func everyCheckDoesSomething() {
        let dirs = [Self.kit.appendingPathComponent("Sources/MiraFeatures"), Self.kit.appendingPathComponent("Sources/MiraDesign")]
        let checks = Self.uses("Check(isDone:", in: dirs)
        #expect(checks.count > 10)
        for c in checks where c.text.contains("{}") {
            #expect(c.before.contains("Button"), "\(c.file):\(c.line) draws a check that does nothing")
        }
    }

    /// A task's square on Calendar or a project is a button, except the tiny glyph that labels a
    /// calendar line (the line itself opens the task).
    @Test func everyTaskSquareIsAButton() {
        let squares = Self.uses("TaskSquare(done:", in: [Self.kit.appendingPathComponent("Sources/MiraFeatures")])
            .filter { $0.file != "CalendarKit.swift" }
        #expect(!squares.isEmpty)
        for s in squares {
            #expect(s.before.contains("Button"), "\(s.file):\(s.line) draws a task box that does nothing")
        }
    }

    /// Widgets: a habit or task circle sits inside a `Button(intent:)`; a tracker's open circle logs
    /// its yes. Done marks and Health rows are shown only.
    @Test func widgetCirclesAreButtons() throws {
        let widgets = Self.repo.appendingPathComponent("App/MiraWidgets")
        let tracker = try String(contentsOf: widgets.appendingPathComponent("TrackerWidget.swift"), encoding: .utf8)
        #expect(!tracker.contains("CheckMark(done: t.value > 0, size: 44)"))
        #expect(tracker.contains("Button(intent: LogTrackerIntent(trackerID: t.id, value: 1)) { CheckMark(done: false, size: size) }"))
        let today = try String(contentsOf: widgets.appendingPathComponent("TodayWidget.swift"), encoding: .utf8)
        #expect(today.contains("Button(intent: LogHabitIntent(habit: HabitEntity(id: row.id, title: row.title))) { line }"))
        #expect(today.contains("Button(intent: MarkDoneIntent("))
        let habits = try String(contentsOf: widgets.appendingPathComponent("HabitsCaptureWidgets.swift"), encoding: .utf8)
        #expect(habits.contains("Button(intent: LogHabitIntent(habit: HabitEntity(id: r.id, title: r.title))) { line }"))
    }

    /// The Watch: a habit circle you can log is a button that taps it; tasks' circles are buttons.
    @Test func watchCirclesAreButtons() throws {
        let watch = try String(contentsOf: Self.repo.appendingPathComponent("App/MiraWatch/MiraWatchApp.swift"), encoding: .utf8)
        #expect(watch.contains("Button { model.run { $0.tap(h, on: d.day) } } label: { face(ring) }"))
        for use in Self.uses("WCheck(done:", in: [Self.repo.appendingPathComponent("App/MiraWatch")]) {
            #expect(use.before.contains("Button"), "\(use.file):\(use.line) a Watch check that does nothing")
        }
    }

    /// "Day closed" isn't something to untick, so it isn't drawn as a check circle.
    @Test func dayClosedIsATickNotACircle() throws {
        let cards = try String(contentsOf: Self.kit.appendingPathComponent("Sources/MiraFeatures/Today/TodayCards.swift"), encoding: .utf8)
        #expect(!cards.contains("Check(isDone: true, size: 22) {}"))
    }
}
