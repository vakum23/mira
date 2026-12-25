import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraServices

/// Plan my day (Design/feedback/smarter-mira.md): shows only when today holds more than fits,
/// with the three to do first and what could go to a lighter day this week. Nothing moves
/// until she taps Move them, and one Undo puts it all back. Quiet proactivity never shows it;
/// "Not now" hides it for the day.
struct PlanMyDayCard: View {
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @AppStorage("MiraPlanDismissed") private var dismissedISO = ""
    /// The day she moved things with it, and what it said: the card folds to one line she can
    /// open again for the rest of the day (UX recheck W4: after moving it vanished for good).
    @AppStorage("MiraPlanDoneISO") private var doneISO = ""
    @AppStorage("MiraPlanDoneWords") private var doneWords = ""
    /// The move's row in What Mira did: once it's undone, the plan opens again (UX recheck W4).
    @AppStorage("MiraPlanDoneID") private var doneID = ""

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        if today == session.today, session.preferences.proactivity != .quiet, dismissedISO != today.iso {
            if PlanMyDay.folded(doneISO: doneISO, doneID: doneID, today: today, session) {
                Card(warm: true) {
                    TitleRow {
                        Text("Plan my day").font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                    } meta: {
                        Text(doneWords).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).lineLimit(2)
                    } trailing: {
                        // Back for the rest of the day while there's still more than fits.
                        if PlanMyDay.plan(session, connections) != nil {
                            Button("Plan again") { withAnimation(MiraTheme.Motion.ease) { doneISO = "" } }
                                .buttonStyle(MiraButtonStyle(kind: .link, small: true)).fixedSize()
                        } else {
                            Text("Today fits now.").font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).fixedSize()
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("Plan my day")
            } else if let plan = PlanMyDay.plan(session, connections) {
                let timed = session.queries.items(on: today).filter { $0.kind == .task && !$0.isDone && $0.startMinute != nil }.count
                Card(warm: true) {
                    PlanMyDayContent(plan: plan, today: today, timed: timed, move: { choices in
                        let id = PlanMyDay.accept(plan, choices, session)
                        withAnimation(MiraTheme.Motion.ease) {
                            doneID = id.uuidString
                            doneWords = PlanChoices.done(plan.moves, choices)
                            doneISO = today.iso
                        }
                    }, notNow: {
                        withAnimation(MiraTheme.Motion.ease) { dismissedISO = today.iso }
                        session.show(Undo("Plan my day hidden for today") { dismissedISO = "" })
                    })
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("Plan my day")
            }
        }
    }
}

/// The plan Today's card and Ask share, and what saying yes to it does.
@MainActor
enum PlanMyDay {
    /// The card stays folded to its one line on the day she moved things, until that move is undone.
    static func folded(doneISO: String, doneID: String, today: LocalDay, _ session: MiraSession) -> Bool {
        doneISO == today.iso && !(UUID(uuidString: doneID).map(session.isUndone) ?? false)
    }

    static func plan(_ session: MiraSession, _ connections: Connections?) -> DayPlanner.Plan? {
        session.queries.planMyDay(on: session.today, now: session.minuteNow(), awake: session.preferences.awake,
                                  events: calendarEvents(connections, session.today), weekStart: session.weekStart)
    }

    /// Moves what she agreed to, with its Undo in the toast and in What Mira did. Returns its row there.
    @discardableResult
    static func accept(_ plan: DayPlanner.Plan, _ choices: [UUID: PlanChoice] = [:], _ session: MiraSession) -> UUID {
        session.performFromAsk(why: "You said yes to Plan my day") { $0.apply(plan.moves, choices: choices) }
    }
}

/// What the Plan my day card says, on Today and in Ask: the three to do first, what could move
/// and where, then Move them or Not now.
struct PlanMyDayContent: View {
    let plan: DayPlanner.Plan
    let today: LocalDay
    /// Open tasks with a set time, to say how the day's count adds up (UX recheck P1).
    var timed = 0
    /// Moves what she chose: each row to its day, kept, or deleted. Every row is in it.
    let move: ([UUID: PlanChoice]) -> Void
    let notNow: () -> Void
    @Environment(MiraSession.self) private var session
    /// Her Claude key's one-line lead, when it's on; every number in it is Mira's own.
    @State private var lead: String?
    /// Her choice per row; a row she leaves alone goes where Mira planned (UX review W4).
    @State private var choices: [UUID: PlanChoice] = [:]
    @State private var picking: PickDay?
    /// The day Mira first offered each row: a tick elsewhere re-plans, but a date she's read
    /// stays put (UX recheck N12).
    @State private var offered: [UUID: LocalDay] = [:]
    /// The task a name in "Do these first" opened.
    @State private var editing: EditorTarget?

    struct PickDay: Identifiable { let id: UUID; let title: String; var day: LocalDay? }

    private func planned(_ m: DayPlanner.Move) -> LocalDay { offered[m.id] ?? m.to }
    private func choice(_ m: DayPlanner.Move) -> PlanChoice { choices[m.id] ?? .move(planned(m)) }
    /// Her choices for every row, untouched ones at the day first offered.
    private var allChoices: [UUID: PlanChoice] {
        Dictionary(plan.moves.map { ($0.id, choice($0)) }, uniquingKeysWith: { a, _ in a })
    }

    private func moveRow(_ m: DayPlanner.Move) -> some View {
        let c = choice(m)
        // The title keeps the row; the choice goes under it when both don't fit whole.
        return TitleRow(spacing: 6) {
            Text(m.title).font(MiraTheme.Fonts.serif(15))
                .foregroundStyle(c == .keep || c == .delete ? MiraTheme.sub : MiraTheme.ink)
                .strikethrough(c == .delete, color: MiraTheme.sub)
                .lineLimit(3)
        } trailing: {
            MiraMenu {
                Button("Keep it today") { set(m, .keep) }
                Button("Move to \(Labels.day(planned(m), today: today))") { set(m, .move(planned(m))) }
                Button("Pick a day…") { picking = PickDay(id: m.id, title: m.title, day: { if case .move(let d) = c { d } else { planned(m) } }()) }
                // Said in the menu what it does (UX recheck W4).
                Button(role: .destructive) { set(m, .delete) } label: {
                    Text("Delete")
                    Text("It goes to Trash")
                }
            } label: {
                HStack(spacing: 4) {
                    Text(label(c)).font(MiraTheme.Fonts.inter(12).weight(.semibold))
                    LineIcon(.chev, size: 10)
                }
                .foregroundStyle(c == .keep ? MiraTheme.sub : MiraTheme.accentInk)
                .padding(.horizontal, 8).frame(minHeight: 30)
                .background(MiraTheme.paper2, in: Capsule())
                // Never wider than the card: at the largest text a fixed width ran off the screen.
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(m.title): \(label(c))")
            .accessibilityHint("Choose to keep it today, move it, or delete it")
        }
    }

    /// One of "Do these first": box, then the name, which opens the task.
    @ViewBuilder
    private func firstRow(_ t: DayPlanner.Task) -> some View {
        let entry = session.queries.entry(id: t.id.uuidString)
        // The box level with the name's first line: by the baseline it sat above its words, a
        // box having no text to line up (build 14 review).
        HStack(alignment: .top, spacing: 10) {
            if let entry {
                Check(isDone: session.queries.isDone(entry, on: today), size: Self.firstBox, label: t.title) {
                    session.tick(entry, on: today, leaves: true)
                }
                .frame(height: Self.firstLine)
                .padding(.top, (HitSize.full - Self.firstLine) / 2)
            }
            Button { if let entry { editing = EditorTarget(mode: .edit(entry, day: today)) } } label: {
                Text(t.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, (HitSize.full - Self.firstLine) / 2)
                    .frame(maxWidth: .infinity, minHeight: HitSize.full, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(entry == nil)
            .accessibilityHint("Opens the task")
        }
    }

    /// The box on "Do these first", the size of Today's list's.
    static let firstBox: CGFloat = 20
    /// The name's first line, which the box sits level with.
    static let firstLine: CGFloat = 20

    private func label(_ c: PlanChoice) -> String {
        switch c {
        case .keep: "stays today"
        case .move(let d): "→ \(Labels.day(d, today: today))"
        case .delete: "delete"
        }
    }

    private func set(_ m: DayPlanner.Move, _ c: PlanChoice) {
        withAnimation(MiraTheme.Motion.ease) { choices[m.id] = c }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 10) {
                Text("Plan my day").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                Text(DayCountWords.plan(open: plan.open, timed: timed) + " · room for about \(plan.room)")
                    .font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
            }
            if let lead {
                Text(lead).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Kicker("Do these first")
                // Tasks, so each has its square box to tick, and its name opens it (build 14, 5.89).
                ForEach(plan.keep, id: \.id) { t in firstRow(t) }
            }
            VStack(alignment: .leading, spacing: 4) {
                Kicker("Could move")
                let list = FullDay.split(plan.moves, limit: 4)
                ForEach(list.first, id: \.id, content: moveRow)
                if !list.rest.isEmpty {
                    // Folded every time it opens, with its count: a plan is new each day (UX final recheck F7).
                    FoldSection("More that could move", id: "today.plan.moves", count: list.rest.count, remembers: false) {
                        VStack(alignment: .leading, spacing: 4) { ForEach(list.rest, id: \.id, content: moveRow) }
                    }
                }
            }
            // Wraps at the largest text sizes: side by side, the two buttons pushed the whole Today
            // column past the screen's right edge (build 14 iPhone UI run).
            FlowLayout(spacing: 10) {
                // Says what a tap does: "Move 30 · delete 1" (UX recheck W4: "Do these 31").
                let all = allChoices
                Button { move(all) } label: { Text(PlanChoices.button(plan.moves, all)).hitArea() }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    .disabled(PlanChoices.changes(plan.moves, all) == 0)
                Button(action: notNow) { Text("Hide for today").hitArea() }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
        .onChange(of: plan.moves.map(\.id), initial: true) { _, _ in
            for m in plan.moves where offered[m.id] == nil { offered[m.id] = m.to }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(item: $picking) { p in
            PlanDaySheet(title: p.title, day: p.day, today: today, weekStart: session.weekStart) { d in
                if let d { withAnimation(MiraTheme.Motion.ease) { choices[p.id] = .move(d) } }
            }
        }
        .task(id: "\(plan.open)|\(plan.room)|\(plan.keep.map(\.title))") {
            lead = await CloudSentence.planMyDay(open: plan.open, room: plan.room, first: plan.keep.map(\.title), cloud: session.cloud)
        }
    }
}

/// Picks one row's day with the shared day picker; Move and Cancel always in sight.
private struct PlanDaySheet: View {
    let title: String
    @State var day: LocalDay?
    let today: LocalDay
    let weekStart: Weekday
    let done: (LocalDay?) -> Void
    @Environment(\.dismiss) private var dismiss

    init(title: String, day: LocalDay?, today: LocalDay, weekStart: Weekday, done: @escaping (LocalDay?) -> Void) {
        self.title = title
        self._day = State(initialValue: day)
        self.today = today
        self.weekStart = weekStart
        self.done = done
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader("Move \(title)")
            ScrollView { DayPicker(day: $day, today: today, noneLabel: nil, weekStart: weekStart, startsOpen: true) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                Button("Move") { done(day); dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark)).disabled(day == nil)
            }
        }
        .miraSheet(.medium)
    }
}
