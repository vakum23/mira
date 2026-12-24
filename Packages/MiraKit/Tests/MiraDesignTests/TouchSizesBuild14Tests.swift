import SwiftUI
import Testing
import MiraCore
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, tap sizes (4.1–4.3): on iPhone and iPad every line of Today's paper schedule is its
/// own 44-point tap, pills keep their taps apart in rows, the small switch is 36 to look at, and
/// the month grid's days are 44 tall and a column wide. The Mac keeps its sizes.
@MainActor
@Suite("Tap sizes (build 14)", .serialized)
struct TouchSizesBuild14Tests {
    static let widths: [CGFloat] = [320, 375, 430, 768]
    static let sizes: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility1]

    /// The page's whole-line and whole-block buttons: wide (a tick box is 17 across), never the
    /// page's whole width (the "Earlier" fold runs that far).
    static func lineTaps(_ laid: Laid, room: CGFloat) -> [CGRect] {
        laid.taps.map(\.frame).filter { $0.width >= 80 && $0.width < room - 20 }.sorted { $0.minY < $1.minY }
    }

    static func overlap(_ a: CGRect, _ b: CGRect) -> Bool {
        let i = a.intersection(b)
        return !i.isNull && i.width > 0.5 && i.height > 0.5
    }

    // MARK: 4.1

    static let quarters: [SchedEntry] = [
        SchedEntry(id: "a", title: "Water the plants", start: 9 * 60, duration: 0, glyph: .task),
        SchedEntry(id: "b", title: "Call the bank", start: 9 * 60 + 15, duration: 0, glyph: .task),
        SchedEntry(id: "c", title: "Pay the window cleaner", start: 9 * 60 + 30, duration: 0, glyph: .loop),
        SchedEntry(id: "d", title: "Send the invoice", start: 9 * 60 + 45, duration: 0, glyph: .task),
    ]

    @Test("4.1: lines at 9:00, 9:15, 9:30 and 9:45 each have their own tap, 44 tall, none overlapping")
    func quarterHours() {
        for w in Self.widths { for size in Self.sizes {
            let room = Grid.room(w, min(size, StationerySchedule.titleCap), chrome: 88)
            let laid = Host.lay(StationerySchedule(entries: Self.quarters, now: nil, from: 8, to: 12, marginWidth: 0, compact: room < 744),
                                room: room, size: size, scheme: .light)
            let taps = Self.lineTaps(laid, room: room)
            #expect(taps.count == Self.quarters.count, "\(taps.count) line taps at \(w) \(size)")
            for t in taps { #expect(t.height >= HitSize.full - 0.5, "line tap \(t.size) at \(w) \(size)") }
            for (i, a) in taps.enumerated() { for b in taps[(i + 1)...] {
                #expect(!Self.overlap(a, b), "taps \(a) and \(b) overlap at \(w) \(size)")
            } }
            // In time order, one under the other: each opens its own line.
            #expect(zip(taps, taps.dropFirst()).allSatisfy { $0.maxY <= $1.minY + 0.5 })
            // Every tick box keeps its own 44.
            let boxes = laid.taps.filter { $0.frame.width < 60 }
            #expect(boxes.count >= Self.quarters.count)
            for b in boxes { #expect(b.reach.height >= HitSize.full - 0.5 && b.reach.width >= HitSize.full - 0.5) }
        } }
    }

    @Test("4.1: two at the same time stack, 44 each; a short event is drawn 44 tall")
    func stackAndShortBlock() {
        let entries = [
            SchedEntry(id: "a", title: "Stretch", start: 10 * 60, duration: 0, glyph: .task),
            SchedEntry(id: "b", title: "Vitamins", start: 10 * 60, duration: 0, glyph: .task),
            SchedEntry(id: "c", title: "Stand-up", start: 11 * 60, duration: 10, glyph: .event),
            SchedEntry(id: "d", title: "Coffee", start: 11 * 60 + 10, duration: 0, glyph: .task),
        ]
        for w in Self.widths {
            let laid = Host.lay(StationerySchedule(entries: entries, now: nil, from: 9, to: 13, marginWidth: 0, compact: w < 744),
                                room: w, size: .large, scheme: .dark)
            let taps = Self.lineTaps(laid, room: w)
            #expect(taps.count == entries.count, "\(taps.count) taps at \(w)")
            for t in taps { #expect(t.height >= HitSize.full - 0.5, "\(t.size) at \(w)") }
            for (i, a) in taps.enumerated() { for b in taps[(i + 1)...] { #expect(!Self.overlap(a, b), "\(a) over \(b) at \(w)") } }
            // The two at 10:00 share one column, one under the other.
            if taps.count == entries.count { #expect(abs(taps[0].minX - taps[1].minX) < 0.5) }
        }
    }

    @Test("4.1: a crowded hour stretches, the hour lines stay true, nothing passes the next hour")
    func rulerStretches() {
        let room: [Int: Double] = [540: 44, 555: 44, 570: 44, 585: 44, 600: 88]
        let busy = [9 * 60..<11 * 60]
        let s = HourScale(first: 8, last: 12, hourHeight: 46, busy: busy, room: room)
        #expect(s.y(8 * 60) == 0 && s.y(9 * 60) == 46, "an hour with nothing in it keeps its height")
        for m in [540, 555, 570] { #expect(s.y(Double(m + 15)) - s.y(Double(m)) >= 44) }
        // The 9:45 line ends by the 10 o'clock line.
        #expect(s.y(10 * 60) - s.y(9 * 60 + 45) >= 44)
        #expect(s.height(ofHour: 9) == 176)
        // Two stacked at 10:00 need 88 before 11.
        #expect(s.height(ofHour: 10) == 88)
        #expect(s.height(ofHour: 11) == 46)
        // Without room asked, it is the even ruler it always was.
        let even = HourScale(first: 8, last: 12, hourHeight: 46, busy: busy)
        #expect(even.y(9 * 60 + 30) == 69 && even.height == 184)
        // Folds still fold around a stretched hour.
        let folded = HourScale(first: 7, last: 23, hourHeight: 46, busy: [9 * 60..<10 * 60], room: [540: 44, 545: 44])
        #expect(folded.folds == [10..<23])
        #expect(folded.y(9 * 60 + 5) - folded.y(9 * 60) == 44)
        #expect(folded.y(23 * 60) - folded.y(10 * 60) == 44, "the band keeps its height")
    }

    @Test("4.1: the Mac keeps its schedule: lines at their minute, titles their own size")
    func macSchedule() {
        let laid = Host.lay(StationerySchedule(entries: Self.quarters, now: nil, from: 8, to: 12, marginWidth: 0),
                            room: 900, size: .large, scheme: .light, touch: false)
        // Four hours at 46 (the page's paddings beside): nothing stretched.
        #expect(laid.size.height < 4 * 46 + 60, "\(laid.size.height)")
    }

    // MARK: 4.2

    @Test("4.2: wrapped pills sit at least 10 apart, so their 44-point taps never overlap")
    func wrappedPills() {
        for w in [320, 375] as [CGFloat] {
            let laid = Host.lay(FlowLayout(spacing: 8) {
                ForEach(["Keep them", "Delete them too", "Move to today", "Pick a day", "Undo"], id: \.self) { word in
                    Button(word) {}.buttonStyle(MiraButtonStyle(kind: .ghost))
                }
            }, room: w, size: .xxxLarge, scheme: .light)
            let taps = laid.taps
            #expect(taps.count == 5)
            let rows = Set(taps.map { $0.frame.minY.rounded() }).sorted()
            #expect(rows.count > 1, "the pills wrap at \(w)")
            for t in taps { #expect(t.reach.height >= HitSize.full - 0.5) }
            for (i, a) in taps.enumerated() { for b in taps[(i + 1)...] where abs(a.frame.minY - b.frame.minY) > 1 {
                #expect(!Self.overlap(a.reach, b.reach), "\(a.reach) over \(b.reach) at \(w)")
                let gap = max(a.frame.minY, b.frame.minY) - min(a.frame.maxY, b.frame.maxY)
                #expect(gap >= MiraTheme.Metrics.Touch.pillRowGap - 0.5, "rows \(gap) apart at \(w)")
            } }
        }
    }

    @Test("4.2: the small switch is 36 to look at on a touch screen, 28 on the Mac")
    func smallSwitch() {
        let options: [MiraSegment<Int>.Option] = [.init(0, "Left"), .init(1, "Right")]
        let touch = Host.lay(MiraSegment(options, selection: .constant(0), small: true), room: 375, size: .large, scheme: .light)
        #expect(abs(touch.size.height - 6 - MiraTheme.Metrics.Touch.segmentSmall) < 0.5, "\(touch.size.height)")
        let mac = Host.lay(MiraSegment(options, selection: .constant(0), small: true), room: 375, size: .large, scheme: .light, touch: false)
        #expect(abs(mac.size.height - 6 - MiraTheme.Metrics.Touch.segmentSmallMac) < 0.5, "\(mac.size.height)")
    }

    // MARK: 4.3

    @Test("4.3: month cells are 44 tall and a column wide, rows touching; the Mac keeps 30")
    func monthCells() {
        let today = LocalDay(year: 2026, month: 12, day: 17)!
        for w in [320, 375, 430] as [CGFloat] {
            let laid = Host.lay(MonthGrid(month: .constant(today), selection: .constant(today), today: today), room: w, size: .large, scheme: .light)
            let days = laid.taps.filter { $0.frame.width < w / 6 && $0.reach == $0.frame }.map(\.frame)
            #expect(days.count == 31, "\(days.count) days at \(w)")
            let column = (w - 20) / 7
            for d in days {
                #expect(abs(d.height - MiraTheme.Metrics.Touch.monthCell) < 0.6, "\(d.size) at \(w)")
                #expect(d.width >= column - 0.6, "\(d.width) of a \(column) column at \(w)")
            }
            // Rows touch: the next row starts where this one ends.
            let tops = Set(days.map { $0.minY.rounded() }).sorted()
            #expect(zip(tops, tops.dropFirst()).allSatisfy { abs($1 - $0 - MiraTheme.Metrics.Touch.monthCell) < 1 }, "\(tops)")
        }
        let mac = Host.lay(MonthGrid(month: .constant(today), selection: .constant(today), today: today), room: 375, size: .large,
                           scheme: .light, touch: false)
        let macDays = mac.taps.filter { $0.frame.width < 375 / 6 && $0.reach == $0.frame }
        #expect(macDays.allSatisfy { abs($0.frame.height - MiraTheme.Metrics.Touch.monthCellMac) < 0.6 })
        #expect(MiraTheme.Metrics.Touch.monthCircle == 34)
    }

    @Test("4.3: the month grid keeps its latest day and its inline transition (build 13)")
    func monthGridKeepsBuild13() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let pickers = try String(contentsOf: root.appendingPathComponent("Sources/MiraDesign/Pickers.swift"), encoding: .utf8)
        #expect(pickers.contains("let late = latest.map { d > $0 } ?? false"))
        #expect(pickers.contains(".transition(.inlinePicker)"))
        #expect(pickers.contains("MiraTheme.Metrics.Touch.monthCircle"))
    }
}
