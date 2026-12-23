import SwiftUI
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// Build 13, 1.4: Today's Schedule says what's on the day even when it has no time. All-day,
/// multi-day ("day 2 of 5") and untimed events and deadlines sit in a strip above the hours, two
/// lines then "+N more"; events of four hours or more are drawn as bands at their real length;
/// "Nothing planned" only when all of it is empty.
@MainActor
@Suite("Schedule strip and long bands (build 13)", .serialized)
struct ScheduleStripTests {
    static let day = LocalDay(year: 2027, month: 6, day: 12)!
    static func cal(_ id: String, _ title: String, day: LocalDay, start: Int? = nil, minutes: Int? = nil, extra: Int = 0) -> CalendarEvent {
        CalendarEvent(id: id, title: title, day: day, startMinute: start, durationMinutes: minutes, calendarID: "c", calendarTitle: "Home",
                      colorHex: "#888888", extraDays: extra)
    }

    let container = PreviewWorld.makeContainer()
    func world() -> (ModelContext, Queries) { (container.mainContext, Queries(container.mainContext)) }

    @Test func eachKindHasALine() throws {
        let (context, q) = world()
        let untimed = Entry(kind: .event, title: "Pick up the cake")
        untimed.day = Self.day
        untimed.state = .filed
        context.insert(untimed)
        let p = Project(title: "Garden shed")
        p.deadline = Self.day
        p.deadlineKind = .hard
        context.insert(p)
        try context.save()
        let events = [Self.cal("w", "Wedding", day: Self.day),
                      Self.cal("t", "Trip to the lakes", day: Self.day.adding(days: -1), extra: 4)]
        let timeline = q.timeline(on: Self.day, events: events)
        let strip = StripItem.items(timeline, deadlines: q.deadlines(in: Self.day...Self.day), day: Self.day)
        let said = Dictionary(uniqueKeysWithValues: strip.map { ($0.title, $0.detail) })
        #expect(said["Wedding"] == "all day")
        #expect(said["Trip to the lakes"] == "day 2 of 5")
        #expect(said["Pick up the cake"] == "all day")
        #expect(said["Garden shed"] == "due · must be done")
    }

    @Test func aLongEventIsABandNotLeftOut() throws {
        let (_, q) = world()
        let timeline = q.timeline(on: Self.day, events: [Self.cal("x", "Exam marking", day: Self.day, start: 9 * 60, minutes: 6 * 60)])
        #expect(timeline.bands.contains { $0.title == "Exam marking" })
        // Today's card draws blocks and bands; before build 13 it drew only `blocks`.
        let src = try String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/MiraDesignTests/ScheduleStripTests.swift",
                                                                              with: "Sources/MiraFeatures/Today/TodayCards.swift"), encoding: .utf8)
        #expect(src.contains("(timeline.blocks + timeline.bands)"))
        #expect(src.contains("if entries.isEmpty && strip.isEmpty"))
    }

    @Test func miraSaysTheLongEvent() throws {
        let (context, q) = world()
        let e = Entry(kind: .event, title: "Long shift", day: LocalDay.today(), startMinute: 9 * 60 + 30)
        e.durationMinutes = 300
        e.state = .filed
        context.insert(e)
        try context.save()
        let line = q.miraLine(on: LocalDay.today(), minute: 9 * 60)
        #expect(line.contains("Long shift"), "\(line)")
    }

    /// A long event that ended before the hours the schedule opens on (an overnight shift, seen in
    /// the evening) must not crash: its range was built backwards.
    @Test func aBandBeforeTheFirstHourDoesNotCrash() {
        let entries = [SchedEntry(id: "night", title: "Night shift", start: 0, duration: 5 * 60 + 30, glyph: .event, band: true),
                       SchedEntry(id: "tea", title: "Tea", start: 20 * 60, duration: 30, glyph: .event)]
        let laid = Host.lay(StationerySchedule(entries: entries, now: 20 * 60 + 10, marginWidth: 0, compact: true),
                            room: 375, size: .large, scheme: .light)
        #expect(laid.size.height > 0)
    }

    @Test("The strip and the bands fit at 320, 375 and 440 and four text sizes")
    func laidOut() {
        let items = (1...5).map { i in
            StripItem(id: "\(i)", title: i == 1 ? Grid.titles[0] : "Thing \(i)", detail: i == 2 ? "day 2 of 5" : "all day",
                      target: .project(UUID()))
        }
        for w in [CGFloat(320), 375, 440] { for size in [DynamicTypeSize.large, .xxLarge, .xxxLarge, .accessibility1] {
            var f = Findings(component: "ScheduleStrip")
            let room = Grid.room(w, size, chrome: 40)
            let laid = Host.lay(ScheduleStripView(items: items, open: { _ in }), room: room, size: size, scheme: .light)
            f.fits(laid, room: room, w: w, size: size)
            f.controls(laid, room: room, w: w, size: size)
            // Two rows and the "+3 more": three controls.
            f.check(laid.taps.count >= 3, "rows and the +N", w: w, size: size, "\(laid.taps.count)")
            let bands = [SchedEntry(id: "b", title: "Exam marking with a very long name indeed", start: 9 * 60, duration: 360, glyph: .event, band: true),
                         SchedEntry(id: "a", title: "Stand-up", start: 10 * 60, duration: 15, glyph: .event)]
            let page = Host.lay(StationerySchedule(entries: bands, now: nil, marginWidth: 0, compact: true), room: room, size: size, scheme: .dark)
            f.fits(page, room: room, w: w, size: size)
            f.report(known: [:])
        } }
    }
}
