import SwiftUI
import MiraCore
import MiraDesign

/// One line on the schedule page.
struct SchedEntry: Identifiable, Equatable {
    enum Glyph: Equatable { case event, task, routine, loop }
    let id: String
    let title: String
    var sub: String? = nil
    let start: Int
    let duration: Int
    let glyph: Glyph
    var done = false
    var movedTo: String? = nil
    /// Four hours or more: drawn as a quiet band at its real length, with other things over it.
    var band = false
    var end: Int { start + duration }
}

/// The Stationery schedule, alive (prototype `U.schedule`, `css/schedule.css`): a printed planner
/// day page with big serif hours, a ruled hour and a dotted half hour, entries written on the
/// lines with an ink glyph per kind, brackets in the gutter that fill as time passes, free time in
/// pencil, the hours you're asleep softly shaded, sunset, Mira's pencil behind a pink margin rule, and a hand-drawn now
/// line with a glowing bead and a "now 2:20" tag. Past entries keep their ink; only the time softens.
struct StationerySchedule: View {
    let entries: [SchedEntry]
    /// Minutes after midnight, or nil when the page isn't today.
    let now: Int?
    /// The day shown, so holding an empty hour can add an event there; nil turns that off.
    var day: LocalDay? = nil
    var from = 7
    var to = 23
    var hourHeight: CGFloat = 46
    var gutter: CGFloat = 58
    /// The margin column for Mira's notes; 0 puts each note on its entry's line (iPhone).
    var marginWidth: CGFloat = 138
    var compact = false
    /// Morning entries before this hour fold into one "Earlier" line.
    var foldBefore: Int? = nil
    /// Today: with nothing timed before now, the page starts at the current hour, so an open day
    /// doesn't put a screen of empty hours above the list (astrid's day, Dec 21).
    var startsNearNow = false
    var sunset: Int? = nil
    /// When you're usually asleep (outside your awake hours), shaded so plans fit around it.
    var asleep: [Range<Int>] = []
    var notes: [(minute: Int, text: String)] = []
    var toggle: (SchedEntry) -> Void = { _ in }
    var open: (SchedEntry) -> Void = { _ in }
    /// The same menu as the Today list for a task or a session: Edit · Move to… · Tomorrow · Delete.
    var menu: ((SchedEntry, TaskMenuAction) -> Void)? = nil

    @State private var unfold = false
    /// Free stretches opened by a tap on their "Free until 9 PM" band (3.8): their hours show,
    /// so holding an empty one adds an event there.
    @State private var openFolds: Set<Range<Int>> = []
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Titles grow past the hours: up to AX1, and wrap (UI recheck #8, Q20: at the largest sizes
    /// they stayed small and were cut to "Team tri…"). The hour numbers and times stop at
    /// xxxLarge, where a wider gutter would leave the titles no room.
    static let titleCap = DynamicTypeSize.accessibility1
    static let hourCap = DynamicTypeSize.xxxLarge
    private var titleType: DynamicTypeSize { min(typeSize, Self.titleCap) }
    private var hourType: DynamicTypeSize { min(typeSize, Self.hourCap) }
    /// Worked out from the capped sizes, not `@ScaledMetric`, which reads the size outside this
    /// view's caps: the title was measured at AX5 while drawn at xxxLarge, so no word "fit".
    /// The hour labels' room, grown with the text size so "12 PM" never wraps onto two lines
    /// (astrid's iPhone, Dec 19: "1 / 0" for 10 AM).
    private var hourLabelWidth: CGFloat { 40 * TypeStep.factor(for: 17, at: hourType) }
    private var titleSize: CGFloat { (compact ? 15 : 15.5) * TypeStep.factor(for: 15.5, at: titleType) }
    /// The hours grow with the titles, so a bigger title still has its lines in an hour (QA Q20).
    private var grow: CGFloat { TypeStep.factor(for: 15.5, at: titleType) }
    private var hourPx: CGFloat { hourHeight * max(1, grow) }
    /// One title line, and the smaller line under it, at the current text size (QA Q18: a fixed
    /// 20 pt let a second line fall off the bottom of its row).
    private var lineH: CGFloat { max(20, titleSize * 1.3) }
    private var subH: CGFloat { max(18, titleSize * 1.16) }
    /// Sizes for a finger (iPhone, iPad); the Mac keeps its own (build 14, 4.1).
    @Environment(\.touchSizes) private var touch
    /// On a touch screen, the least height of a line: 44, or a title line and the line under it
    /// at large text. Zero with a pointer, where lines sit at their minute as before.
    private var rowH: CGFloat {
        touch ? max(MiraTheme.Metrics.Touch.scheduleLine, (3 + lineH + subH).rounded(.up)) : 0
    }
    private var timeWidth: CGFloat { 34 * TypeStep.factor(for: 11, at: hourType) }
    /// The gutter asked for, or wider when the hour labels need it.
    private var gut: CGFloat { Self.gut(asked: gutter, hourType: hourType, compact: compact) }
    static func gut(asked: CGFloat, hourType: DynamicTypeSize, compact: Bool) -> CGFloat {
        max(asked, 40 * TypeStep.factor(for: 17, at: hourType) * (compact ? 0.95 : 1.05) + 10)
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Worked out once per drawing: `y` reads the ruler hundreds of times, and each read sorted
    /// the entries and measured the hours again (UX review W1, P5).
    private final class Memo {
        var unfold: Bool?
        var grow: CGFloat = 0
        var touch: Bool?
        var openFolds: Set<Range<Int>>?
        var sorted: [SchedEntry] = []
        var firstHour = 0
        var visible: [SchedEntry] = []
        var scale: HourScale?
        /// On a touch screen, a line's place among the lines written at the same minute: they
        /// stack, one line's height each (4.1).
        var stack: [String: Int] = [:]
    }
    private let memo = Memo()
    private func plan() -> Memo {
        if memo.unfold == unfold, memo.grow == grow, memo.touch == touch, memo.openFolds == openFolds, memo.scale != nil { return memo }
        memo.openFolds = openFolds
        memo.unfold = unfold
        memo.grow = grow
        memo.touch = touch
        memo.sorted = entries.filter { !$0.band }.sorted { $0.start < $1.start }
        memo.firstHour = computeFirstHour(memo.sorted)
        memo.visible = memo.sorted.filter { $0.start >= memo.firstHour * 60 - 1 }
        var stack: [String: Int] = [:], room: [Int: Double] = [:]
        if touch {
            var count: [Int: Int] = [:]
            for e in memo.visible {
                if isBlock(e) {
                    // A short block is drawn a line tall (and sits a point below its minute).
                    room[e.start] = max(room[e.start] ?? 0, Double(rowH) + 2)
                } else {
                    stack[e.id] = count[e.start, default: 0]
                    count[e.start, default: 0] += 1
                    room[e.start] = max(room[e.start] ?? 0, Double(count[e.start]!) * Double(rowH))
                }
            }
        }
        memo.stack = stack
        memo.scale = HourScale(first: memo.firstHour, last: to, hourHeight: Double(hourPx), bandHeight: 44,
                               busy: memo.visible.map { $0.start..<max($0.end, $0.start + 30) }
                                   + bandEntries.map { b in
                                   // A band over before the first hour shown counts as nothing, not a backwards range.
                                   let lo = max(b.start, memo.firstHour * 60)
                                   return lo..<max(b.end, b.start + 30, lo)
                               },
                               marks: (now.map { [$0] } ?? []) + notes.map(\.minute) + Self.keptOpen(openFolds), room: room)
        return memo
    }
    /// Where entry `i` of `visible` starts: its minute, below any written at the same minute.
    private func top(_ i: Int) -> CGFloat {
        let e = visible[i]
        return y(e.start) + CGFloat(plan().stack[e.id] ?? 0) * rowH
    }
    private var sorted: [SchedEntry] { plan().sorted }
    /// Today: the hour the page opens at, near now. What ended before it, and the free time
    /// with it, folds into the "Earlier" line (build 13: at 7:05 PM the page still opened at
    /// 7 AM on "Free until 6 PM", a stretch already over).
    private var nearHour: Int? {
        guard startsNearNow, let now else { return nil }
        return ScheduleStart.hour(now: now, spans: entries.filter { !$0.band }.map { $0.start..<$0.end }, from: from, to: to)
    }
    /// Things that end by this hour fold into "Earlier".
    private var foldHour: Int? {
        switch (foldBefore, nearHour) {
        case let (a?, b?): max(a, b)
        case let (a?, nil): a
        case let (nil, b?): b
        default: nil
        }
    }
    private var folded: [SchedEntry] {
        guard let foldHour, !unfold else { return [] }
        return sorted.filter { $0.end <= foldHour * 60 }
    }
    private var firstHour: Int { plan().firstHour }
    private func computeFirstHour(_ sorted: [SchedEntry]) -> Int {
        guard !unfold, let foldHour else { return from }
        if nearHour == nil, !sorted.contains(where: { $0.end <= foldHour * 60 }) { return from }
        let later = sorted.filter { $0.end > foldHour * 60 }.map { $0.start / 60 }
        return max(from, ([max(from, foldHour)] + later).min() ?? from)
    }
    /// Hours above the page are hidden behind the "Earlier" line.
    private var hidesEarlier: Bool { !unfold && (firstHour > from || !folded.isEmpty) }
    private var visible: [SchedEntry] { plan().visible }
    /// No notes, no margin: an empty pink rule down the side meant nothing (UX review P4).
    private var margin: CGFloat { marginWidth > 0 && !notes.isEmpty ? max(120, marginWidth) : 0 }
    private var right: CGFloat { margin > 0 ? margin + 14 : 8 }
    private var textX: CGFloat { gut + 22 }

    /// The ruler: long empty stretches fold into one "Free until 9 PM" band (Dec 21).
    private var scale: HourScale { plan().scale! }
    private func y(_ minute: Int) -> CGFloat { CGFloat(scale.y(Double(minute))) }
    private func y(_ minute: Double) -> CGFloat { CGFloat(scale.y(minute)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if hidesEarlier || (unfold && foldHour != nil) { foldLine }
            GeometryReader { geo in
                page(width: geo.size.width)
            }
            .frame(height: CGFloat(scale.height))
            .padding(.top, 14)
            .padding(.bottom, 6)
        }
        .animation(MiraTheme.Motion.spring, value: unfold)
        .animation(MiraTheme.Motion.spring, value: openFolds)
        // Titles and the hours with them grow up to AX1; past it an hour would be taller than an
        // iPhone's screen. Hour numbers and times stop at xxxLarge (`hourCap`, on each of them).
        // The rest of Today, and the item sheet a tap opens, follow every size.
        .dynamicTypeSize(...Self.titleCap)
    }

    private var foldLine: some View {
        let open = unfold ? nil : Self.earlierOpen(folded)
        return HStack(spacing: 7) {
            Button { unfold.toggle() } label: {
                HStack(spacing: 7) {
                    // A tick only when everything folded away is done (build 14, 5.75).
                    if unfold { LineIcon(.chev, size: 12) } else if open == nil { LineIcon(.check, size: 12) }
                    Text(unfold ? "Hide earlier" : "Earlier").font(Font.custom("Inter", size: 12, relativeTo: .caption).weight(.semibold))
                    if open == nil {
                        Text(unfold ? "" : earlierSummary)
                            .font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
                .hitArea()
            }
            .buttonStyle(.plain)
            if let open {
                // The unfinished one first, with its box: "Earlier · ☐ lunch · 2 more".
                Button { toggle(open) } label: {
                    TaskBox(done: open.done).frame(width: Self.foldBox, height: Self.foldBox).hitArea()
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Mark \(open.title) done")
                Button { unfold.toggle() } label: {
                    Text(Self.earlierRest(folded, open: open))
                        .font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(MiraTheme.sub)
        .padding(.horizontal, 2)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) {
            Line().stroke(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1)
        }
    }

    /// The box on the "Earlier" line, the size of the schedule's own.
    static let foldBox: CGFloat = 17

    /// The first unfinished task folded into "Earlier", if any (build 14, 5.75: the line had a
    /// tick while lunch in it was still open).
    static func earlierOpen(_ folded: [SchedEntry]) -> SchedEntry? {
        folded.first { ($0.glyph == .task || $0.glyph == .loop) && !$0.done }
    }

    /// After the open one's box: "lunch · 2 more", or just its title.
    static func earlierRest(_ folded: [SchedEntry], open: SchedEntry) -> String {
        let more = folded.count - 1
        return more > 0 ? "\(open.title.emojiSpaced) · \(more) more" : open.title.emojiSpaced
    }

    /// What the folded morning held: its titles, or that it was free.
    private var earlierSummary: String {
        let titles = folded.map(\.title)
        if !titles.isEmpty { return titles.joined(separator: " · ") }
        return "Free until \(Labels.time(minute: firstHour * 60, withPeriod: true))"
    }

    // MARK: The page

    @ViewBuilder
    private func page(width w: CGFloat) -> some View {
        let lanes = laneMap(width: w)
        let ruler = scale
        ZStack(alignment: .topLeading) {
            hours(width: w)
            ForEach(ruler.folds, id: \.lowerBound) { f in freeBand(f, width: w) }
            asleepMarks(width: w)
            // Behind everything written, so it never strikes through a title.
            if let now, now >= firstHour * 60, now < to * 60 { nowLine(now, width: w) }
            freeGaps(width: w)
            ForEach(bandEntries.filter { $0.end > firstHour * 60 && $0.start < to * 60 }) { b in band(b, width: w) }
            if let sunset, !compact, sunset >= firstHour * 60, sunset < to * 60, ruler.fold(at: sunset) == nil {
                Text("sunset \(Labels.time(minute: sunset, withPeriod: false))")
                    .font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.faint)
                    .frame(width: w - right - 8, alignment: .trailing)
                    .offset(y: y(sunset) - 9)
            }
            // Holding an empty half hour starts an event there. The ruler folds long free stretches,
            // so each slot sits where the ruler puts its minute.
            EventSlots(day: day, hours: firstHour..<to, hourHeight: hourPx, place: { y($0) })
                .frame(width: max(0, w - right - gut)).offset(x: gut)
            ForEach(visible.filter { lanes[$0.id] != nil }) { e in
                if e.duration >= 45, !isBlock(e) {
                    Bracket(fill: fill(e), finished: isFinished(e))
                        .frame(width: 8, height: max(8, y(e.end) - y(e.start)))
                        .offset(x: gut + 8 + CGFloat(lanes[e.id]?.lane ?? 0) * 9, y: y(e.start))
                }
            }
            ForEach(Array(visible.enumerated()), id: \.element.id) { i, e in
                if lanes[e.id] != nil { entry(e, index: i, lanes: lanes, width: w) }
            }
            if margin > 0 {
                Rectangle().fill(MiraTheme.margin).frame(width: 1.5, height: CGFloat(ruler.height) + 12)
                    .offset(x: w - margin, y: -6)
                marginNotes(width: w)
            }
            if let now, now >= firstHour * 60, now < to * 60 { nowMarker(now, width: w) }
        }
        .frame(width: w, alignment: .topLeading)
    }

    private func hours(width w: CGFloat) -> some View {
        let ruler = scale
        return ForEach(Array(firstHour...to).filter { !ruler.hides(hour: $0) }, id: \.self) { hr in
            ZStack(alignment: .topLeading) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\((hr + 11) % 12 + 1)").font(MiraTheme.Fonts.serif(compact ? 17 : 19))
                        .foregroundStyle(MiraTheme.ink).monospacedDigit()
                        .lineLimit(1).fixedSize()
                    Text(hr < 12 || hr >= 24 ? "AM" : "PM").font(Font.custom("Inter", size: 8.5, relativeTo: .caption2).weight(.semibold))
                        .tracking(0.7).foregroundStyle(MiraTheme.faint).baselineOffset(6)
                        .lineLimit(1).fixedSize()
                }
                .frame(width: gut - 10, alignment: .trailing)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...Self.hourCap)
                // The now pill takes the hour's place in the gutter when they meet.
                .opacity(underPill(hr) ? 0 : 1)
                .offset(y: -4)
                Rectangle().fill(MiraTheme.rule).frame(width: max(0, w - right - gut), height: 1).offset(x: gut)
                if hr < to, !ruler.hidesHalf(after: hr) {
                    Line().stroke(MiraTheme.ruleDot, style: StrokeStyle(lineWidth: 1, dash: [1, 2.5]))
                        .frame(width: max(0, w - right - textX), height: 1)
                        .offset(x: textX, y: y(hr * 60 + 30) - y(hr * 60))
                }
            }
            .offset(y: y(hr * 60))
        }
    }

    /// Marks that keep an opened free stretch's hours on the page: one in each hour.
    static func keptOpen(_ open: Set<Range<Int>>) -> [Int] {
        open.flatMap { f in f.map { $0 * 60 + 30 } }
    }

    /// Folded empty hours: one calm line, "Free until 9 PM", that opens them when tapped (3.8).
    private func freeBand(_ f: Range<Int>, width w: CGFloat) -> some View {
        let top = y(f.lowerBound * 60), h = y(f.upperBound * 60) - top
        let until = f.upperBound >= 24 ? "midnight" : Labels.time(minute: f.upperBound * 60, withPeriod: true)
        let words = f.upperBound >= to ? "Free for the rest of the day" : "Free until \(until)"
        return Button { openFolds.insert(f) } label: {
            HStack(spacing: 8) {
                Line().stroke(MiraTheme.ruleDot, style: StrokeStyle(lineWidth: 1, dash: [1, 2.5])).frame(width: 14, height: 1)
                Text(words)
                    .font(MiraTheme.Fonts.serifItalic(compact ? 14 : 15)).foregroundStyle(MiraTheme.sub)
                    .lineLimit(1).fixedSize().layoutPriority(1)
                Line().stroke(MiraTheme.ruleDot, style: StrokeStyle(lineWidth: 1, dash: [1, 2.5])).frame(height: 1)
            }
            .frame(width: max(0, w - right - textX), height: h)
            .contentShape(Rectangle())
            .hitArea()
        }
        .buttonStyle(.plain)
        .offset(x: textX, y: top)
        .accessibilityLabel(words)
        .accessibilityHint("Shows the hours")
    }

    /// On iPhone the now pill sits in the gutter: is this hour's label under it?
    private func underPill(_ hr: Int) -> Bool {
        guard margin == 0, let now, now >= firstHour * 60, now < to * 60 else { return false }
        return abs(y(now) - (y(hr * 60) + 7)) < 19
    }

    /// Does the now line cross something written from `top`, `height` tall?
    private func nowCrosses(_ top: CGFloat, _ height: CGFloat) -> Bool {
        guard let now, now >= firstHour * 60, now < to * 60 else { return false }
        return y(now) >= top - 2 && y(now) <= top + height + 2
    }

    /// The stretches you're usually asleep, as a soft wash with a small "asleep" tag, and a
    /// dashed line where your day ends.
    @ViewBuilder
    private func asleepMarks(width w: CGFloat) -> some View {
        let lo = firstHour * 60, hi = to * 60
        let ink = MiraTheme.Today.schedLabel
        ForEach(Array(asleep.enumerated()), id: \.offset) { _, span in
            let a = max(span.lowerBound, lo), b = min(span.upperBound, hi)
            if b > a {
                Rectangle().fill(MiraTheme.ink.opacity(0.035))
                    .frame(width: max(0, w - right - gut), height: y(b) - y(a))
                    .offset(x: gut, y: y(a))
                    .allowsHitTesting(false)
                Text(span.lowerBound >= lo ? "ASLEEP" : "ASLEEP UNTIL \(Labels.time(minute: span.upperBound % 1440, withPeriod: true).uppercased())")
                    .font(Font.custom("Inter", size: compact ? 8 : 9, relativeTo: .caption2).weight(.semibold)).tracking(compact ? 1 : 1.4)
                    .foregroundStyle(ink)
                    .frame(width: w - right - 8, alignment: .trailing)
                    .offset(y: y(a) + 5)
                if span.lowerBound > lo, span.lowerBound < hi {
                    Line().stroke(ink.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(width: max(0, w - right - textX), height: 1)
                        .offset(x: textX, y: y(span.lowerBound))
                }
            }
        }
    }

    /// "free · 2h 30m" in pencil, just above the entry that ends the gap.
    private func freeGaps(width w: CGFloat) -> some View {
        let gaps: [(Int, Int)] = {
            var out: [(Int, Int)] = []
            var cur = visible.first?.start ?? 0
            for (i, e) in visible.enumerated() {
                if i > 0, e.start - cur >= 59, scale.fold(at: e.start - 30) == nil { out.append((e.start, e.start - cur)) }
                cur = max(cur, e.end)
            }
            return out
        }()
        return ForEach(gaps, id: \.0) { at, len in
            Text("free · \(Labels.duration(minutes: len))")
                .font(MiraTheme.Fonts.hand(compact ? 16 : 17)).wholeLetters().foregroundStyle(MiraTheme.pencil2)
                .background { if nowCrosses(y(at) - 24, 20) { MiraTheme.card.padding(.horizontal, -4) } }
                .frame(width: w - right - 10, alignment: .trailing)
                .offset(y: y(at) - 24)
        }
    }

    // MARK: Entries

    private var bandEntries: [SchedEntry] { entries.filter(\.band) }
    /// The tinted edge of a long band.
    static let bandStripe: CGFloat = 3

    /// A long event (four hours or more) at its real length: a quiet tinted band with its title
    /// at the top, under everything else on the page. A tap opens it.
    private func band(_ b: SchedEntry, width w: CGFloat) -> some View {
        let top = y(max(b.start, firstHour * 60))
        let bottom = y(min(b.end, to * 60))
        let left = gut + 16
        let range = "\(Labels.time(minute: b.start, withPeriod: false))–\(Labels.time(minute: b.end % (24 * 60), withPeriod: false))"
        return Button { open(b) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                EmojiTitle(b.title).font(MiraTheme.Fonts.serifItalic(compact ? 14 : 15)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                Text(range).font(Font.custom("Inter", size: 10.5, relativeTo: .caption).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                    .dynamicTypeSize(...Self.hourCap)
                Spacer(minLength: 0)
            }
            .padding(.leading, 12).padding(.trailing, 6).padding(.top, 4)
            .frame(width: max(40, w - left - right - 4), height: max(24, bottom - top), alignment: .topLeading)
            .background(MiraTheme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5).fill(MiraTheme.accent.opacity(0.35)).frame(width: Self.bandStripe).padding(.vertical, 4).padding(.leading, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: left, y: top)
        .accessibilityLabel("\(b.title), \(range)")
    }

    private func isFinished(_ e: SchedEntry) -> Bool { e.done || (now.map { e.end <= $0 } ?? false) }
    private func fill(_ e: SchedEntry) -> Double {
        guard let now else { return 0 }
        if e.end <= now { return 1 }
        if e.start <= now { return Double(now - e.start) / Double(max(1, e.duration)) }
        return 0
    }

    /// Side by side in shared columns, as many as can be read; the rest are said as "+N" on the
    /// last column, which lists them (Dec 21: an event and a task at 9 PM read "9:0915:00").
    private typealias Lanes = [String: (lane: Int, of: Int, more: [SchedEntry], first: Double)]

    /// The share a written line gets beside a block. Build 13: at an even split an 8:00 task
    /// beside a flight was cut to "tak…"; the line's words need the room more than the block,
    /// whose title can wrap inside it.
    static func besideFavour(_ size: DynamicTypeSize) -> Double { size >= .xxLarge ? 0.62 : 0.58 }

    private func laneMap(width w: CGFloat) -> Lanes {
        let full = w - (gut + 16) - right - 4
        // On a touch screen a written line takes its own height on the stretched ruler, so lines
        // share columns only with blocks, never with each other; lines at the same minute stack
        // (build 14, 4.1). With a pointer a line is held to take half an hour, as before.
        let stack = plan().stack
        let own = visible.indices.filter { stack[visible[$0].id] ?? 0 == 0 }
        let rep: [Int] = visible.indices.map { i in
            guard (stack[visible[i].id] ?? 0) > 0 else { return i }
            return own.last { $0 < i && visible[$0].start == visible[i].start && !isBlock(visible[$0]) } ?? i
        }
        let spans = own.map { i in
            let e = visible[i]
            return touch && !isBlock(e) ? e.start..<e.start + 1 : e.start..<max(e.end, e.start + 30)
        }
        let places = TimeLanes.place(spans, max: TimeLanes.most(room: full, word: WordWidth.whole("planner", serif: titleSize)))
        // From XXL a task beside an event gets the wider share (UI final recheck R10).
        let shares = TimeLanes.firstShare(spans, places: places, wantsRoom: own.map { !isBlock(visible[$0]) },
                                          favour: Self.besideFavour(typeSize))
        var out: Lanes = [:]
        for (k, p) in places.enumerated() {
            guard let lane = p.lane else { continue }
            out[visible[own[k]].id] = (lane, p.of, [], shares[k])
        }
        // The "+N" goes on the first column, which has the room to say it beside its title.
        for (k, p) in places.enumerated() where p.more > 0 {
            let hidden = places.indices.filter { places[$0].lane == nil && spans[k].contains(spans[$0].lowerBound) }
            guard let first = hidden.first else { continue }
            let home = places.indices.first { places[$0].lane == 0 && spans[$0].contains(spans[first].lowerBound) } ?? k
            out[visible[own[home]].id]?.more += hidden.map { visible[own[$0]] }
        }
        // A stacked line takes the column of the first line at its minute.
        for i in visible.indices where rep[i] != i {
            if let first = out[visible[rep[i]].id] {
                out[visible[i].id] = (first.lane, first.of, [], first.first)
            } else if let home = out.first(where: { $0.value.more.contains { $0.id == visible[rep[i]].id } })?.key {
                out[home]?.more.append(visible[i])
            }
        }
        return out
    }

    /// Events, and tasks that span time, are drawn as blocks from start to end (astrid, Dec 19:
    /// "a block that spans the end and start time", in place of the prototype's pop-out chip).
    private func isBlock(_ e: SchedEntry) -> Bool {
        e.glyph == .event || e.duration >= 30
    }

    @ViewBuilder
    private func entry(_ e: SchedEntry, index i: Int, lanes: Lanes, width w: CGFloat) -> some View {
        if isBlock(e) { block(e, lanes: lanes, width: w) } else { line(e, index: i, lanes: lanes, width: w) }
    }

    /// One event as a block on the hour grid, like the Calendar week's: a card with a dark bar
    /// on the left, the title, its note and the time inside, never past Mira's margin. The one
    /// happening now is tinted with "N min left" inside; overlapping ones share the width in
    /// columns; one under 30 minutes is a slim line, still tall enough to tap.
    @ViewBuilder
    private func block(_ e: SchedEntry, lanes: Lanes, width w: CGFloat) -> some View {
        let ln = lanes[e.id] ?? (0, 1, [], 0.5)
        let left = gut + 16
        let full = w - left - right - 4
        let col = TimeLanes.column(lane: ln.lane, of: ln.of, width: full, gap: 4, firstShare: ln.first)
        let colW = col.width
        let x = left + col.x
        let bottom = min(e.end, to * 60)
        // On a touch screen a short block is drawn a line tall, 44 (build 14, 4.1).
        let h = max(touch ? rowH : 24, y(bottom) - y(e.start) - 2)
        // Two lines (title, then note and time) only where both fit whole (QA Q18).
        let slim = e.duration < 30 || h < max(40, lineH + subH + 12)
        let isNow = now.map { e.start <= $0 && e.end > $0 } ?? false
        let fin = isFinished(e)
        let inline = margin == 0 ? notesFor(e) : []
        let range = "\(Labels.time(minute: e.start, withPeriod: false))–\(Labels.time(minute: e.end % (24 * 60), withPeriod: false))"
        // Under about an hour and a quarter there's room for two lines: the title, then the note
        // and the time together. Taller blocks give the title more lines and the time its own.
        let roomy = h >= max(64, 2 * lineH + subH + 8)
        // A narrow column (three or four at once on an iPhone): the title comes first, the time
        // gives way (Dec 19: "te 10:00", "Pi 11:30").
        let narrow = colW < 130
        let showsGlyph = e.glyph != .event && !(narrow && colW < 90)
        let titleRoom = colW - 19 - (showsGlyph ? 20 : 0) - (ln.more.isEmpty ? 0 : 30)
        // As many lines as the words need, up to three (build 13: "Flight to Los Angeles (UA 1…"
        // hid the flight number). The block grows to hold them rather than cut them.
        let titleLines = Self.blockTitleLines(e.title.emojiSpaced, room: titleRoom, serif: titleSize)
        let timeFits = true
        // The countdown and the range share a line only where both fit whole; otherwise the
        // one happening now shows its countdown in the range's place (the hours say the range).
        let countdownOnly = isNow && !Self.rangeAndCountdownFit(colW)

        Group {
            if slim {
                HStack(alignment: .center, spacing: 6) {
                    if e.glyph != .event && !(narrow && colW < 90) { glyph(e) }
                    titleButton(e, lines: 1, room: colW - (ln.more.isEmpty ? 0 : 30), fin: fin)
                    if !narrow {
                        Text(Labels.time(minute: e.start, withPeriod: false))
                            .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                    }
                    Spacer(minLength: 0)
                    // In a narrow column the note would push the title out; the tint still says now.
                    if isNow, colW >= 200 { minutesLeft(e) }
                    if !ln.more.isEmpty { moreMenu(ln.more) }
                }
                .padding(.leading, 12).padding(.trailing, 6)
                .frame(width: max(40, colW), height: h, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if showsGlyph { glyph(e) }
                        titleButton(e, lines: titleLines, room: titleRoom, fin: fin)
                        if !ln.more.isEmpty { Spacer(minLength: 0); moreMenu(ln.more) }
                    }
                    if roomy, let first = inline.first {
                        Text(first).font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                    } else if roomy, let sub = e.sub {
                        Text(sub).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                    if timeFits { HStack(spacing: 8) {
                        if !roomy, ln.of < 2, let sub = inline.first == nil ? e.sub : nil {
                            Text(sub).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                                .layoutPriority(-1)
                        }
                        if countdownOnly {
                            minutesLeft(e)
                        } else {
                            Text(narrow ? Labels.time(minute: e.start, withPeriod: false) : range)
                                .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).tracking(0.2).monospacedDigit()
                                .foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                            if isNow { minutesLeft(e) }
                        }
                        if let moved = e.movedTo {
                            Text("→ \(moved)").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                        }
                    } }
                }
                .padding(.leading, 12).padding(.trailing, 6).padding(.vertical, roomy ? 5 : 3)
                // At least its time's height, taller when its words need it: nothing is cut by
                // its border (build 13).
                .frame(width: max(40, colW), alignment: .topLeading)
                .frame(minHeight: h, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background { wholeTap(e) }
        .background(isNow ? MiraTheme.accent.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1.5).fill(isNow ? MiraTheme.accent : (fin ? MiraTheme.faint : MiraTheme.ink))
                .frame(width: 3).padding(.vertical, 4).padding(.leading, 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(isNow ? MiraTheme.accent.opacity(0.55) : MiraTheme.line, lineWidth: isNow ? 1.4 : 1))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(isNow ? 0.22 : 0.10), radius: isNow ? 8 : 4, y: isNow ? 5 : 2)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .miraHover(.lift)
        .onTapGesture { open(e) }
        .modifier(TaskMenu(entry: e, menu: menu))
        .offset(x: x, y: y(e.start) + 1)
        .accessibilityElement(children: .contain)
    }

    /// A block's title lines: what its words need, up to three; one when a word won't fit whole.
    /// A word wider than the column wraps inside itself rather than cutting the rest away.
    static func blockTitleLines(_ title: String, room: CGFloat, serif: CGFloat) -> Int {
        besideTitleLines(title, width: room, room: .infinity, lineH: 1, serif: serif, most: 4)
    }

    /// "6:48–8:22" and "1h 17m left" side by side need about this much of a block's width.
    static func rangeAndCountdownFit(_ colW: CGFloat) -> Bool { colW - 18 >= 160 }

    private func titleButton(_ e: SchedEntry, lines most: Int, room: CGFloat, fin: Bool) -> some View {
        // The lines were worked out from the words (`blockTitleLines`): a word wider than the
        // column wraps inside itself rather than cutting the title (build 13).
        titleText(e, lines: most, fin: fin)
    }

    @ViewBuilder
    private func titleText(_ e: SchedEntry, lines: Int, fin: Bool) -> some View {
        let words = EmojiTitle(e.title).font(MiraTheme.Fonts.serif(compact ? 15 : 15.5))
            .foregroundStyle(e.done ? MiraTheme.sub : MiraTheme.ink)
            .strikethrough(e.done, color: MiraTheme.ink.opacity(0.55))
            .lineLimit(lines)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: lines > 1)
        if touch {
            // The whole block is the tap (`wholeTap`); the words are only words.
            words.allowsHitTesting(false).accessibilityHidden(true).layoutPriority(2)
        } else {
            Button { open(e) } label: { words }
                .buttonStyle(.plain)
                .layoutPriority(2)
        }
    }

    /// On a touch screen the whole line or block opens its thing: one button behind the words,
    /// as big as the line (at least 44 tall), with the tick box and "+N" over it taking their
    /// own taps (build 14, 4.1).
    @ViewBuilder
    private func wholeTap(_ e: SchedEntry) -> some View {
        if touch {
            Button { open(e) } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(e.title)
                .accessibilityHint("Opens it")
        }
    }

    /// "+2": the things at this time with no room beside it, listed to open.
    private func moreMenu(_ more: [SchedEntry]) -> some View {
        MiraMenu {
            ForEach(more) { m in
                Button("\(Labels.time(minute: m.start, withPeriod: true))  \(m.title)") { open(m) }
            }
        } label: {
            Text("+\(more.count)").font(Font.custom("Inter", size: 11.5, relativeTo: .caption).weight(.semibold))
                .foregroundStyle(MiraTheme.accentInk).lineLimit(1).fixedSize()
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(MiraTheme.accentSoft, in: Capsule())
                .padding(8).contentShape(Rectangle()).padding(-8)
                // At least 44 by 44 whatever its count (build 11: "+2" reached 41 across; build 13:
                // the "+1" was 30 tall).
                .hitArea()
        }
        .accessibilityLabel("\(more.count) more at this time: \(more.map(\.title).joined(separator: ", "))")
    }

    /// The one "N min left" pencil chip (prototype .now-left), on blocks and lines alike.
    private func minutesLeft(_ e: SchedEntry) -> some View {
        let left = max(0, e.end - (now ?? e.start))
        return Text(left < 60 ? "\(left) min left" : "\(Labels.duration(minutes: left)) left")
            .font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.accent)
            .padding(.horizontal, 6).padding(.top, 1).padding(.bottom, 2)
            .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(MiraTheme.accent.opacity(0.18)))
            .rotationEffect(.degrees(-1.2))
            .lineLimit(1).fixedSize()
    }

    /// Lines for a timed title sharing the hour with an event: what its words need, within the
    /// room before the next entry, at most three. A word too wide for the column keeps one cut line.
    /// Room a line's box (and a repeating task's ↻ badge) takes before its title.
    static let loopBadgeRoom: CGFloat = 8
    static func besideGlyphRoom(_ glyph: SchedEntry.Glyph) -> CGFloat { glyph == .loop ? 31 : 23 }
    /// A line's title room beside a block: its column less its box.
    static func besideTitleRoom(width: CGFloat, glyph: SchedEntry.Glyph) -> CGFloat { width - besideGlyphRoom(glyph) - 2 }

    /// Lines for a line's title beside a block (build 13): every line its words need, within
    /// the room down to the next thing in its column, up to six. A word wider than the column
    /// wraps inside itself rather than cutting the title to "tak…".
    static func besideTitleLines(_ title: String, width: CGFloat, room: CGFloat, lineH: CGFloat, serif: CGFloat, most: Int = 6) -> Int {
        let need = WordWidth.fits(title, in: width, serif: serif)
            ? WordWidth.lines(title, in: width, serif: serif)
            : Int((WordWidth.whole(title, serif: serif) / max(1, width)).rounded(.up)) + 1
        let fit = room.isFinite ? max(1, Int((room - 4) / lineH)) : most
        return max(1, min(most, fit, need))
    }

    static func besideLines(_ title: String, width: CGFloat, room: CGFloat, lineH: CGFloat, serif: CGFloat) -> Int {
        guard WordWidth.fits(title, in: width, serif: serif) else { return 1 }
        let fit = max(1, Int((room - 4) / lineH))
        return max(1, min(3, fit, WordWidth.lines(title, in: width, serif: serif)))
    }

    @ViewBuilder
    private func line(_ e: SchedEntry, index i: Int, lanes: Lanes, width w: CGFloat) -> some View {
        let ln = lanes[e.id] ?? (0, 1, [], 0.5)
        // Room before the next entry, less the "free · 2h" line when one sits above it, so
        // nothing written here runs into that pencil note (Dec 19).
        let freeAbove = i + 1 < visible.count && visible[i + 1].start - e.end >= 59
        let room = i + 1 < visible.count ? top(i + 1) - top(i) - (freeAbove ? 26 : 0) : max(99, rowH)
        // Entries end before Mira's margin, always: nothing crosses the pink line (prototype
        // U.schedule: the margin is a fixed band at the right edge, entries stop at margin + 14).
        let full = w - textX - right - 6
        // Sharing the hour: the same columns as the blocks beside it, each with its own time.
        let (x, width): (CGFloat, CGFloat) = {
            if ln.of < 2 { return (textX, full) }
            let left = gut + 16
            let col = TimeLanes.column(lane: ln.lane, of: ln.of, width: w - left - right - 4, gap: 4, firstShare: ln.first)
            return (left + col.x + 6, col.width - 6)
        }()
        let isNow = now.map { e.start <= $0 && e.end > $0 } ?? false
        let nextIndex = now.flatMap { Self.nextIndex(visible, now: $0) }
        let isNext = nextIndex == i
        let long = e.duration >= 45
        let inline = margin == 0 ? notesFor(e) : []
        let fin = isFinished(e)
        // When the title and its subtitle won't share one line and there's a line below,
        // the subtitle goes there whole instead of being cut.
        let hasBelow = long || room >= 34
        let lineFits = CGFloat(e.title.count) * 7.4 + CGFloat((e.sub ?? "").count) * 6.0 + 41 + 26 + 12 <= width
        // Titles may wrap, but only into the room before the next entry (about 20 pt a line);
        // the subtitle stays one line, cut with "…" at the column edge, and goes below only
        // when there's a whole line free under the title (Dec 19: the 5:30 walk's two-line
        // subtitle ran into the 6:15 row).
        // Beside another entry, a title that would cut to a word takes a second line when the
        // hour has room under it (UI recheck R10: "play…").
        // Build 9: as many lines as the words need (up to three), not a flat two ("play / one ches…").
        // Build 13: beside a block the time moves under the title, so the title has the
        // column's width less its box ("tak…" had about 50 points after the time and box).
        let beside = ln.of > 1
        let besideRoom = Self.besideTitleRoom(width: width, glyph: e.glyph)
        // Room down to the next thing in this column (the block beside it doesn't count).
        let laneRoom: CGFloat = {
            guard let j = visible.indices.first(where: { $0 > i && (lanes[visible[$0].id].map { $0.lane == ln.lane || $0.of < 2 } ?? false) })
            else { return y(to * 60) - top(i) }
            return top(j) - top(i)
        }()
        // On a touch screen the line's words stay inside its own height, so its tap never
        // reaches over the next line's (build 14, 4.1): the line under the title comes off first.
        let below: CGFloat = touch && (hasBelow || beside) ? subH : 0
        let titleLines = !beside ? min(3, max(1, Int((room - 4 - below) / lineH)))
            : Self.besideTitleLines(e.title.emojiSpaced, width: besideRoom, room: laneRoom - below, lineH: lineH, serif: titleSize)
        let subBelow = e.sub != nil && !compact && ln.of < 2 && inline.isEmpty && hasBelow && !lineFits
            && room >= CGFloat(min(titleLines, lineFits ? 1 : 2)) * lineH + subH

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: beside ? 6 : 9) {
                if !beside {
                    Text(Labels.time(minute: e.start, withPeriod: false))
                        .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(fin ? MiraTheme.faint : MiraTheme.sub)
                        .lineLimit(1).fixedSize()
                        .dynamicTypeSize(...Self.hourCap)
                        .frame(minWidth: timeWidth, alignment: .leading)
                }
                glyph(e)
                // Wraps rather than cuts, beside a block too. The title keeps its words; the
                // note and subtitle give way first. On a touch screen the whole line is the tap.
                titleText(e, lines: titleLines, fin: fin)
                if !long, room < 38, inline.isEmpty, ln.of < 2 { pencilNotes(e, isNow: isNow, isNext: isNext) }
                if !ln.more.isEmpty { Spacer(minLength: 0); moreMenu(ln.more) }
                if let first = inline.first, !compact {
                    Text(first).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(2)
                } else if let sub = e.sub, !compact, ln.of < 2, !subBelow {
                    Text(sub).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                }
            }
            .frame(minHeight: 22)
            .padding(.horizontal, isNow ? 4 : 0)
            .background {
                if isNow {
                    RoundedRectangle(cornerRadius: 7).fill(MiraTheme.cardWarm).padding(-4)
                        .shadow(color: Color(red: 90 / 255, green: 60 / 255, blue: 20 / 255).opacity(0.35), radius: 6, y: 4)
                }
            }
            if beside {
                // The time, and "in 20m" or what's left, under the title beside a block.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Labels.time(minute: e.start, withPeriod: false))
                        .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(fin ? MiraTheme.faint : MiraTheme.sub)
                        .lineLimit(1).fixedSize()
                        .dynamicTypeSize(...Self.hourCap)
                    pencilNotes(e, isNow: isNow, isNext: isNext)
                }
                .padding(.leading, Self.besideGlyphRoom(e.glyph))
                .frame(minHeight: 18)
            } else if hasBelow {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if subBelow, let sub = e.sub {
                        Text(sub).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                    if long, !compact, ln.of < 2 {
                        // "10:00–11:00" never breaks inside a number.
                        Text("\(Labels.time(minute: e.start, withPeriod: false))–\(Labels.time(minute: e.end, withPeriod: false))")
                            .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).tracking(0.2)
                            .foregroundStyle(MiraTheme.faint)
                            .lineLimit(1).fixedSize()
                            .layoutPriority(3)
                    }
                    pencilNotes(e, isNow: isNow, isNext: isNext)
                    // On a phone there is no margin: Mira's note sits under the title, as on paper.
                    if compact, let first = inline.first {
                        Text(first).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                    }
                }
                .padding(.leading, 41)
                .frame(minHeight: 18)
            } else if compact, let first = inline.first {
                Text(first).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                    .padding(.leading, 41)
            }
        }
        // Paper behind the words where the now line passes, so it stops at them.
        .background { if nowCrosses(y(e.start), CGFloat(titleLines) * lineH + (hasBelow || beside ? subH + 4 : 4)) { MiraTheme.card.padding(.horizontal, -4) } }
        .padding(.top, 3)
        // On a touch screen a line is at least 44 tall, the whole of it one tap (4.1).
        .frame(width: max(40, width), alignment: .leading)
        .frame(minHeight: touch ? rowH : nil, alignment: .topLeading)
        .background { wholeTap(e) }
        // Words drawn over the line's button pass their tap to the line, so a tap on the time
        // or the title opens it too.
        .modifier(LineTap(on: touch) { open(e) })
        .modifier(TaskMenu(entry: e, menu: menu))
        .offset(x: x, y: top(i))
        .accessibilityElement(children: .contain)
    }

    /// The next thing still to do after now: a ticked task is done, so it gets no "in 55m"
    /// (build 13: the 8:00 task was ticked and still said "in 55m").
    static func nextIndex(_ entries: [SchedEntry], now: Int) -> Int? {
        entries.firstIndex { $0.start > now && !$0.done }
    }

    @ViewBuilder
    private func pencilNotes(_ e: SchedEntry, isNow: Bool, isNext: Bool) -> some View {
        if let moved = e.movedTo {
            Text("→ \(moved)").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
        }
        if isNow { minutesLeft(e) }
        if isNext, let now {
            Text("in \(Labels.duration(minutes: e.start - now))").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.Today.pencilWarm)
                .fixedSize()
        }
    }

    @ViewBuilder
    private func glyph(_ e: SchedEntry) -> some View {
        switch e.glyph {
        case .task:
            Button { toggle(e) } label: {
                // The box is 17; the tap is 44 each way (it was 43: component tests, build 11).
                TaskBox(done: e.done).frame(width: 17, height: 17).hitArea()
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(e.done ? "Mark \(e.title) not done" : "Mark \(e.title) done")
            // One rule for ticks, as the Today list's Check: success on done, nothing on undo.
            .sensoryFeedback(trigger: e.done) { _, done in done ? .success : nil }
        case .loop:
            // A repeating task is a task: the same box, ticking this day only; its ↻ is a small
            // badge by the box, never in its place (astrid, build 7: "why can't I check off
            // repeat tasks?").
            Button { toggle(e) } label: {
                TaskBox(done: e.done).frame(width: 17, height: 17)
                    .overlay(alignment: .bottomTrailing) {
                        RepeatMark().scaleEffect(0.75).offset(x: 8, y: 5).accessibilityHidden(true)
                    }
                    // The ↻ badge has its own room, so it never sits on the title's emoji plate
                    // (build 13).
                    .padding(.trailing, Self.loopBadgeRoom)
                    .hitArea()
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(e.done ? "Mark \(e.title) not done" : "Mark \(e.title) done")
            .accessibilityValue("Repeats")
            .sensoryFeedback(trigger: e.done) { _, done in done ? .success : nil }
        case .routine:
            KindGlyph(.routine, size: 10).foregroundStyle(MiraTheme.ink).frame(width: 10)
        case .event:
            KindGlyph(.event, size: 10).foregroundStyle(MiraTheme.ink).frame(width: 10)
        }
    }

    // MARK: Margin and now

    private func notesFor(_ e: SchedEntry) -> [String] {
        notes.filter { n in
            let best = visible.min { abs($0.start - n.minute) + ($0.start > n.minute + 18 ? 30 : 0) < abs($1.start - n.minute) + ($1.start > n.minute + 18 ? 30 : 0) }
            return best?.id == e.id
        }.map(\.text)
    }

    /// Where each margin note sits: its text, top and height.
    private func placedNotes() -> [(text: String, y: CGFloat, height: CGFloat)] {
        let fs: CGFloat = compact ? 17 : 18
        let lh = fs * 1.05, cw = fs * 0.42, wpx = noteWidth
        var floor: CGFloat = -1
        let nowY = now.map { y($0) }
        return notes.filter { $0.minute >= firstHour * 60 }.map { n in
            var px = max(y(n.minute), floor)
            let hgt = ceil(CGFloat(n.text.count) * cw / wpx) * lh
            if let nowY, px < nowY + 14, px + hgt > nowY - 12 { px = nowY + 14 }
            floor = px + hgt + 8
            return (n.text, px, hgt)
        }
    }

    /// A margin note's text width: clear of the page's right edge, where handwriting's last
    /// strokes were cut off in iPhone portrait (UX review P23).
    private var noteWidth: CGFloat { max(40, margin - 26) }

    private func marginNotes(width w: CGFloat) -> some View {
        let fs: CGFloat = compact ? 17 : 18
        let wpx = noteWidth
        let placed = placedNotes().map { ($0.text, $0.y) }
        return ForEach(Array(placed.enumerated()), id: \.offset) { i, p in
            PencilNote(p.0, size: fs, arrow: true)
                // Placed for this size: at the largest text the notes grew into each other on the
                // iPad (build 14 review). Capped as the hours are; the event says it in full.
                .dynamicTypeSize(...Self.hourCap)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: wpx + 17, alignment: .leading)
                .writeIn(delay: 1.2 + Double(i) * 0.35, duration: 1.1)
                .offset(x: w - margin + 2, y: p.1 - 4)
        }
    }

    /// The amber line across the page. It is drawn first, behind the blocks and the words.
    private func nowLine(_ now: Int, width w: CGFloat) -> some View {
        NowLine().stroke(MiraTheme.accent, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            .frame(width: max(0, (margin > 0 ? w - margin : w) - gut), height: 6)
            .offset(x: gut, y: y(now) - 3)
            .accessibilityHidden(true)
    }

    /// The bead at the line's start and the time at its edge: in Mira's margin, or on iPhone in
    /// the hours' gutter. Neither is ever over a title.
    @ViewBuilder
    private func nowMarker(_ now: Int, width w: CGFloat) -> some View {
        let ny = y(now)
        GlowBead().offset(x: gut + 7 - 5.5, y: ny - 5.5)
        NowTag(minute: now, inside: margin == 0)
            .dynamicTypeSize(...Self.hourCap)
            .fixedSize()
            .alignmentGuide(.leading) { d in margin == 0 ? d.width - (gut - 1) : -(w - margin - 1) }
            .offset(y: ny - 9)
    }
}

// MARK: - Pieces

private struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: 0, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// The hand-drawn now line: a faint wobble, not a ruler line.
private struct NowLine: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 1000
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 3))
        p.addCurve(to: CGPoint(x: 600 * sx, y: 2.6), control1: CGPoint(x: 200 * sx, y: 2), control2: CGPoint(x: 400 * sx, y: 4))
        p.addCurve(to: CGPoint(x: 1000 * sx, y: 3), control1: CGPoint(x: 800 * sx, y: 1.2), control2: CGPoint(x: 900 * sx, y: 3.4))
        return p
    }
}

private struct GlowBead: View {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Circle().fill(MiraTheme.accent).frame(width: 11, height: 11)
            .background(Circle().fill(MiraTheme.accent.opacity(on ? 0.08 : 0.18)).padding(on ? -7 : -3))
            .shadow(color: MiraTheme.accent.opacity(on ? 0.35 : 0.25), radius: on ? 9 : 5)
            .onAppear {
                guard !reduceMotion, !MiraTheme.Motion.still else { return }
                withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

private struct NowTag: View {
    let minute: Int
    let inside: Bool
    var body: some View {
        HStack(spacing: 4) {
            if !inside {
                ZStack {
                    Circle().stroke(.white.opacity(0.45), lineWidth: 1.4)
                    Capsule().fill(.white).frame(width: 1.4, height: 4).offset(y: -2)
                }
                .frame(width: 10, height: 10)
            }
            Text("\(inside ? "" : "now ")\(Labels.time(minute: minute, withPeriod: false))")
                .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.bold)).monospacedDigit()
        }
        .foregroundStyle(.white)
        .padding(.leading, inside ? 5 : 6).padding(.trailing, inside ? 5 : 8).padding(.vertical, 2)
        .background(MiraTheme.accent, in: UnevenRoundedRectangle(topLeadingRadius: inside ? 10 : 0, bottomLeadingRadius: inside ? 10 : 0,
                                                                bottomTrailingRadius: 10, topTrailingRadius: 10))
        .shadow(color: Color(red: 160 / 255, green: 100 / 255, blue: 20 / 255).opacity(0.5), radius: 7, y: 6)
        // The tag shows just the time in the hours' gutter (sized to it, never cut: see
        // ScheduleClipTests); "Now" and the period are read out (real-data crawl, Dec 21).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Now, \(Labels.time(minute: minute))")
    }
}

/// The gut bracket: fills with ink as time passes and closes when the entry is over.
private struct Bracket: View {
    let fill: Double
    let finished: Bool
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment: .topLeading) {
                Rectangle().fill(MiraTheme.Today.bracket).frame(width: 1.2, height: max(0, h - 6)).offset(x: 3, y: 3)
                Rectangle().fill(finished ? MiraTheme.pencil : MiraTheme.ink).frame(width: 1.6, height: max(0, (h - 6) * fill)).offset(x: 3, y: 3)
                Rectangle().fill(finished ? MiraTheme.pencil : MiraTheme.ink).frame(width: 8, height: 1.2).offset(y: 2)
                Rectangle().fill(MiraTheme.pencil).frame(width: 8, height: 1.2).offset(y: h - 3).opacity(finished ? 1 : 0)
            }
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1), value: fill)
        }
        .accessibilityHidden(true)
    }
}

/// The task box on the schedule; its tick draws itself.
private struct TaskBox: View {
    let done: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2.6 * 15 / 14).stroke(MiraTheme.ink, lineWidth: 1.4).padding(1.5 * 15 / 14)
            SVGPath("M3.6 7.4l2.4 2.4L11.6 3", viewBox: CGRect(x: 0, y: 0, width: 14, height: 14))
                .trim(from: 0, to: done ? 1 : 0)
                .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5), value: done)
        }
        .frame(width: 15, height: 15)
    }
}

/// A repeating session (a walk, lunch): the loop fills in when it's logged.
private struct LoopGlyph: View {
    let done: Bool
    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: done ? 1 : 0).stroke(MiraTheme.ink, lineWidth: 6.8 * 17 / 16)
                .rotationEffect(.degrees(-90)).frame(width: 6.8 * 17 / 16, height: 6.8 * 17 / 16)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.8), value: done)
            SVGPath("M13 8a5 5 0 1 1-1.5-3.6M13 2.2v3h-3", viewBox: CGRect(x: 0, y: 0, width: 16, height: 16))
                .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 17, height: 17)
    }
}


/// On a touch screen, a tap anywhere on a line opens it (4.1); with a pointer the line's
/// empty parts stay clear for the hours under it.
private struct LineTap: ViewModifier {
    let on: Bool
    let open: () -> Void
    func body(content: Content) -> some View {
        if on { content.contentShape(Rectangle()).onTapGesture(perform: open) } else { content }
    }
}

/// What a task's menu does, on the Schedule and in the Today list.
enum TaskMenuAction { case edit, tomorrow, move, delete }

/// Long press (right click on the Mac) on a task or session on the Schedule.
private struct TaskMenu: ViewModifier {
    let entry: SchedEntry
    let menu: ((SchedEntry, TaskMenuAction) -> Void)?
    func body(content: Content) -> some View {
        if let menu, entry.glyph == .task || entry.glyph == .loop {
            content.contextMenu {
                Button("Edit") { menu(entry, .edit) }
                if !entry.done {
                    Button("Move to…") { menu(entry, .move) }
                    Button("Tomorrow") { menu(entry, .tomorrow) }
                    // Delete goes to Trash; on one day of a repeat, only that day (build 13, 1.5).
                    Button(entry.glyph == .loop ? "Skip this time" : "Delete", role: .destructive) { menu(entry, .delete) }
                }
            }
        } else {
            content
        }
    }
}
