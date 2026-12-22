import SwiftUI
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// The schedule over every made-up planner: Today's Stationery page and MiraDesign's
/// ScheduleView on the component grid, and the layout helpers they share with Calendar's week
/// (TimeLanes, StationerySchedule.besideLines, WeekBlock.plan) checked number by number.
@MainActor
@Suite("Schedule fit", .serialized)
struct ScheduleFitTests {
    static func lines(_ planner: TestPlanner) -> [TimelineLine] {
        let world = SheetFitTests.world(planner)
        return world.session.queries.timeline(on: TestPlanner.today, events: []).blocks.filter { $0.start != nil }
    }

    static func entries(_ planner: TestPlanner) -> [SchedEntry] {
        lines(planner).map { l in
            let glyph: SchedEntry.Glyph = switch l.kind { case .event: .event; case .task: .task; case .loop: .loop; case .routine: .routine }
            return SchedEntry(id: l.id, title: l.title, sub: l.sub, start: l.start!, duration: l.duration, glyph: glyph, done: l.done)
        }
    }

    // MARK: Pages

    @Test("StationerySchedule: each planner's day", arguments: TestPlanner.allCases)
    func stationery(_ planner: TestPlanner) {
        var f = Findings(component: "StationerySchedule [\(planner)]")
        let entries = Self.entries(planner)
        let chrome: CGFloat = 58 + 22 + 8
        Host.grid(chrome: chrome) { w, size, scheme, _ in
            // The schedule stops growing its words at `titleCap` (AX1): past it, it has the room
            // it has at AX1, so the width model (see `Grid`) stops there too.
            let room = Grid.room(w, min(size, StationerySchedule.titleCap), chrome: chrome)
            let laid = Host.lay(StationerySchedule(entries: entries, now: 14 * 60 + 20, day: TestPlanner.today, marginWidth: 0,
                                                   compact: room < 744),
                                room: room, size: size, scheme: scheme)
            f.fits(laid, room: room, w: w, size: size)
            // A title is a button as tall as its words, with no hit area of its own (every other
            // button here has one, and the fold line runs the whole width); counted on its own
            // (`Known.stationeryTitles`).
            let isTitle: (Tap) -> Bool = { $0.reach == $0.frame && $0.frame.width < room - 40 }
            f.controls(laid, room: room, w: w, size: size, skip: isTitle)
            for t in laid.taps where isTitle(t) {
                f.check(t.frame.shown(in: room), "title cut or past the width", w: w, size: size, "\(t.frame) in \(room)")
                f.check(t.frame.height >= HitSize.full - 0.5, "title tap under 44", w: w, size: size, "\(t.frame.size)")
            }
        }
        // The empty, huge-counts and far-dates planners have nothing timed on the demo day.
        f.report(known: [.empty, .hugeCounts, .farDates].contains(planner) ? [:] : Known.stationeryTitles)
    }

    @Test("ScheduleView: each planner's day", arguments: TestPlanner.allCases)
    func schedule(_ planner: TestPlanner) {
        var f = Findings(component: "ScheduleView [\(planner)]")
        let blocks = Self.lines(planner).compactMap { $0.item.flatMap(ScheduleBlock.init) }
        Host.grid(chrome: 46 + 16) { w, size, scheme, room in
            let laid = Host.lay(ScheduleView(blocks: blocks, now: 14 * 60 + 20), room: room, size: size, scheme: scheme)
            f.fits(laid, room: room, w: w, size: size)
            f.controls(laid, room: room, w: w, size: size)
        }
        f.report(known: Known.scheduleView)
    }

    // MARK: Helpers

    @Test("TimeLanes: columns inside the width, never over each other, every hidden thing said in a +N",
          arguments: TestPlanner.allCases)
    func lanes(_ planner: TestPlanner) {
        MiraFonts.register()
        var f = Findings(component: "TimeLanes [\(planner)]")
        let entries = Self.entries(planner)
        let spans = entries.map { $0.start..<max($0.end, $0.start + 30) }
        for w in Grid.widths {
            for size in Grid.sizes {
                let title = 15.5 * Grid.scale(size)
                let full = w - 88 - 12
                let places = TimeLanes.place(spans, max: TimeLanes.most(room: full, word: WordWidth.whole("planner", serif: title)))
                let shares = TimeLanes.firstShare(spans, places: places, wantsRoom: entries.map { $0.glyph != .event },
                                                  favour: size >= .xxLarge ? 0.62 : 0.5)
                var cols: [Int: (x: CGFloat, width: CGFloat)] = [:]
                for (i, p) in places.enumerated() {
                    guard let lane = p.lane else { continue }
                    let c = TimeLanes.column(lane: lane, of: p.of, width: full, gap: 4, firstShare: shares[i])
                    cols[i] = c
                    f.check(c.x >= -0.5 && c.x + c.width <= full + 0.5 && c.width > 0, "column past the width", w: w, size: size,
                            "\(c) in \(full)")
                }
                for i in cols.keys { for j in cols.keys where i < j && spans[i].overlaps(spans[j]) {
                    let a = cols[i]!, b = cols[j]!
                    f.check(a.x + a.width <= b.x + 0.5 || b.x + b.width <= a.x + 0.5, "two things drawn over each other", w: w, size: size,
                            "\(entries[i].title.prefix(12)) \(a) and \(entries[j].title.prefix(12)) \(b)")
                } }
                for (j, p) in places.enumerated() where p.lane == nil {
                    let said = places.indices.contains { places[$0].more > 0 && spans[$0].contains(spans[j].lowerBound) }
                    f.check(said, "a hidden thing in no +N", w: w, size: size, "\(entries[j].title.prefix(20)) at \(spans[j])")
                }
            }
        }
        f.report(known: Known.timeLanes)
    }

    @Test("WeekBlock.plan and besideLines: whole words, lines that fit the block", arguments: TestPlanner.allCases)
    func blockPlans(_ planner: TestPlanner) {
        MiraFonts.register()
        var f = Findings(component: "WeekBlock.plan [\(planner)]")
        let titles = planner.titles + Self.entries(planner).prefix(8).map(\.title)
        for w in Grid.widths {
            for size in Grid.sizes {
                let serif = 13 * Grid.scale(size)
                // A week column is a seventh of the page; a block is 30 minutes to 3 hours tall.
                let width = max(40, (w - 60) / 7)
                for height in [22, 36, 52, 90, 160] as [CGFloat] {
                    for title in titles where !title.isEmpty {
                        let t = title.emojiSpaced
                        let plan = WeekBlock.plan(title: t, hasGlyph: width >= 56, width: width, height: height, serif: serif, showTime: true)
                        let lineH = serif * 1.25
                        f.check(CGFloat(plan.lines) * lineH + 6 <= height + 0.5 || plan.lines == 1, "title lines taller than the block",
                                w: w, size: size, "\(plan.lines) lines in \(height)")
                        if plan.lines > 1 {
                            f.check(!cutsAWord(t, .serif, size: serif, width: width - 15), "a word cut mid-word", w: w, size: size,
                                    "\(t.prefix(20)) in \(width - 15)")
                        }
                        if plan.glyph == .beside {
                            f.check(WordWidth.fits(t, in: width - 15 - 16, serif: serif), "glyph beside a title that doesn't fit",
                                    w: w, size: size, "\(t.prefix(20))")
                        }
                        let beside = StationerySchedule.besideLines(t, width: width * 2, room: height, lineH: lineH, serif: serif)
                        if beside > 1 {
                            f.check(WordWidth.fits(t, in: width * 2, serif: serif), "beside lines break a word", w: w, size: size,
                                    "\(t.prefix(20))")
                        }
                        f.check(CGFloat(beside) * lineH <= max(height, lineH) + 4, "beside lines past the room", w: w, size: size,
                                "\(beside) in \(height)")
                    }
                }
            }
        }
        f.report(known: Known.blockPlans)
    }
}

extension Known {
    static let stationeryTitles = [
        "title tap under 44": "build 11: on the paper schedule a title is a button as tall as its words (about 19 points). In a block the whole block also takes the tap; on a ruled line things 15 minutes apart sit 11.5 points apart, so a 44-point title would take taps meant for the next one. Needs a design call (a taller line, or the whole line as the tap)",
    ]
    static let scheduleView: [String: String] = [:]
    static let timeLanes: [String: String] = [:]
    static let blockPlans: [String: String] = [:]
}
