import SwiftUI
import Testing
import MiraCore
@testable import MiraDesign
@testable import MiraFeatures

/// astrid's evening, build 12 (made-up titles): a long event from 6:48 to 8:22 PM happening now,
/// and a ticked repeating task at 8:00 beside it, at 7:05 PM. The task was cut to "tak…", the
/// event's title and countdown were cut by its border, the ticked task still said "in 55m",
/// the ↻ badge sat on the emoji, and the page opened at 7 AM on "Free until 6 PM".
@MainActor
@Suite("Schedule: a task beside an event (build 13)", .serialized)
struct ScheduleBesideBuild13Tests {
    static let now = 19 * 60 + 5
    static let eventTitle = "Train to the coast (Northern 1427) with the whole cousins crew"
    static let taskTitles = [
        "💊 take the evening vitamins and stretch",
        "🧴 moisturise, floss and set out tomorrow's clothes",
        "📚 read two chapters",
    ]
    static func entries(_ task: String, done: Bool = true) -> [SchedEntry] {
        [SchedEntry(id: "ev", title: eventTitle, start: 18 * 60 + 48, duration: 94, glyph: .event),
         SchedEntry(id: "tk", title: task, start: 20 * 60, duration: 0, glyph: .loop, done: done)]
    }
    static let widths: [CGFloat] = [320, 375, 440]
    static let sizes: [DynamicTypeSize] = [.large, .xxLarge, .xxxLarge, .accessibility1]

    @Test("The task beside the event gets every word, on up to three lines")
    func taskKeepsItsWords() {
        MiraFonts.register()
        for w in Self.widths { for size in Self.sizes { for title in Self.taskTitles {
            let serif = 15.5 * Grid.scale(size)
            let full = w - 88 - 12
            let spans = Self.entries(title).map { $0.start..<max($0.end, $0.start + 30) }
            let places = TimeLanes.place(spans, max: TimeLanes.most(room: full, word: WordWidth.whole("planner", serif: serif)))
            // Where two columns can't be read, the task is listed whole in the event's "+1".
            guard places.allSatisfy({ $0.lane != nil }) else { #expect(size >= .xxxLarge); continue }
            let shares = TimeLanes.firstShare(spans, places: places, wantsRoom: [false, true], favour: StationerySchedule.besideFavour(size))
            let col = TimeLanes.column(lane: places[1].lane!, of: places[1].of, width: full, gap: 4, firstShare: shares[1])
            let room = StationerySchedule.besideTitleRoom(width: col.width - 6, glyph: .loop)
            let t = title.emojiSpaced
            let lineH = max(20, serif * 1.3)
            let lines = StationerySchedule.besideTitleLines(t, width: room, room: 8 * lineH, lineH: lineH, serif: serif)
            if WordWidth.fits(t, in: room, serif: serif) {
                #expect(lines >= WordWidth.lines(t, in: room, serif: serif), "\(t) cut: \(lines) lines in \(room) at \(w) \(size)")
            }
            // At the default size every word fits whole.
            if size <= .large { #expect(WordWidth.fits(t, in: room, serif: serif), "\(t) in \(room) at \(w)") }
            #expect(room >= 80, "title room \(room) at \(w) \(size)")
        } } }
    }

    @Test("The event's title wraps to what it needs, and its countdown never shares a line it doesn't fit")
    func eventFits() {
        MiraFonts.register()
        for w in Self.widths { for size in Self.sizes {
            let serif = 15.5 * Grid.scale(size)
            let full = w - 88 - 12
            let col = TimeLanes.column(lane: 0, of: 2, width: full, gap: 4, firstShare: 1 - StationerySchedule.besideFavour(size))
            let room = col.width - 19
            let t = Self.eventTitle.emojiSpaced
            let lines = StationerySchedule.blockTitleLines(t, room: room, serif: serif)
            let need = WordWidth.fits(t, in: room, serif: serif) ? WordWidth.lines(t, in: room, serif: serif) : lines
            #expect(lines == min(4, need) && lines > 1, "event title \(lines) of \(need) lines at \(w) \(size)")
            #expect(!StationerySchedule.rangeAndCountdownFit(col.width), "range and countdown squeezed into \(col.width) at \(w)")
        } }
        #expect(StationerySchedule.rangeAndCountdownFit(400))
    }

    @Test("Nothing in a block is cut by its border: the block grows to its words")
    func blockGrows() throws {
        let src = try String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/MiraDesignTests/ScheduleBesideBuild13Tests.swift",
                                                                              with: "Sources/MiraFeatures/Today/StationerySchedule.swift"), encoding: .utf8)
        #expect(src.contains(".frame(minHeight: h, alignment: .topLeading)\n                .fixedSize(horizontal: false, vertical: true)"))
        #expect(!src.contains(".frame(width: max(40, colW), height: h, alignment: .topLeading)"))
    }

    @Test("A ticked task is not next: no \"in 55m\"")
    func tickedIsNotNext() {
        let e = Self.entries(Self.taskTitles[0], done: true) + [SchedEntry(id: "later", title: "Call home", start: 21 * 60, duration: 0, glyph: .task)]
        #expect(StationerySchedule.nextIndex(e, now: Self.now) == 2)
        let open = Self.entries(Self.taskTitles[0], done: false)
        #expect(StationerySchedule.nextIndex(open, now: Self.now) == 1)
        #expect(StationerySchedule.nextIndex(Self.entries(Self.taskTitles[0], done: true), now: Self.now) == nil)
    }

    @Test("The ↻ badge has room of its own beside the box")
    func badgeRoom() {
        #expect(StationerySchedule.loopBadgeRoom >= 6)
        #expect(StationerySchedule.besideGlyphRoom(.loop) >= StationerySchedule.besideGlyphRoom(.task) + StationerySchedule.loopBadgeRoom)
    }

    @Test("In the evening the page opens near now; the morning's free time folds")
    func opensNearNow() {
        let spans = Self.entries(Self.taskTitles[0]).map { $0.start..<$0.end }
        // Something going on: the page opens at its start.
        #expect(ScheduleStart.hour(now: Self.now, spans: spans, from: 7, to: 23) == 18)
        // Only a finished morning: the page opens at now's hour.
        #expect(ScheduleStart.hour(now: Self.now, spans: [8 * 60..<9 * 60], from: 7, to: 23) == 19)
        // Late at night two hours still show.
        #expect(ScheduleStart.hour(now: 23 * 60 + 30, spans: [], from: 7, to: 24) == 22)
        #expect(ScheduleStart.hour(now: 6 * 60, spans: [], from: 7, to: 23) == 7)
    }

    @Test("Laid out at 320, 375 and 440 and four text sizes: inside its width, every control reachable")
    func laidOut() {
        for w in Self.widths { for size in Self.sizes { for title in Self.taskTitles {
            var f = Findings(component: "Beside [\(title.prefix(8))]")
            let chrome: CGFloat = 58 + 22 + 8
            let room = Grid.room(w, min(size, StationerySchedule.titleCap), chrome: chrome)
            let laid = Host.lay(StationerySchedule(entries: Self.entries(title), now: Self.now, marginWidth: 0, compact: true, startsNearNow: true),
                                room: room, size: size, scheme: .dark)
            f.fits(laid, room: room, w: w, size: size)
            let isTitle: (Tap) -> Bool = { $0.reach == $0.frame && $0.frame.width < room - 40 }
            f.controls(laid, room: room, w: w, size: size, skip: isTitle)
            // Opening near now: the page is a few hours tall, not a day from 7 AM.
            f.check(laid.size.height < 46 * 7 * Grid.scale(size) + 120, "page opens at the morning", w: w, size: size, "\(laid.size.height)")
            f.report(known: [:])
        } } }
    }
}
