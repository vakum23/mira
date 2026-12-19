import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Today's living tracker widgets (prototype `U.trackers`): a mood sticker, a glass of water with
/// waves, a steps path with a walker, a sleep score ring, a breathing mindful orb, the book and
/// show you're on, and a countdown. Health-backed trackers read Apple Health when it's connected;
/// otherwise they show what was logged by hand. Nothing from Health is stored.
struct TrackersGrid: View {
    let today: LocalDay
    let columns: Int
    var showsAdd = true
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var health: [HealthMetric: Double] = [:]
    @State private var picking: Tracker?
    @State private var library = false
    @State private var amount: Tracker?
    @State private var counts: [UUID: Int] = [:]
    @State private var width: CGFloat = 0

    var body: some View {
        let _ = session.revision
        let trackers = session.queries.trackers().filter { $0.placement == .today }
        let rows = pack(trackers)
        let cell = max(0, (width - CGFloat(columns - 1) * 12) / CGFloat(columns))
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row, id: \.key) { c in
                        Group {
                            if let t = c.tracker { tile(t) } else { addTile }
                        }
                        .frame(width: width > 0 ? cell * CGFloat(c.span) + CGFloat(c.span - 1) * 12 : nil)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.top, 10)
        .sheet(item: $picking) { t in MoodSheet(tracker: t, today: today) }
        .trackerLibrary(isPresented: $library)
        .sheet(item: $amount) { t in AmountSheet(tracker: t) { v in if t.mode == .thing { logThing(t, v) } else { log(t, v) } } }
        .task(id: "\(today.iso)-\(session.revision)-\(connections?.revision ?? 0)") { await readHealth(trackers) }
    }

    struct Cell { let key: String; let tracker: Tracker?; let span: Int }

    /// Rows of cells; steps, reading and watching take two columns when there are two or more.
    private func pack(_ trackers: [Tracker]) -> [[Cell]] {
        var cells = trackers.map { t in
            Cell(key: t.id.uuidString, tracker: t, span: columns >= 2 && ([.steps, .reading, .watching].contains(t.kind) || t.mode == .thing) ? 2 : 1)
        }
        if showsAdd { cells.append(Cell(key: "add", tracker: nil, span: 1)) }
        // Dense packing, like CSS grid-auto-flow: dense, so a wide tile never leaves a hole.
        var rows: [[Cell]] = []
        for c in cells {
            if let i = rows.firstIndex(where: { $0.reduce(0) { $0 + $1.span } + c.span <= columns }) {
                rows[i].append(c)
            } else {
                rows.append([c])
            }
        }
        return rows
    }

    private func readHealth(_ trackers: [Tracker]) async {
        await connections?.refreshHealth()
        // Health first where there is Health (never on a Mac); calendar counts either way.
        if let source = connections?.health, source.isAvailable {
            var out: [HealthMetric: Double] = [:]
            for t in trackers where t.readsHealth {
                guard let metric = HealthMetric(config: t.config, kind: t.kind) else { continue }
                if let v = await source.value(metric, on: today) { out[metric] = v }
            }
            health = out
        }
        // Calendar counts ("date nights this month") are read here too, never stored.
        var n: [UUID: Int] = [:]
        if let cal = connections?.calendar, cal.hasAccess {
            for t in trackers where t.config.from == .calendar {
                n[t.id] = cal.count(phrase: t.config.phrase ?? "", period: t.config.resolvedPeriod, today: today, weekStart: session.preferences.weekStart)
            }
        }
        counts = n
    }

    /// The day's value: Health's reading when there is one, else what was logged.
    private func reading(of t: Tracker) -> Double {
        let logged = t.total(on: today)
        guard t.readsHealth, let metric = HealthMetric(config: t.config, kind: t.kind), let h = health[metric] else { return logged }
        return metric.shown(h)
    }

    /// Whether Mira can read the tracker's source at all.
    private func log(_ t: Tracker, _ value: Double, label: String? = nil) {
        // Health and calendar values are read, never typed.
        guard t.takesManualLogs else { return }
        let before = reading(of: t)
        let u = session.performQuietly { $0.log(t, on: today, value: value, label: label) }
        // Every glass can be taken back: "1 glass · 3 of 8", and the goal says so when reached.
        if t.kind == .water {
            let goal = t.goal ?? 8
            let now = before + value
            let message = before < goal && now >= goal ? "\(Int(goal)) glasses. Water done for today."
                : "\(Labels.number(value)) \(value == 1 ? "glass" : "glasses") · \(Labels.number(now)) of \(Labels.number(goal))"
            session.show(Undo(message, revert: u.revert))
        } else {
            session.show(u)
        }
    }

    @ViewBuilder
    private func tile(_ t: Tracker) -> some View {
        let value = reading(of: t)
        if t.mode == .thing {
            ThingTile(tracker: t, today: today)
        } else if t.config.resolvedTile != .widget, t.mode == .number || t.config.check == .count {
            let fromElsewhere = t.config.from == .health || t.config.from == .calendar
            GoalTile(name: t.name, value: t.config.from == .calendar ? Double(counts[t.id] ?? 0) : value, goal: t.goal,
                     unit: t.unit ?? "", style: t.config.resolvedTile, color: MiraTheme.accent,
                     tap: fromElsewhere ? nil : { amount = t })
        } else {
            kindTile(t, value: value)
        }
    }

    @ViewBuilder
    private func kindTile(_ t: Tracker, value: Double) -> some View {
        switch t.kind {
        case .mood:
            let mood = Mood.forLabel(t.latest(on: today)?.label)
            Button { picking = t } label: {
                TrackerShell {
                    HStack(spacing: 12) {
                        MoodFace(mood ?? Mood.named("calm")!, size: 58).opacity(mood == nil ? 0.45 : 1)
                            .pop(on: mood != nil)
                        VStack(alignment: .leading, spacing: 3) {
                            TileKicker("Mood", color: Color(miraHex: "#C98A3A"))
                            Text(mood?.label ?? "How are you?").font(MiraTheme.Fonts.serif(mood == nil ? 17 : 22)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        }
                    }
                }
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(mood.map { "Mood, \($0.label). Change" } ?? "Log your mood")
        case .water:
            let goal = t.goal ?? 8
            TrackerShell {
                HStack(spacing: 12) {
                    WaterGlass(level: min(1, value / goal)).frame(width: 72 * 120 / 170, height: 72)
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker("Water", color: Color(miraHex: "#5E97E0"))
                        BigValue("\(Int(value))", small: " of \(Int(goal))")
                        TileButton("+ Glass", color: Color(miraHex: "#5E97E0")) { log(t, 1) }
                    }
                }
            }
        case .steps:
            let goal = t.goal ?? 15_000
            let p = min(1, value / goal)
            TrackerShell(stacked: true) {
                TileKicker("Steps", color: Color(miraHex: "#E06A9B"))
                StepsPath(progress: p).frame(height: 58)
                HStack(alignment: .center) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        BigValue(Int(value).formatted())
                        Text(p >= 1 ? "goal reached" : "\(Int(goal - value).formatted()) to go").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                    }
                    Spacer()
                    if let from = t.readOnlySource {
                        SourceNote(source: from, empty: value == 0)
                    } else {
                        TileButton("+1,500", color: Color(miraHex: "#E06A9B")) { log(t, 1_500) }
                    }
                }
            }
            .overlay { Confetti(trigger: p >= 1 ? 1 : 0) }
            .contentShape(Rectangle())
            .onTapGesture { if !t.takesManualLogs { library = true } }
        case .sleep:
            let goal = t.goal ?? 8
            let sleep = value > 0 ? SleepReading(minutes: value * 60, goalHours: goal) : nil
            let score = sleep?.score
            TrackerShell {
                HStack(spacing: 12) {
                    SleepRing(score: score).frame(width: 66, height: 66)
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker("Sleep", color: Color(miraHex: "#8776C9"))
                        BigValue(value > 0 ? Labels.duration(minutes: Int(value * 60)) : "—", size: 22)
                        Text("goal \(Labels.duration(minutes: Int(goal * 60)))\(sleep?.word.map { " · \($0)" } ?? "")")
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                        if let from = t.readOnlySource { SourceNote(source: from, empty: value == 0) }
                    }
                }
            }
            .contentShape(Rectangle())
            // Typed sleep (no Health) is logged here: hours slept, from the amount sheet.
            .onTapGesture { if t.takesManualLogs { amount = t } else { library = true } }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(t.takesManualLogs ? "Log last night's sleep" : "")
        case .mindful:
            let goal = t.goal ?? 20
            let manual = t.takesManualLogs
            Button { if manual { log(t, 2) } else { library = true } } label: {
                TrackerShell {
                    HStack(spacing: 12) {
                        MindfulOrb(full: value >= goal).frame(width: 54, height: 54)
                        VStack(alignment: .leading, spacing: 3) {
                            TileKicker("Mindful", color: Color(miraHex: "#4C9E90"))
                            BigValue("\(Int(value))", small: " of \(Int(goal))m")
                            if let from = t.readOnlySource {
                                SourceNote(source: from, empty: value == 0)
                            } else {
                                Text(value >= goal ? "done today" : "+2 min").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                            }
                        }
                    }
                }
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(manual ? "Mindful, \(Int(value)) of \(Int(goal)) minutes. Add two minutes" : "Mindful, \(Int(value)) of \(Int(goal)) minutes, from Apple Health")
        case .reading, .watching:
            mediaTile(t, today: value)
        case .countdown:
            let words = DayCount.words(t.targetDay, since: false, today: today)
            TrackerShell {
                VStack(alignment: .leading, spacing: 3) {
                    // The name is the kicker ("Trip countdown"); the line under the number
                    // never repeats it.
                    TileKicker(t.name, color: MiraTheme.accent)
                    Text(words.big).font(MiraTheme.Fonts.serif(44)).foregroundStyle(MiraTheme.ink).monospacedDigit()
                    Text(words.line).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .custom:
            CustomTile(tracker: t, today: today, value: value, count: counts[t.id],
                       pickFace: { picking = t }, askAmount: { amount = t })
        }
    }

    /// A thing being tracked: its cover, how far along, and today's log in its own unit (pages,
    /// episodes, chapters, or one tap for a film or a game). At the end, Mira asks once.
    @ViewBuilder
    private func mediaTile(_ t: Tracker, today todayValue: Double) -> some View {
        let item = session.queries.item(of: t)
        let type = item?.itemType ?? t.config.itemType ?? (t.kind == .reading ? .book : t.kind == .watching ? .show : .other)
        let unit = ThingUnit.of(type)
        let color = Color(miraHex: type == .book || type == .manga ? "#4FA87E" : type == .game ? "#5E7FD0" : "#C2577A")
        let done = session.queries.runningTotal(of: t, through: today)
        let total = item?.total ?? t.goal
        let finished = item?.isDone == true
        let asking = session.queries.asksToFinish(t, through: today)
        TrackerShell {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    CoverArt(title: item?.title ?? t.name, width: 56, height: 82)
                    if let item, item.coverRef != nil || item.photo != nil { CoverView(item: item, width: 56).frame(height: 82).clipped() }
                }
                .frame(width: 56, height: 82)
                VStack(alignment: .leading, spacing: 3) {
                    TileKicker(unit.isYes ? (type == .film ? "Watching" : type == .game ? "Playing" : t.name) : type == .book || type == .manga ? "Reading" : "Watching", color: color)
                    Text(item?.title ?? t.name.capitalizedFirst).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    if unit.isYes {
                        let days = (t.logs ?? []).filter { $0.deletedAt == nil }.count
                        Text(finished ? "Finished" : todayValue > 0 ? "\(unit.prompt.capitalizedFirst) ✓" : days > 0 ? "\(days) \(days == 1 ? "day" : "days") so far" : "Not yet")
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        if asking { FinishAsk(tracker: t, color: color) } else {
                            TileButton(todayValue > 0 ? "Done today" : unit.prompt.capitalizedFirst, color: color) {
                                if todayValue == 0 { logThing(t, 1) }
                            }
                        }
                    } else {
                        let u = unit.unit ?? ""
                        Text(total.map { "\(Int(min(done, $0))) of \(Int($0)) \(u)" } ?? "\(Int(done)) \(u)")
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        if let total, total > 0 {
                            GeometryReader { g in
                                Capsule().fill(color.opacity(0.18))
                                    .overlay(alignment: .leading) { Capsule().fill(color).frame(width: g.size.width * min(1, done / total)) }
                            }
                            .frame(height: 5)
                            .padding(.vertical, 3)
                            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9), value: done)
                        }
                        if asking { FinishAsk(tracker: t, color: color) } else { HStack(spacing: 8) {
                            let step: Double = type == .book ? 10 : 1
                            TileButton(type == .book ? "+10 pages" : "+1 \(u.hasSuffix("s") ? String(u.dropLast()) : u)", color: color) { logThing(t, step) }
                            Button { amount = t } label: {
                                Text(todayValue > 0 ? "\(Int(todayValue)) today" : "More…").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 3)
                        } }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// "Mark as finished?" asks in the tile itself, from what's logged, so it waits there until
    /// she answers.
    private func logThing(_ t: Tracker, _ v: Double) {
        session.perform { $0.logThing(t, amount: v, on: today).undo }
    }

    private var addTile: some View {
        Button { library = true } label: {
            VStack(spacing: 4) {
                Text("+").font(.system(size: 22)).foregroundStyle(MiraTheme.accent)
                Text("Add a tracker").font(MiraTheme.Fonts.serifItalic(15)).foregroundStyle(MiraTheme.sub)
            }
            .frame(maxWidth: .infinity, minHeight: 104)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Add a tracker")
    }
}

// MARK: - Tile pieces

/// The tile: white card, 18 pt corners, a hairline, 14 pt padding, at least 104 pt tall.
/// The one way a tile or sheet says where a value comes from, in three states: connected
/// ("From Apple Health"), connected with nothing yet ("Nothing in Apple Health yet today"), and
/// off, a button that opens Settings › Connections. Once connected there is no Connect button.
struct SourceNote: View {
    let source: ReadOnlySource
    /// Nothing read yet today: say so plainly.
    var empty = false
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.openPlace) private var openPlace

    private var on: Bool {
        switch source {
        case .health: connections?.healthConnected == true
        case .calendar: connections?.calendar.hasAccess == true
        }
    }

    var body: some View {
        if on {
            Text(empty ? (source == .health ? "Nothing in Apple Health yet today" : "None yet") : source.note).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).lineLimit(1)
        } else {
            Button {
                session.settingsPage = "connections"
                openPlace(.settings)
            } label: {
                Text(source == .health ? "Connect Apple Health" : "Connect your calendar")
                    .font(MiraTheme.Fonts.inter(11.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                    .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, -12)
            .accessibilityHint("Opens Settings, Connections")
        }
    }
}

struct TrackerShell<Content: View>: View {
    var stacked = false
    @ViewBuilder let content: Content
    var body: some View {
        Group {
            if stacked { VStack(alignment: .leading, spacing: 2) { content } } else { HStack { content; Spacer(minLength: 0) } }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.line))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct TileKicker: View {
    let text: String
    let color: Color
    init(_ text: String, color: Color) { self.text = text; self.color = color }
    var body: some View { Text(text.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.2).foregroundStyle(color) }
}

struct BigValue: View {
    let value: String
    var small = ""
    var size: CGFloat = 24
    init(_ value: String, small: String = "", size: CGFloat = 24) { self.value = value; self.small = small; self.size = size }
    var body: some View {
        (Text(value).font(MiraTheme.Fonts.serif(size)).foregroundStyle(MiraTheme.ink)
         + Text(small).font(MiraTheme.Fonts.inter(11).weight(.medium)).foregroundStyle(MiraTheme.faint))
            .monospacedDigit().lineLimit(1).contentTransition(.numericText())
    }
}

struct TileButton: View {
    let label: String
    let color: Color
    let action: () -> Void
    @State private var taps = 0
    init(_ label: String, color: Color, action: @escaping () -> Void) { self.label = label; self.color = color; self.action = action }
    var body: some View {
        Button { taps += 1; withAnimation(MiraTheme.Motion.spring) { action() } } label: {
            Text(label).font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).frame(height: 26).background(color, in: Capsule())
        }
        .buttonStyle(PressScale())
        .padding(.top, 3)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

/// A glass that fills; two waves roll across the top and a few bubbles rise.
struct WaterGlass: View {
    let level: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let glass = "M18 12 L102 12 L91 150 Q90 160 80 160 L40 160 Q30 160 29 150 Z"
    var body: some View {
        let box = CGRect(x: 0, y: 0, width: 120, height: 170)
        GeometryReader { g in
            let s = g.size.height / 170
            ZStack(alignment: .topLeading) {
                SVGPath(Self.glass, viewBox: box).fill(Color(red: 244 / 255, green: 248 / 255, blue: 254 / 255).opacity(0.9))
                TimelineView(.animation(paused: reduceMotion || MiraTheme.Motion.still)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    let top = (14 + (1 - level) * 146) * s
                    ZStack(alignment: .topLeading) {
                        Wave(amp: 6, phase: -(t.truncatingRemainder(dividingBy: 3.6) / 3.6) * 60)
                            .fill(Color(miraHex: "#B9D7F7").opacity(0.55)).offset(y: top - 2 * s)
                        Wave(amp: 7, phase: (t.truncatingRemainder(dividingBy: 2.4) / 2.4) * 60)
                            .fill(Color(miraHex: "#7DB0EA")).offset(y: top)
                        Bubble(t: t, index: 0, scale: s, top: top)
                        Bubble(t: t, index: 1, scale: s, top: top)
                    }
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1), value: level)
                }
                .mask(SVGPath(Self.glass, viewBox: box))
                SVGPath(Self.glass, viewBox: box).stroke(Color(miraHex: "#9DB8DC"), lineWidth: 2.4 * s)
                SVGPath("M28 24 L36 140", viewBox: box).stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 4 * s, lineCap: .round))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Glass of water, \(Int((level * 100).rounded())) percent full")
    }

    private struct Bubble: View {
        let t: Double
        let index: Int
        let scale: CGFloat
        let top: CGFloat
        var body: some View {
            let p = CGFloat((t + Double(index) * 1.2).truncatingRemainder(dividingBy: 3) / 3)
            let r: CGFloat = index == 0 ? 5 : 4
            let x: CGFloat = index == 0 ? 48 : 70
            let y0: CGFloat = index == 0 ? 120 : 130
            let y = Swift.max(top + 6 * scale, (y0 - p * 80) * scale)
            return Circle().fill(Color.white.opacity(Double(0.8 * (1 - p))))
                .frame(width: r * scale, height: r * scale)
                .position(x: x * scale, y: y)
        }
    }

    private struct Wave: Shape {
        let amp: Double
        let phase: Double
        func path(in r: CGRect) -> Path {
            let s = r.height > 0 ? r.width / 120 : 1
            var p = Path()
            let x0 = (-60 + phase) * s
            p.move(to: CGPoint(x: x0, y: amp * s * 0.6))
            var x = x0
            var up = true
            while x < r.width + 60 * s {
                p.addQuadCurve(to: CGPoint(x: x + 30 * s, y: amp * s * 0.6), control: CGPoint(x: x + 15 * s, y: (up ? -amp * 0.6 : amp * 1.6) * s))
                x += 30 * s
                up.toggle()
            }
            p.addLine(to: CGPoint(x: x, y: 200 * s))
            p.addLine(to: CGPoint(x: x0, y: 200 * s))
            p.closeSubpath()
            return p
        }
    }
}

/// The steps path: a pink road that fills as you walk, a flag at the goal, and a walker who bobs.
struct StepsPath: View {
    let progress: Double
    @State private var bob = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let road = "M20 160 C 80 160, 70 100, 140 105 S 230 150, 270 100 S 330 30, 380 40"
    var body: some View {
        GeometryReader { g in
            let box = CGRect(x: -6, y: -6, width: 416, height: 200)
            // Keep the path's aspect: fit 416 × 200 into the frame's height, stretched across the width.
            let sx = g.size.width / 416, sy = g.size.height / 200
            let road = SVGPath(Self.road, viewBox: box)
            let full = road.path(in: CGRect(origin: .zero, size: g.size))
            let p = max(0.001, min(1, progress))
            let at = full.trimmedPath(from: 0, to: p).currentPoint ?? CGPoint(x: 26 * sx, y: 166 * sy)
            ZStack(alignment: .topLeading) {
                road.stroke(Color(miraHex: "#F3D7E2"), style: StrokeStyle(lineWidth: 11 * sy, lineCap: .round))
                road.trim(from: 0, to: progress).stroke(Color(miraHex: "#E06A9B"), style: StrokeStyle(lineWidth: 5 * sy, lineCap: .round))
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2), value: progress)
                SVGPath("M380 40 V6", viewBox: box).stroke(Color(miraHex: "#B8476F"), style: StrokeStyle(lineWidth: 3 * sy, lineCap: .round))
                SVGPath("M380 6 L404 14 L380 22Z", viewBox: box).fill(Color(miraHex: progress >= 1 ? "#E06A9B" : "#F7D3E0"))
                ZStack {
                    Circle().fill(.white).frame(width: 38 * sy, height: 38 * sy)
                        .shadow(color: Color(miraHex: "#E06A9B").opacity(0.45), radius: 4, y: 3)
                    Ellipse().fill(Color(miraHex: "#E06A9B")).frame(width: 7.2 * sy, height: 10.8 * sy).offset(x: -4.5 * sy, y: -5 * sy)
                    Ellipse().fill(Color(miraHex: "#E06A9B")).frame(width: 7.2 * sy, height: 10.8 * sy).offset(x: 4.5 * sy, y: 4 * sy)
                }
                .offset(y: bob ? -2 : 0)
                .position(at)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2), value: progress)
            }
        }
        .onAppear {
            guard !reduceMotion, !MiraTheme.Motion.still else { return }
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true)) { bob = true }
        }
        .accessibilityHidden(true)
    }
}

/// Sleep score: a lilac ring with three twinkling stars.
struct SleepRing: View {
    let score: Int?
    @State private var twinkle = false
    var body: some View {
        GeometryReader { g in
            let s = g.size.width / 170
            ZStack {
                Circle().stroke(Color(miraHex: "#E2DBF6"), lineWidth: 11 * s).padding(13 * s)
                Circle().trim(from: 0, to: Double(score ?? 0) / 100)
                    .stroke(Color(miraHex: "#8776C9"), style: StrokeStyle(lineWidth: 11 * s, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(13 * s)
                ForEach([(38.0, 34.0, 2.6, 0.0), (134, 38, 2, 0.8), (142, 130, 2.6, 1.6)], id: \.0) { x, y, r, d in
                    Circle().fill(Color(miraHex: "#8776C9")).frame(width: r * 2 * s, height: r * 2 * s)
                        .opacity(twinkle ? 1 : 0.25)
                        .animation(MiraTheme.Motion.still ? nil : .easeInOut(duration: 1.3).repeatForever(autoreverses: true).delay(d), value: twinkle)
                        .position(x: x * s, y: y * s)
                }
                VStack(spacing: 0) {
                    Text(score.map(String.init) ?? "—").font(MiraTheme.Fonts.serif(19)).foregroundStyle(Color(miraHex: "#2E2A4A"))
                    Text("sleep score").font(MiraTheme.Fonts.inter(8.5)).foregroundStyle(Color(miraHex: "#6B6488"))
                }
            }
        }
        .onAppear { twinkle = true }
        .accessibilityElement()
        .accessibilityLabel(score.map { "Sleep score \($0)" } ?? "No sleep yet")
    }
}

/// The mindful orb breathes in and out over four seconds.
struct MindfulOrb: View {
    let full: Bool
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Circle()
            .fill(RadialGradient(stops: [.init(color: .white, location: 0), .init(color: Color(miraHex: "#9ED3DB"), location: 0.6),
                                         .init(color: Color(miraHex: "#9ED3DB").opacity(0.2), location: 1)],
                                 center: UnitPoint(x: 0.4, y: 0.35), startRadius: 0, endRadius: 30))
            .overlay { if full { Circle().strokeBorder(Color(miraHex: "#4C9E90").opacity(0.25), lineWidth: 4).padding(-4) } }
            .scaleEffect(breathe ? 1.07 : 1)
            .onAppear {
                guard !reduceMotion, !MiraTheme.Motion.still else { return }
                withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { breathe = true }
            }
            .accessibilityHidden(true)
    }
}

/// "How are you feeling?": the fifteen faces, five to a row.
struct MoodSheet: View {
    let tracker: Tracker
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let current = Mood.forLabel(tracker.latest(on: today)?.label)?.id
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader("How are you feeling?")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 8) {
                ForEach(Mood.all) { m in
                    Button {
                        let u = session.performQuietly { $0.log(tracker, on: today, value: m.score, label: m.id) }
                        session.show(Undo("Mood logged · \(m.label)", revert: u.revert))
                        dismiss()
                    } label: {
                        VStack(spacing: 4) {
                            MoodFace(m, size: Device.isPad || Device.isMac ? 58 : 52, floats: false)
                            Text(m.label).font(MiraTheme.Fonts.inter(12).weight(m.id == current ? .semibold : .regular))
                                .foregroundStyle(m.id == current ? MiraTheme.accentInk : MiraTheme.sub)
                        }
                        .padding(.vertical, 6).padding(.horizontal, 2)
                        .frame(maxWidth: .infinity)
                        .background(m.id == current ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(MoodPress())
                    .accessibilityAddTraits(m.id == current ? .isSelected : [])
                }
            }
            .padding(.top, 18)
        }
        .sensoryFeedback(.selection, trigger: tracker.latest(on: today)?.label)
        .miraSheet(.medium)
    }

    private struct MoodPress: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 1.08 : 1)
                .rotationEffect(.degrees(configuration.isPressed ? -4 : 0))
                .animation(MiraTheme.Motion.pop, value: configuration.isPressed)
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
