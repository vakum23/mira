import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - The trackers sheet

/// Trackers (prototype `tracker-library`): the ones on Today in order, each to edit, move or
/// delete; a new tracker of any kind; then Put back: the ones she deleted, then the built-ins.
struct TrackerLibrarySheet: View {
    @Environment(MiraSession.self) private var session
    /// What to open once this list has closed: a new tracker or one to edit. Sheets are never
    /// stacked (Dec 19: the new-tracker sheet on top of this one froze an iPad Air, the two
    /// sheets sizing each other without end).
    var then: (TrackerDraftTarget) -> Void
    @Environment(\.dismiss) private var dismiss

    static let builtIns: [(TrackerKind, String, String)] = [
        (.mood, "Mood", "A face for how the day feels"), (.water, "Water", "Glasses through the day"),
        (.steps, "Steps", "From Apple Health, or by hand"), (.sleep, "Sleep", "Last night, from Apple Health"),
        (.mindful, "Mindful", "Minutes of quiet"), (.countdown, "Countdown", "Days until something"),
    ]

    var body: some View {
        let _ = session.revision
        let on = session.queries.trackers().filter { $0.placement == .today }
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader("Trackers") { Text("Yours, in the order they sit on Today.") }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(on.enumerated()), id: \.element.id) { i, t in
                        row(t, index: i, all: on)
                            .reorderable("mira.tracker:", id: t.id.uuidString,
                                         moves: listMoves(session, on, t) { $0.moveTracker($1, in: $2, before: $3) }) { id in
                                listDrop(session, on, id: id, idOf: { $0.id }, before: t) { $0.moveTracker($1, in: $2, before: $3) }
                            }
                    }
                    Button { then(.new); dismiss() } label: {
                        HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New tracker") }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    .padding(.top, 14)
                    // Put back (spec 1.8): the real ones she deleted first, with their history,
                    // by name and when last used; then the built-ins she never had.
                    let removed = session.queries.removedTrackers()
                    let missing = Self.builtIns.filter { b in !on.contains { $0.kind == b.0 } && !removed.contains { $0.kind == b.0 } }
                    if !removed.isEmpty || !missing.isEmpty {
                        FieldLabel("Put back").padding(.top, 18)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(removed) { t in putBackRow(t) }
                        }
                        if !missing.isEmpty {
                            FlowLayout(spacing: 6) {
                                ForEach(missing, id: \.0) { kind, name, _ in
                                    ChipButton("+ \(name)") { session.perform { $0.addTracker(kind).1 } }
                                }
                            }
                            .padding(.top, 6)
                        }
                    }
                }
                .padding(.top, 12)
            }
        }
        .miraSheet(.medium)
    }

    private func row(_ t: Tracker, index: Int, all: [Tracker]) -> some View {
        // Four buttons take ~180 points: the name keeps the row, the buttons go under it when tight.
        VStack(alignment: .leading, spacing: 2) {
        TitleRow {
            Text(t.name.capitalizedFirst).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
        } trailing: {
            iconButton(.chevR, label: "Move up", rotate: -90, disabled: index == 0) { move(all, index, -1) }
            iconButton(.chevR, label: "Move down", rotate: 90, disabled: index == all.count - 1) { move(all, index, 1) }
            iconButton(.pencil, label: "Edit \(t.name)") { then(.edit(t)); dismiss() }
        }
        Text(TrackerDescribe.line(t, session: session)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(2)
        // A word, not an ✕ (spec 1.8): it goes to Trash, with its history, and comes back under Put back.
        Button("Delete tracker") { session.perform { $0.remove(t) } }
            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            .accessibilityLabel("Delete \(t.name)")
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }

    /// One deleted tracker to bring back: its name, when it was last used, and Put back.
    private func putBackRow(_ t: Tracker) -> some View {
        TitleRow {
            VStack(alignment: .leading, spacing: 2) {
                Text(t.name.capitalizedFirst).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                if let last = session.queries.lastUsed(t) {
                    Text("last used \(Labels.dayInSentence(last, today: session.today))").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                }
            }
        } trailing: {
            Button("Put back") { session.perform { $0.restore(.tracker(t)) } }
                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                .accessibilityLabel("Put back \(t.name)")
        }
        .padding(.vertical, 8)
    }

    private func iconButton(_ icon: MiraIcon, label: String, rotate: Double = 0, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LineIcon(icon, size: 14).rotationEffect(.degrees(rotate))
                .foregroundStyle(disabled ? MiraTheme.line : MiraTheme.sub)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    /// Up or down one place, through the shared reorder (one Undo per move).
    private func move(_ all: [Tracker], _ i: Int, _ by: Int) {
        let n = Commands.neighbour(all, of: all[i], by: by)
        guard n.ok else { return }
        withAnimation(MiraTheme.Motion.spring) { session.perform { $0.moveTracker(all[i], in: all, before: n.before) } }
    }
}

enum TrackerDraftTarget: Identifiable {
    case new
    case edit(Tracker)
    var id: String {
        switch self {
        case .new: "new"
        case .edit(let t): t.id.uuidString
        }
    }
}

/// One plain line about a tracker: "Daily check · faces", "Days until Mar 1".
enum TrackerDescribe {
    @MainActor
    static func line(_ t: Tracker, session: MiraSession) -> String {
        let c = t.config
        switch c.resolvedMode {
        case .check:
            switch c.check ?? .yesNo {
            case .faces: return "Daily check · faces"
            case .scale: return "Daily check · 1 to 5"
            case .yesNo: return "Daily check · yes or no"
            case .count: return "Daily check · \(t.goal.map { "\(Int($0)) " } ?? "")\(t.unit ?? "a count")"
            case .health: return "From Apple Health · \(HealthMetric(config: c, kind: t.kind)?.label.lowercased() ?? "")"
            }
        case .number:
            switch c.resolvedFrom {
            case .calendar: return "Events called “\(c.phrase ?? "")” \(c.resolvedPeriod.label)"
            case .health: return "From Apple Health · \(HealthMetric(config: c, kind: t.kind)?.label.lowercased() ?? "")"
            case .typed:
                switch c.number ?? .total {
                case .goal: return "Toward \(t.goal.map { Labels.number($0) } ?? "a goal")\(t.unit.map { " \($0)" } ?? "")"
                case .total: return "A running total\(t.unit.map { " of \($0)" } ?? "")"
                case .since: return "Days since \(c.day.map { Labels.day($0, today: session.today) } ?? "a day")"
                case .until: return "Days until \(c.day.map { Labels.day($0, today: session.today) } ?? "a day")"
                }
            }
        case .thing:
            let thing = session.queries.thing(of: t)
            return [thing?.title ?? "Nothing yet", ThingUnit.of(c.itemType ?? thing?.type ?? .other).unit].compactMap { $0 }.joined(separator: " · ")
        case .words:
            return "“\(c.words ?? "")”"
        case .place:
            return [c.place, c.day.map { "until \(Labels.day($0, today: session.today))" }].compactMap { $0 }.joined(separator: " · ")
        }
    }
}

// MARK: - New and edit tracker

/// Edit a tracker: its name, what kind (a daily check, a number, or a thing), then how it's
/// answered or where its number comes from. New trackers go through TrackerFlowSheet.
struct TrackerBuilderSheet: View {
    let tracker: Tracker
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var config = TrackerConfig(mode: nil)
    @State private var unit = ""
    @State private var goal = ""
    @State private var day: LocalDay?
    @State private var thing: ThingPick?
    @State private var healthHas: [HealthMetric]?
    @State private var failed: String?
    @State private var started = false
    /// A thing's tile and goal, kept here until Save (Cancel changes nothing).
    @State private var setup = ThingSetupDraft()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit tracker").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                PlainField(placeholder: "Name it: energy, date nights, saving for Japan…", text: $name, failed: failed == "name")
                    .onChange(of: name) { _, n in guessKind(n) }
                if tracker.kind == .custom || tracker.mode == .thing {
                    FieldLabel("What kind?")
                    VStack(spacing: 8) {
                        kindRow(.check, "A daily check", "Faces, 1 to 5, yes or no, a count, or Apple Health")
                        kindRow(.number, "A number", "A goal, a running total, days since or until, or a count of events")
                        kindRow(.thing, "A thing", "A book, show, film or game you're on")
                        kindRow(.words, "A few words", "A mantra, an intention, a question")
                        kindRow(.place, "A place", "Where you are, or where you’re headed")
                    }
                }
                if config.mode != nil { options.transition(.opacity) }
                if let failed, failed != "name" {
                    Text(failed).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger)
                }
                HStack(spacing: 10) {
                    Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark))
                        .disabled(config.mode == nil)
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                    Spacer()
                }
                .padding(.top, 6)
            }
            .animation(MiraTheme.Motion.ease, value: config.mode)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear(perform: load)
    }

    // MARK: Kind

    private func kindRow(_ mode: TrackerMode, _ title: String, _ about: String) -> some View {
        let on = config.mode == mode
        return Button {
            config.mode = mode
            if mode == .check && config.check == nil { config.check = .yesNo }
            if mode == .number && config.number == nil { config.number = .total }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    Text(about).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                }
                Spacer()
                Check(isDone: on, size: 20) {}.allowsHitTesting(false)
            }
            .padding(12)
            .background(on ? MiraTheme.accentSoft : MiraTheme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(on ? MiraTheme.accent.opacity(0.5) : MiraTheme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private var options: some View {
        switch config.mode ?? .check {
        case .check: checkOptions
        case .number: numberOptions
        case .thing:
            ThingChooser(pick: $thing, type: tracker.config.itemType ?? config.itemType)
            ThingSetupFields(setup: $setup, unit: ThingUnit.of(thing?.type ?? tracker.config.itemType ?? .book).unit)
        case .words:
            PlainField(placeholder: "The words: one breath at a time", text: Binding(get: { config.words ?? "" }, set: { config.words = $0 }))
        case .place:
            PlainField(placeholder: "The place: Lisbon", text: Binding(get: { config.place ?? "" }, set: { config.place = $0 }))
            FieldLabel("Until (optional)")
            DayPicker(day: $day, today: session.today, noneLabel: "None", weekStart: session.weekStart)
        }
    }

    // MARK: Daily check

    // Editing uses the making flow's words and order (build 13, spec 2.10): Answer with Faces,
    // 1 to 5, Yes or no, A count; then What it counts (Days until, Days since, A total) and, for
    // a total, Where it comes from (I add it, Apple Health, Count in my calendar).

    @ViewBuilder
    private var checkOptions: some View {
        FieldLabel("Answer with")
        FlowLayout(spacing: 6) {
            // Apple Health as an answer isn't offered when making one; an old tracker set that way keeps it.
            let styles: [(CheckStyle, String)] = [(.faces, "Faces"), (.scale, "1 to 5"), (.yesNo, "Yes or no"), (.count, "A count")]
                + (tracker.config.check == .health ? [(.health, "Apple Health")] : [])
            ForEach(styles, id: \.0) { s, label in
                ChipButton(label, isOn: config.check == s) { config.check = s }
            }
        }
        switch config.check ?? .yesNo {
        case .scale:
            HStack(alignment: .top, spacing: 8) {
                LabeledField("1 means") { PlainField(placeholder: "Low", text: Binding(get: { config.scaleLow ?? "" }, set: { config.scaleLow = $0.isEmpty ? nil : $0 })) }
                LabeledField("5 means") { PlainField(placeholder: "High", text: Binding(get: { config.scaleHigh ?? "" }, set: { config.scaleHigh = $0.isEmpty ? nil : $0 })) }
            }
        case .count:
            HStack(alignment: .top, spacing: 8) {
                LabeledField("Daily goal") { NumberField(placeholder: "8", text: $goal) }
                LabeledField("Unit") { PlainField(placeholder: "glasses", text: $unit).lowercaseInput() }
            }
        case .health:
            healthList
        case .faces, .yesNo:
            EmptyView()
        }
    }

    // MARK: Number

    /// "A total" covers a running total and one with a goal: a goal typed makes it progress to that goal.
    private var isTotal: Bool { [NumberKind.goal, .total].contains(config.number ?? .total) }

    @ViewBuilder
    private var numberOptions: some View {
        FieldLabel("What it counts")
        FlowLayout(spacing: 6) {
            ChipButton("Days until", isOn: config.number == .until) { config.number = .until; config.from = .typed }
            ChipButton("Days since", isOn: config.number == .since) { config.number = .since; config.from = .typed }
            ChipButton("A total", isOn: isTotal) { if !isTotal { config.number = .total } }
        }
        if !isTotal {
            FieldLabel(config.number == .until ? "What date?" : "Since when?")
            DayPicker(day: $day, today: session.today, noneLabel: nil, weekStart: session.weekStart)
        } else {
            FieldLabel("Where it comes from")
            FlowLayout(spacing: 6) {
                ChipButton("I add it", isOn: config.resolvedFrom == .typed) { config.from = .typed }
                ChipButton("Apple Health", isOn: config.from == .health) { config.from = .health }
                ChipButton("Count in my calendar", isOn: config.from == .calendar) { config.from = .calendar }
            }
            switch config.resolvedFrom {
            case .typed:
                HStack(alignment: .top, spacing: 8) {
                    LabeledField("Goal (optional)") { NumberField(placeholder: "20", text: $goal) }
                    LabeledField("Unit") { PlainField(placeholder: "$, km, books", text: $unit).lowercaseInput() }
                }
                LabeledField("Starting at (optional)") {
                    NumberField(placeholder: "0", text: Binding(get: { config.start.map(Labels.number) ?? "" }, set: { config.start = Double($0) }))
                }
            case .health:
                healthList
            case .calendar:
                LabeledField("Events called") {
                    PlainField(placeholder: "date night", text: Binding(get: { config.phrase ?? "" }, set: { config.phrase = $0 }),
                               failed: failed == "phrase")
                }
                FlowLayout(spacing: 6) {
                    ForEach(CountPeriod.allCases, id: \.self) { p in
                        ChipButton(p.label.capitalizedFirst, isOn: config.resolvedPeriod == p) { config.period = p }
                    }
                }
                if let phrase = config.phrase, !phrase.isEmpty, let cal = connections?.calendar, cal.hasAccess {
                    let n = cal.count(phrase: phrase, period: config.resolvedPeriod, today: session.today, weekStart: session.preferences.weekStart)
                    PencilNote("\(n) so far \(config.resolvedPeriod.label)", size: 17)
                }
            }
        }
    }

    /// What Health actually has for her, to pick from.
    @ViewBuilder
    private var healthList: some View {
        FieldLabel("From Apple Health")
        if let has = healthHas {
            if has.isEmpty {
                Text(connections?.healthConnected == true
                     ? "Health has nothing from the past week yet. Pick one and it fills in as Health records it."
                     : "Mira can't see anything in Health yet. Pick one to fill in later.")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
                SourceNote(source: .health)
            } else {
                Text("Here's what Mira can read from Health. What do you want to track?")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            FlowLayout(spacing: 6) {
                ForEach(has.isEmpty ? HealthMetric.allCases : has, id: \.self) { m in
                    ChipButton(m.label, isOn: config.healthMetric == m.rawValue) {
                        config.healthMetric = m.rawValue
                        if unit.isEmpty { unit = m.shownUnit }
                        if goal.isEmpty, let g = m.suggestedGoalShown { goal = Labels.number(g) }
                        if name.isEmpty { name = m.label.lowercased() }
                    }
                }
            }
        } else {
            Text("Looking in Health…").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                .task {
                    healthHas = await connections?.health.available(before: session.today) ?? []
                    // available() may have just asked for Health: read the answer back, so the
                    // line under it doesn't still say to connect (Dec 19).
                    await connections?.refreshHealth()
                }
        }
    }

    // MARK: Load and save

    private func load() {
        guard !started else { return }
        started = true
        let t = tracker
        setup = ThingSetupDraft(t.config)
        name = t.name
        config = t.config
        unit = t.unit ?? ""
        goal = t.goal.map(Labels.number) ?? ""
        day = t.config.day ?? t.targetDay
        if let item = session.queries.item(of: t) {
            thing = ThingPick(itemID: item.id, title: item.title, creator: item.creator, type: item.itemType)
        }
    }

    /// "Steps", "sleep", "reading": the name suggests the kind, until she picks one.
    private func guessKind(_ n: String) {
        guard config.mode == nil else { return }
        let l = n.lowercased()
        if let m = HealthMetric.allCases.first(where: { l.contains($0.label.lowercased()) }) {
            config.mode = .check; config.check = .health; config.healthMetric = m.rawValue
        } else if SourceMatcher.match(l) != nil, ["reading", "watching", "playing"].contains(where: l.contains) {
            config.mode = .thing
        }
    }

    /// "A total" with a goal is progress to it; without one, a running total. Making and editing
    /// both decide it this way (spec 2.10).
    static func totalKind(goal: Double?) -> NumberKind { (goal ?? 0) > 0 ? .goal : .total }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var c = config
        c.day = (c.number == .since || c.number == .until || c.resolvedMode == .place) ? day : c.day
        if c.resolvedMode == .number && c.from == .calendar && (c.phrase ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
            failed = "phrase"; return
        }
        if (c.number == .since || c.number == .until) && c.resolvedMode == .number && c.resolvedFrom == .typed && day == nil {
            failed = "Pick the day"; return
        }
        let g = Double(goal.replacingOccurrences(of: ",", with: ""))
        let u = unit.trimmingCharacters(in: .whitespaces).isEmpty ? nil : unit.trimmingCharacters(in: .whitespaces)
        // A total she adds to shows progress when it has a goal, and runs on when it hasn't.
        if c.resolvedMode == .number, c.resolvedFrom == .typed, [NumberKind.goal, .total].contains(c.number ?? .total) {
            c.number = Self.totalKind(goal: g)
        }
        do {
            if c.resolvedMode == .thing {
                guard let thing else { failed = "Pick what you're tracking"; return }
                // A new book (or show) replaces the one on the tile: its title, cover and
                // length, from page 0, filed in its collection (Dec 19: Maame didn't stick).
                // The swap, the name and the tile and goal save together, with one Undo.
                let current = session.queries.item(of: tracker)
                let swapped = thing.itemID.map { $0 != tracker.itemID } ?? (thing.title != (current?.title ?? tracker.config.copy?.title))
                let setup = setup
                try session.perform { c in
                    var parts: [Undo] = []
                    if swapped { parts.append(try c.follow(tracker, thing)) }
                    if !n.isEmpty, n != tracker.name {
                        parts.append(try c.update(tracker, name: n, config: tracker.config, unit: tracker.unit, goal: tracker.goal))
                    }
                    parts.append(c.setUp(tracker, tile: setup.tile, dailyGoal: setup.dailyGoal, finishBy: setup.finishByDay))
                    return Undo.combined("Saved", parts)
                }
            } else {
                guard !n.isEmpty else { failed = "name"; return }
                try session.perform { try $0.update(tracker, name: n, config: c, unit: u, goal: g) }
            }
            dismiss()
        } catch {
            failed = "name"
        }
    }
}

// MARK: - Choosing a thing

/// "Track something from your collection?": her items first; or something new, found in its
/// catalogue (and added to the matching collection quietly when she saves).
struct ThingChooser: View {
    @Binding var pick: ThingPick?
    @Environment(MiraSession.self) private var session
    @State private var fromLibrary = true
    @State private var type: ItemType
    /// The tracker's own kind of thing: only those are offered from her collections.
    private let only: ItemType?

    init(pick: Binding<ThingPick?>, type: ItemType? = nil) {
        self._pick = pick
        self.only = type == .other ? nil : type
        self._type = State(initialValue: type ?? .book)
    }

    @State private var query = ""
    @State private var found: [CatalogueMatch] = []
    @State private var searching = false
    private let catalogues = Catalogues()

    private static let types: [ItemType] = [.book, .show, .film, .anime, .manga, .podcast, .game, .other]

    var body: some View {
        let items = session.queries.trackable(only)
        VStack(alignment: .leading, spacing: 10) {
            if let pick {
                TitleRow {
                    HStack(spacing: 10) {
                        RemoteCover(ref: pick.coverRef ?? pick.itemID.flatMap { session.queries.collectionItem(id: $0)?.coverRef }, title: pick.title, width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pick.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            Text("Logs \(ThingUnit.of(pick.type).prompt)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                } trailing: {
                    Button("Change") { self.pick = nil }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                .padding(10)
                .background(MiraTheme.accentSoft.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
            } else {
                if !items.isEmpty {
                    Text(only.map { "One of your \($0 == .film || $0 == .show ? "shows and films" : $0.plural)?" } ?? "Something you already have?")
                        .font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink)
                    MiraSegment([.init(true, "Mine"), .init(false, "Find a new one")], selection: $fromLibrary, small: true).fixedSize()
                }
                if fromLibrary && !items.isEmpty {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(items) { it in
                                Button {
                                    pick = ThingPick(itemID: it.id, title: it.title, creator: it.creator, type: it.itemType, coverRef: it.coverRef, total: it.total)
                                } label: {
                                    HStack(spacing: 10) {
                                        RemoteCover(ref: it.coverRef, title: it.title, width: 28)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(it.title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                            Text(([it.collection?.title].compactMap { $0 } + it.tags.prefix(2)).joined(separator: " · "))
                                                .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 6)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                } else {
                    FlowLayout(spacing: 6) {
                        ForEach(Self.types, id: \.self) { t in
                            ChipButton(t == .other ? "Something else" : t.rawValue.capitalizedFirst, isOn: type == t) { type = t; found = [] }
                        }
                    }
                    let source = SourceMatcher.match(type.plural)?.source
                    HStack(spacing: 8) {
                        PlainField(placeholder: "Its name", text: $query, submit: { Task { await search(source) } })
                            .autocorrectionDisabled()
                        if let source, catalogues.canSearch(source) {
                            Button(searching ? "Looking…" : "Find") { Task { await search(source) } }
                                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        }
                    }
                    Color.clear.frame(height: 0)
                        .task(id: "\(type.rawValue)|\(query)") {
                            try? await Task.sleep(for: .milliseconds(450))
                            guard !Task.isCancelled, query.count >= 2 else { return }
                            await search(source)
                        }
                    ForEach(found.prefix(6)) { m in
                        Button {
                            Task {
                                let full = await catalogues.details(m)
                                pick = ThingPick(full)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                RemoteCover(ref: m.coverRef, title: m.title, width: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(m.title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                    if !m.byline.isEmpty { Text(m.byline).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint) }
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button("Use “\(query)”") { pick = ThingPick(title: query.trimmingCharacters(in: .whitespaces), type: type) }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
            }
        }
    }

    private func search(_ source: CollectionSource?) async {
        guard let source else { return }
        searching = true
        let r = await catalogues.lookUp(query, in: source, type: type)
        found = r.matches
        searching = false
        if r.failed { session.toasts.show(message: Catalogues.unreachable(source)) }
    }
}

/// A number typed in: digits only, in the same field as every other sheet.
struct NumberField: View {
    let placeholder: String
    @Binding var text: String
    /// Red border and a shake, as every field that refuses empty input.
    var failed = false
    var body: some View {
        PlainField(placeholder: placeholder, text: Binding(get: { text }, set: { new in
            text = String(new.filter { $0.isNumber || $0 == "." || $0 == "," })
        }), failed: failed)
        #if os(iOS)
        .keyboardType(.decimalPad)
        #endif
        .frame(maxWidth: 140)
    }
}

extension View {
    /// The trackers list, and after it closes, the new-tracker flow or the editor: one sheet at a time.
    func trackerLibrary(isPresented: Binding<Bool>) -> some View {
        modifier(TrackerLibraryPresenter(isPresented: isPresented))
    }
}

private struct TrackerLibraryPresenter: ViewModifier {
    @Binding var isPresented: Bool
    @State private var next: TrackerDraftTarget?
    @State private var building: TrackerDraftTarget?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: {
                building = next
                next = nil
            }) {
                TrackerLibrarySheet { next = $0 }
            }
            .sheet(item: $building) { target in
                switch target {
                case .new: TrackerFlowSheet()
                case .edit(let t): TrackerBuilderSheet(tracker: t)
                }
            }
    }
}
