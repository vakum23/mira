import SwiftUI
import Testing
import MiraCore
import MiraPreviewData
@testable import MiraDesign

/// The shared pickers, dropdown and guess chip on the component grid (see `ComponentFitTests`):
/// never wider than their room, every button whole and inside it, and every tap at least 44
/// tall (30 for a dense pill). Content comes from the made-up test planners.
@MainActor
@Suite("Picker fit", .serialized)
struct PickerFitTests {
    let today = TestPlanner.today
    /// Days that have broken labels: today, far past, far future, a leap day.
    static let days: [LocalDay?] = [nil, TestPlanner.today, LocalDay(iso: "1970-01-01")!, LocalDay(iso: "2099-12-31")!,
                                    LocalDay(iso: "2028-02-29")!]

    // MARK: Date

    @Test("DayPicker: closed and open, every kind of day", arguments: [false, true])
    func dayPicker(_ open: Bool) {
        var f = Findings(component: "DayPicker\(open ? " (open)" : "")")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for day in open ? [TestPlanner.today, LocalDay(iso: "2099-12-31")] : Self.days {
                for none in [String?.none, "Anytime"] {
                    let laid = Host.lay(DayPicker(day: .constant(day), today: today, noneLabel: none, startsOpen: open),
                                        room: room, size: size, scheme: scheme)
                    f.fits(laid, room: room, w: w, size: size)
                    f.controls(laid, room: room, w: w, size: size, skip: Self.monthCell)
                }
            }
        }
        f.report(known: open ? Known.dayPicker : [:])
    }

    /// A day in the month grid: a known break (`Known.monthCells`), counted on its own below.
    static func monthCell(_ t: Tap) -> Bool { abs(t.frame.height - 30) < 0.6 && t.reach == t.frame }

    @Test("MonthGrid: every month's day cells and arrows")
    func monthGrid() {
        var f = Findings(component: "MonthGrid")
        Host.grid(chrome: 20) { w, size, scheme, room in
            for month in [today, LocalDay(iso: "1970-02-01")!, LocalDay(iso: "2099-12-01")!] {
                let laid = Host.lay(MonthGrid(month: .constant(month), selection: .constant(today), today: today),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
                // Seven columns of days: each number keeps its whole width.
                f.check((room - 20 - 12) / 7 >= TextMeasure.width("30", .inter, size: 13), "day number cut", w: w, size: size, "\(room)")
            }
        }
        f.report(known: Known.monthCells)
    }

    @Test("BirthdayPicker: none, a birthday, Feb 29")
    func birthday() {
        var f = Findings(component: "BirthdayPicker")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for b in [MonthDay?.none, MonthDay(month: 9, day: 30), MonthDay(month: 2, day: 29, year: 1972)] {
                let laid = Host.lay(BirthdayPicker(birthday: .constant(b), today: today), room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report()
    }

    // MARK: Time and duration

    @Test("MiraTimePicker: no time, a time, without None, both styles", arguments: [MiraTimePicker.Style.wheel, .compact])
    func time(_ style: MiraTimePicker.Style) {
        var f = Findings(component: "MiraTimePicker (\(style))")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for (minute, none) in [(Int?.none, TimeWords.noSetTime), (0, TimeWords.noSetTime), (23 * 60 + 55, TimeWords.noSetTime), (Int?.none, "All day"), (9 * 60 + 30, String?.none)] {
                let laid = Host.lay(MiraTimePicker(minute: .constant(minute), noneLabel: none, style: style),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report()
    }

    @Test("DurationPicker: presets, a length that isn't one, with an end time")
    func duration() {
        var f = Findings(component: "DurationPicker")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for (minutes, start) in [(Int?.none, Int?.none), (20, 9 * 60), (24 * 60 - 5, 0), (90, 23 * 60 + 30)] {
                let laid = Host.lay(DurationPicker(minutes: .constant(minutes), start: start), room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report()
    }

    @Test("RepeatPicker: once, weekly until a day, custom weeks")
    func repeats() {
        var f = Findings(component: "RepeatPicker")
        let rules: [RepeatRule?] = [nil, RepeatRule(freq: .weekly, days: [.thursday], until: LocalDay(iso: "2099-12-31")!),
                                    RepeatRule(freq: .custom, every: 12, unit: .week, days: Weekday.allCases)]
        for rule in rules {
            // The seven day circles are 26 points whatever the text size: room the width model
            // (see `Grid`) must not take from them.
            let chrome: CGFloat = 20 + (rule?.unit == .week && rule?.freq == .custom ? 7 * 26 + 6 * 4 : 0)
            Host.grid(chrome: chrome) { w, size, scheme, room in
                let laid = Host.lay(RepeatPicker(rule: .constant(rule), start: today, today: today), room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report(known: Known.repeatPicker)
    }

    // MARK: Dropdown and guess chip

    @Test("MiraDropdown: closed, with each planner's words", arguments: TestPlanner.allCases)
    func dropdown(_ planner: TestPlanner) {
        var f = Findings(component: "MiraDropdown [\(planner)]")
        let options = planner.titles.enumerated().map { MiraDropdown.Option(id: "\($0.offset)", label: $0.element) }
        Host.grid(chrome: 26 + 6 + 14) { w, size, scheme, room in
            for pick in [String?.none] + options.map(\.id) {
                let laid = Host.lay(MiraDropdown("Pick a project", options: options, selection: .constant(pick), noneLabel: "No project"),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size)
                f.controls(laid, room: room, w: w, size: size)
            }
        }
        f.report()
    }

    @Test("GuessChip: type, when and project in each planner's words", arguments: TestPlanner.allCases)
    func guessChip(_ planner: TestPlanner) {
        var f = Findings(component: "GuessChip [\(planner)]")
        let chrome: CGFloat = 20 + 10 + 6
        Host.grid(chrome: chrome) { w, size, scheme, room in
            for title in planner.titles {
                for guess in ["Task · today · \(title)", "Collection · \(title)", "Event · Fri 9:00 AM"] {
                    let laid = Host.lay(HStack { GuessChip(guess); Spacer(minLength: 0) }, room: room, size: size, scheme: scheme)
                    f.fits(laid, room: room, w: w, size: size)
                    f.check(laid.size.height >= 24 - 0.5, "chip under its height", w: w, size: size, "\(laid.size.height)")
                    // Two lines at most: a word wider than the chip's line is cut, so only blame the
                    // chip when its line had room for the word.
                    let line = room - chrome
                    if !cutsAWord(guess, .inter, size: 12, width: line, weight: 500) {
                        f.check(laid.size.height <= 2 * lineHeight(12) + 8 + 1, "chip more than two lines", w: w, size: size,
                                "\(laid.size.height) for \(guess.prefix(24))")
                    }
                }
            }
        }
        f.report()
    }
}

extension Known {
    /// The open DayPicker carries the month grid at its full width: on small phones at the
    /// largest sizes its day numbers don't fit their seventh (`monthCells`), wrap, and the cell
    /// grows past the 30 the month-cell skip knows, so the same break shows here.
    static let dayPicker = [
        "tap area under 44 @320 accessibility": "build 10: the month grid's day numbers wrap at AX3–AX5 on a 320-point phone (see the month grid's known issues), a design call",
        "tap area under 44 @375 accessibility": "build 10: as at 320, at AX4–AX5",
        "tap area under 44 @430 accessibility5": "build 10: as at 320, at AX5",
        "wider than its room @320 accessibility5": "build 10: seven day columns can't hold \"30\" at AX5 on a 320-point phone (the month grid's known issue), a design call",
    ]
    static let monthCells = [
        "tap area under 44": "build 10: the month grid's day cells are 30 tall in rows 2 apart (and its arrows were 32, now 44). Growing a cell's hit area to 44 would make each tap land on two days; 44-tall rows make the month 84 points taller in every date sheet, a design call",
        "day number cut @320 accessibility": "build 10: at AX4 and AX5 on a 320-point phone seven columns can't hold \"30\" at that size; the numbers need capping like the schedule's hours (StationerySchedule.hourCap), a design call",
        "day number cut @375 accessibility5": "build 10: as at 320: seven columns can't hold \"30\" at AX5",
    ]
    static let repeatPicker: [String: String] = [:]
}
