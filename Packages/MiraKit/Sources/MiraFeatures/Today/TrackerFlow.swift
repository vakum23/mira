import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign
#if canImport(VisionKit) && os(iOS)
import VisionKit
#endif

// MARK: - The new-tracker flow (Design/tracker-flow, approved Dec 18)

/// A new tracker, a step at a time: name it (the name picks the kind), where to look it up
/// (a thing), find it in a second sheet (her own things first), then set it up and add.
/// A daily check, a number, a few words or a place go name → kind → set up.
struct TrackerFlowSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.dismiss) private var dismiss
    /// Told once the tracker is added.
    var added: () -> Void = {}

    enum Step { case name, source, setup }
    @State private var step: Step = .name
    @State private var name = ""
    @State private var choice: TrackerChoice?
    @State private var suggestion: TrackerSuggestion?
    /// Where to look it up; nil is "Nothing".
    @State private var lookup: ItemType? = .book
    @State private var finding = false
    @State private var pick: ThingPick?
    @State private var failed = false
    // A thing
    @State private var onPage = ""
    @State private var length = ""
    @State private var tile: TileStyle = .widget
    @State private var goalKind = 0          // 0 a day, 1 finish by, 2 no goal
    @State private var perDay = ""
    @State private var finishBy: LocalDay?
    // A daily check
    @State private var check: CheckStyle = .yesNo
    @State private var low = ""
    @State private var high = ""
    // A number
    @State private var from: ValueFrom = .typed
    @State private var numberKind: NumberKind = .total
    @State private var goal = ""
    @State private var unit = ""
    @State private var phrase = ""
    @State private var period: CountPeriod = .month
    @State private var metric: HealthMetric?
    @State private var day: LocalDay?
    /// The month the date calendar shows; nil is this month.
    @State private var dateMonth: LocalDay?
    // Words and places
    @State private var words = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch step {
                    case .name: nameStep
                    case .source: sourceStep
                    case .setup: setupStep
                    }
                }
                .padding(.top, 14)
                .animation(MiraTheme.Motion.ease, value: choice)
            }
        }
        .miraSheet(.medium)
        .sheet(isPresented: $finding) {
            ThingFindSheet(title: name.capitalizedFirst, type: lookup ?? .other) { p in
                pick = p
                if let t = p.total { length = Labels.number(t) }
                withAnimation(MiraTheme.Motion.ease) { step = .setup }
            }
        }
    }

    // MARK: Header: Cancel / Back, the title, Next / Add

    private var header: some View {
        HStack {
            if step == .name {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            } else {
                Button { back() } label: { HStack(spacing: 3) { LineIcon(.chevR, size: 11).rotationEffect(.degrees(180)); Text("Back") } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            Spacer()
            Text(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
            Spacer()
            Button(isLast ? "Add" : "Next", action: next)
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                .disabled(!canGoOn)
                .accessibilityIdentifier(isLast ? "Add tracker" : "Next")
        }
    }

    private var title: String {
        switch step {
        case .name: "New tracker"
        case .source: "Look it up from"
        case .setup: name.trimmingCharacters(in: .whitespaces).isEmpty ? (choice?.title ?? "") : name.capitalizedFirst
        }
    }

    private var isLast: Bool { step == .setup }

    private var canGoOn: Bool {
        switch step {
        case .name: !name.trimmingCharacters(in: .whitespaces).isEmpty && choice != nil
        case .source: true
        case .setup:
            switch choice {
            case .thing: pick != nil
            case .words: !words.trimmingCharacters(in: .whitespaces).isEmpty
            case .place: !words.trimmingCharacters(in: .whitespaces).isEmpty
            case .number:
                numberKind == .total ? (from != .calendar || !phrase.trimmingCharacters(in: .whitespaces).isEmpty) : day != nil
            default: true
            }
        }
    }

    private func back() {
        withAnimation(MiraTheme.Motion.ease) {
            switch step {
            case .setup: step = choice == .thing ? .source : .name
            case .source: step = .name
            case .name: break
            }
        }
    }

    /// Return on the keyboard does what Next or Add does, so a typed field needs no reach for
    /// the header (UX review N10).
    private func goOn() {
        if canGoOn { next() }
    }

    private func next() {
        switch step {
        case .name:
            withAnimation(MiraTheme.Motion.ease) { step = choice == .thing ? .source : .setup }
        case .source:
            if lookup == nil {
                // Nothing to look up: the thing is just its name.
                pick = ThingPick(title: name.trimmingCharacters(in: .whitespacesAndNewlines).capitalizedFirst, type: .other)
                withAnimation(MiraTheme.Motion.ease) { step = .setup }
            } else {
                finding = true
            }
        case .setup:
            add()
        }
    }

    // MARK: Step 2: name it, then pick what kind

    /// What kind first, then its name (UX review P6). Typing a name still suggests a kind until
    /// she picks one herself.
    @ViewBuilder
    private var nameStep: some View {
        FieldLabel("What will you track?")
        VStack(spacing: 8) {
            ForEach(TrackerChoice.allCases, id: \.self) { c in
                // "Suggested" only while the name is choosing: never on a kind she picked (N10).
                choiceRow(c.title, c.about, on: choice == c, suggested: !pickedByHand && suggestion?.choice == c) {
                    choice = c
                    if name.isEmpty { nameFocused = true }
                }
            }
        }
        FieldLabel("Its name")
        PlainField(placeholder: "Reading, energy, water…", text: $name, failed: failed, submit: goOn)
            .focused($nameFocused)
            .onChange(of: name) { _, n in suggest(n) }
            .accessibilityIdentifier("Tracker name")
        Text("Shows on the tile and when Close out the day asks about it.")
            .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
    }

    /// The name picks for her until she picks herself.
    @State private var pickedByHand = false
    @State private var lookupByHand = false
    @FocusState private var nameFocused: Bool
    private func suggest(_ n: String) {
        failed = false
        suggestion = TrackerSuggest.from(name: n)
        guard let s = suggestion else { return }
        if !pickedByHand { choice = s.choice }
        if let t = s.itemType, !lookupByHand { lookup = TrackerSuggest.lookupRow(for: t) }
        if let c = s.check { check = c }
        if let k = s.kind {
            switch k {
            case .steps: from = .health; metric = .steps
            case .sleep: from = .health; metric = .sleepMinutes
            case .mindful: from = .typed
            case .countdown: numberKind = .until
            case .water: from = .typed
            default: break
            }
        }
    }

    private func choiceRow(_ title: String, _ about: String, on: Bool, suggested: Bool, _ tap: @escaping () -> Void) -> some View {
        Button { pickedByHand = true; tap() } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        if suggested {
                            Text("suggested").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                                .padding(.horizontal, 7).frame(height: 18).background(MiraTheme.accentSoft, in: Capsule())
                        }
                    }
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityIdentifier(title)
        .accessibilityValue(on ? "Picked" : "")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { pickedByHand = true; tap() }
    }

    // MARK: Step 3: look it up from

    @ViewBuilder
    private var sourceStep: some View {
        VStack(spacing: 8) {
            ForEach(TrackerSuggest.lookups, id: \.title) { row in
                choiceRow(row.title, about(row), on: lookup == row.type,
                          suggested: !lookupByHand && suggestion?.itemType.map(TrackerSuggest.lookupRow) == row.type) {
                    lookup = row.type
                    lookupByHand = true
                }
            }
        }
        if let lookup, let c = session.queries.collection(for: lookup) {
            Text("Whatever you track lands in \(c.title).").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
        }
    }

    private func about(_ row: (type: ItemType?, title: String, about: String)) -> String {
        guard let t = row.type, let c = session.queries.collection(for: t) else { return row.about }
        return "\(row.about) · your \(c.title) collection"
    }

    // MARK: Step 5: set it up

    @ViewBuilder
    private var setupStep: some View {
        switch choice {
        case .thing: thingSetup
        case .check: checkSetup
        case .number: numberSetup
        case .words:
            FieldLabel("The words")
            PlainField(placeholder: "One breath at a time", text: $words, submit: goOn)
            Text("They sit on Today as you wrote them.").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
        case .place:
            FieldLabel("Where")
            PlainField(placeholder: "Lisbon", text: $words, submit: goOn)
            FieldLabel("Until (optional)")
            DayPicker(day: $day, today: session.today, noneLabel: "None", weekStart: session.weekStart)
        case nil: EmptyView()
        }
    }

    @ViewBuilder
    private var thingSetup: some View {
        if let pick {
            let u = ThingUnit.of(pick.type)
            HStack(alignment: .top, spacing: 14) {
                PickCover(pick: pick, width: 62)
                VStack(alignment: .leading, spacing: 4) {
                    Text(pick.title).font(MiraTheme.Fonts.serif(19)).foregroundStyle(MiraTheme.ink)
                    if let by = pick.creator, !by.isEmpty { Text(by).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
                    if let unitWord = u.unit {
                        HStack(spacing: 6) {
                            if pick.total == nil {
                                NumberField(placeholder: "How many \(unitWord)", text: $length).frame(maxWidth: 150)
                            } else {
                                Text("\(length) \(unitWord) ·").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                            }
                            Text(unitWord == "pages" ? "I'm on page" : "I'm on").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                            NumberField(placeholder: "0", text: $onPage).frame(maxWidth: 80)
                                .accessibilityIdentifier("I'm on")
                        }
                    }
                }
            }
            .padding(12)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14))
            tileRow(mode: .thing)
            if let unitWord = u.unit {
                FieldLabel("Goal")
                FlowLayout(spacing: 6) {
                    ChipButton("\(perDay.isEmpty ? "20" : perDay) \(unitWord) a day", isOn: goalKind == 0) { goalKind = 0 }
                    ChipButton("Finish by a date", isOn: goalKind == 1) { goalKind = 1 }
                    ChipButton("No goal", isOn: goalKind == 2) { goalKind = 2 }
                }
                if goalKind == 0 {
                    HStack(spacing: 6) { NumberField(placeholder: "20", text: $perDay); Text("\(unitWord) a day").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
                } else if goalKind == 1 {
                    DayPicker(day: $finishBy, today: session.today, noneLabel: nil, weekStart: session.weekStart)
                }
            }
            if let c = session.queries.collection(for: pick.type), let start = c.startTag, !start.isEmpty, pick.itemID == nil || true {
                PencilNote("I'll tag it “\(start)” in your \(c.title)", size: 17)
            }
        }
    }

    private func tileRow(mode: TrackerMode) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Tile")
            FlowLayout(spacing: 6) {
                ForEach(TileStyle.allCases, id: \.self) { s in
                    ChipButton(s.label(for: mode), isOn: tile == s) { tile = s }
                }
            }
            Text(tile.about(for: mode)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
        }
    }

    @ViewBuilder
    private var checkSetup: some View {
        FieldLabel("Answer with")
        FlowLayout(spacing: 6) {
            ForEach([(CheckStyle.faces, "Faces"), (.scale, "1 to 5"), (.yesNo, "Yes or no"), (.count, "A count")], id: \.0) { s, label in
                ChipButton(label, isOn: check == s) { check = s }
            }
        }
        if check == .scale {
            HStack(alignment: .top, spacing: 8) {
                LabeledField("1 means") { PlainField(placeholder: "Low", text: $low) }
                LabeledField("5 means") { PlainField(placeholder: "High", text: $high) }
            }
        } else if check == .count {
            HStack(alignment: .top, spacing: 8) {
                LabeledField("Daily goal") { NumberField(placeholder: "8", text: $goal) }
                LabeledField("Unit") { PlainField(placeholder: "glasses", text: $unit, submit: goOn).lowercaseInput() }
            }
        }
        Text("One tap a day. Close out the day asks if you haven't.").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
    }

    @ViewBuilder
    private var numberSetup: some View {
        // What it counts comes first; a countdown is about a date, not where a number comes from.
        FieldLabel("What it counts")
        FlowLayout(spacing: 6) {
            ChipButton("Days until", isOn: numberKind == .until) { numberKind = .until; from = .typed }
            ChipButton("Days since", isOn: numberKind == .since) { numberKind = .since; from = .typed }
            ChipButton("A total", isOn: numberKind == .total) { numberKind = .total }
        }
        if numberKind == .until || numberKind == .since {
            FieldLabel(numberKind == .until ? "What date?" : "Since when?")
            MonthGrid(month: Binding(get: { dateMonth ?? (day ?? session.today).firstOfMonth }, set: { dateMonth = $0 }),
                      selection: $day, today: session.today, weekStart: session.weekStart)
            if let day {
                let n = numberKind == .until ? session.today.days(until: day) : day.days(until: session.today)
                Text("\(Labels.day(day, today: session.today)) · \(n) \(n == 1 ? "day" : "days") \(numberKind == .until ? "to go" : "so far")")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
        } else {
            totalSetup
        }
    }

    @ViewBuilder
    private var totalSetup: some View {
        FieldLabel("Where it comes from")
        FlowLayout(spacing: 6) {
            ChipButton("I add it", isOn: from == .typed) { from = .typed }
            ChipButton("Apple Health", isOn: from == .health) { from = .health; if metric == nil { metric = .steps } }
            ChipButton("Count in my calendar", isOn: from == .calendar) { from = .calendar }
        }
        switch from {
        case .typed:
            HStack(alignment: .top, spacing: 8) {
                LabeledField(suggestion?.kind == .water ? "Goal" : "Goal (optional)") {
                    NumberField(placeholder: suggestion?.kind == .water ? "8" : "20", text: $goal)
                }
                LabeledField("Unit") {
                    PlainField(placeholder: suggestion?.kind == .water ? "glasses" : "$, km, books", text: $unit, submit: goOn).lowercaseInput()
                }
            }
        case .health:
            FlowLayout(spacing: 6) {
                ForEach(HealthMetric.allCases, id: \.self) { m in
                    ChipButton(m.label, isOn: metric == m) { metric = m }
                }
            }
            Text("From Apple Health: the tile shows the live value and has no add button.")
                .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
            if connections?.healthConnected != true { SourceNote(source: .health) }
        case .calendar:
            LabeledField("Events called") { PlainField(placeholder: "date night", text: $phrase) }
            FlowLayout(spacing: 6) {
                ForEach(CountPeriod.allCases, id: \.self) { p in ChipButton(p.label.capitalizedFirst, isOn: period == p) { period = p } }
            }
            let p = phrase.trimmingCharacters(in: .whitespaces)
            if connections?.calendar.hasAccess != true { SourceNote(source: .calendar) }
            if !p.isEmpty, let cal = connections?.calendar, cal.hasAccess {
                let n = cal.count(phrase: p, period: period, today: session.today, weekStart: session.weekStart)
                PencilNote("\(n) “\(p)” so far \(period.label)", size: 17)
            }
        }
        tileRow(mode: .number)
    }

    // MARK: Add

    private func add() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            switch choice {
            case .thing:
                guard let pick else { return }
                let unitWord = ThingUnit.of(pick.type).unit
                let setup = ThingSetup(startAt: number(onPage), total: number(length), tile: tile,
                                       dailyGoal: unitWord != nil && goalKind == 0 ? (number(perDay) ?? 20) : nil,
                                       finishBy: goalKind == 1 ? finishBy : nil)
                if lookup == nil {
                    try session.perform { try $0.trackNamed(n, setup: setup).1 }
                } else {
                    try session.perform { try $0.trackThing(pick, name: n, setup: setup).2 }
                }
            case .check:
                var c = TrackerConfig(mode: .check, check: check)
                c.scaleLow = low.isEmpty ? nil : low
                c.scaleHigh = high.isEmpty ? nil : high
                c.tile = tile == .widget ? nil : tile
                try session.perform {
                    try $0.addTracker(name: n, config: c, unit: unit.isEmpty ? nil : unit, goal: number(goal),
                                      kind: suggestion?.kind == .mood && check == .faces ? .mood : .custom).1
                }
            case .number:
                var c = TrackerConfig(mode: .number, number: numberKind, from: from)
                // A total with a goal shows progress to it, as the editor decides (spec 2.10);
                // before, its goal was saved and never drawn.
                if numberKind == .total, from == .typed { c.number = TrackerBuilderSheet.totalKind(goal: number(goal)) }
                c.tile = tile == .widget ? nil : tile
                if from == .health { c.healthMetric = metric?.rawValue }
                if from == .calendar { c.phrase = phrase.trimmingCharacters(in: .whitespaces); c.period = period }
                if numberKind == .until || numberKind == .since { c.day = day }
                // A kind Mira knows keeps its living widget: the glass, the path, the ring, the orb.
                let kind: TrackerKind = {
                    switch suggestion?.kind {
                    case .water? where from == .typed: return .water
                    case .steps?: return .steps
                    case .sleep?: return .sleep
                    case .mindful?: return .mindful
                    case .countdown? where numberKind == .until: return .countdown
                    default: return .custom
                    }
                }()
                if kind == .countdown { c.mode = .number }
                try session.perform {
                    // Sleep goals are kept in hours (the tile and the editor read hours), while
                    // Health's suggestion is in minutes: 480 became "goal 480h" (Dec 19).
                    let suggested = metric?.suggestedGoalShown
                    return try $0.addTracker(name: n, config: c, unit: unit.isEmpty ? metric?.shownUnit : unit,
                                      goal: number(goal) ?? (kind == .water ? 8 : suggested), kind: kind).1
                }
            case .words:
                var c = TrackerConfig(mode: .words)
                c.words = words.trimmingCharacters(in: .whitespacesAndNewlines)
                try session.perform { try $0.addTracker(name: n, config: c).1 }
            case .place:
                var c = TrackerConfig(mode: .place)
                c.place = words.trimmingCharacters(in: .whitespacesAndNewlines)
                c.day = day
                try session.perform { try $0.addTracker(name: n, config: c).1 }
            case nil:
                return
            }
            added()
            dismiss()
        } catch {
            withAnimation { step = .name; failed = true }
        }
    }

    private func number(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: "")) }
}

// MARK: - Step 4: find it (a second sheet)

/// Search for the thing: her own first, marked "yours", then the catalogue. Scan reads a
/// book's barcode where the camera can.
struct ThingFindSheet: View {
    let title: String
    let type: ItemType
    let chose: (ThingPick) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var found: [CatalogueMatch] = []
    @State private var searching = false
    @State private var problem: CatalogueProblem?
    @State private var scanning = false
    @State private var linkPick: ThingPick?
    private let catalogues = Catalogues()

    private var searchType: ItemType { type == .other ? .other : type }

    var body: some View {
        let collection = session.queries.collection(for: searchType)
        let q = query.trimmingCharacters(in: .whitespaces)
        let mine: [CollectionItem] = collection.map { c in
            q.isEmpty ? Array(session.queries.items(in: c).filter { !$0.isDone }.prefix(8))
                      : session.queries.searchItems(in: c, matching: q, limit: 8).items
        } ?? []
        let source = SourceMatcher.match(searchType.plural)?.source
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { dismiss() } label: { HStack(spacing: 3) { LineIcon(.chevR, size: 11).rotationEffect(.degrees(180)); Text("Back") } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                Spacer()
                Text(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                Spacer()
                if canScan {
                    Button("Scan") { scanning = true }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                } else {
                    Color.clear.frame(width: 50, height: 1)
                }
            }
            PlainField(placeholder: placeholder, text: $query,
                       submit: { Task { await search(source) } })
                .autocorrectionDisabled()
                .accessibilityIdentifier("Find")
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if let collection, !mine.isEmpty {
                        FieldLabel("In your \(collection.title)")
                        ForEach(mine) { it in
                            row(cover: it.coverRef, title: it.title, sub: ([it.creator] + it.tags.prefix(1).map { Optional($0.capitalizedFirst) }).compactMap { $0 }.joined(separator: " · "), yours: true) {
                                pickIt(ThingPick(itemID: it.id, title: it.title, creator: it.creator, type: it.itemType, coverRef: it.coverRef, total: it.total))
                            }
                        }
                    }
                    if !found.isEmpty, let source {
                        FieldLabel("From \(source.label)").padding(.top, 8)
                        ForEach(found.prefix(8)) { m in
                            row(cover: m.coverRef, title: m.title, sub: m.byline, yours: false) {
                                Task {
                                    let full = await catalogues.details(m)
                                    pickIt(ThingPick(full))
                                }
                            }
                        }
                    }
                    if let linkPick {
                        FieldLabel("From the link").padding(.top, 8)
                        Button { pickIt(linkPick) } label: {
                            HStack(spacing: 10) {
                                PickCover(pick: linkPick, width: 30)
                                Text(linkPick.title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if searching { Text("Looking…").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.pencil).padding(.top, 6) }
                    // Said here, once, in the same words as the Library's add sheet.
                    if let source, !q.isEmpty, !searching, !Self.looksLikeLink(q) {
                        if !catalogues.canSearch(source), source == .tmdb {
                            Text("Searching shows and films isn't set up yet. Paste a link, or use the name.")
                                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).padding(.top, 6)
                        } else if let problem {
                            Text(Catalogues.say(problem, source)).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).padding(.top, 6)
                        }
                    }
                    if !q.isEmpty {
                        Button("Use “\(q)”") { pickIt(ThingPick(title: q, type: searchType)) }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true)).padding(.top, 8)
                    }
                }
            }
            Text("Your own things come first, so even a big collection is one search.")
                .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
        }
        .miraSheet(.large)
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, query.count >= 2 else { return }
            await search(source)
        }
        #if canImport(VisionKit) && os(iOS)
        .sheet(isPresented: $scanning) {
            BarcodeScanner { code in
                scanning = false
                query = code
                Task {
                    searching = true
                    found = await catalogues.search("isbn:\(code)", in: .openLibrary, type: .book)
                    searching = false
                    if found.count == 1, let m = found.first {
                        pickIt(ThingPick(title: m.title, creator: m.creator, type: .book, sourceID: m.sourceID, coverRef: m.coverRef, total: m.total))
                    }
                }
            }
            .ignoresSafeArea()
        }
        #endif
    }

    private var placeholder: String {
        switch searchType {
        case .recipe: "Paste a recipe link"
        case .other: "Paste a link, or type a name"
        case .show: "Search shows and films"
        default: "Search \(searchType.plural)"
        }
    }

    private var canScan: Bool {
        #if canImport(VisionKit) && os(iOS)
        return searchType == .book && DataScannerViewController.isSupported
        #else
        return false
        #endif
    }

    private func pickIt(_ p: ThingPick) {
        chose(p)
        dismiss()
    }

    private func row(cover: String?, title: String, sub: String, yours: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 10) {
                RemoteCover(ref: cover, title: title, width: 30)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        if yours {
                            Text("yours").font(MiraTheme.Fonts.inter(10).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                                .padding(.horizontal, 6).frame(height: 16).background(MiraTheme.accentSoft, in: Capsule())
                        }
                    }
                    if !sub.isEmpty { Text(sub).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1) }
                }
                Spacer()
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(yours ? "\(title), yours" : title)
    }

    /// A link (a recipe, any page) is read for its title and picture; otherwise the catalogue.
    /// "Shows and films" searches both.
    private func search(_ source: CollectionSource?) async {
        let q = query.trimmingCharacters(in: .whitespaces)
        if Self.looksLikeLink(q) {
            searching = true
            linkPick = await catalogues.preview(q).map { m, image in
                ThingPick(title: m.title, creator: m.creator, type: searchType == .other ? .other : searchType,
                          sourceID: m.sourceID, link: m.link, photo: image)
            }
            searching = false
            return
        }
        linkPick = nil
        guard let source, catalogues.canSearch(source) else { return }
        searching = true
        let r = await catalogues.find(q, in: source, type: searchType == .show ? .other : searchType)
        found = r.matches
        problem = r.problem
        searching = false
    }

    static func looksLikeLink(_ s: String) -> Bool {
        !s.contains(" ") && (s.hasPrefix("http") || s.hasPrefix("www.") || (s.contains(".") && s.contains("/")))
    }
}

#if canImport(VisionKit) && os(iOS)
/// Reads a book's barcode with the camera (VisionKit), once.
struct BarcodeScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
                                           qualityLevel: .balanced, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let found: (String) -> Void
        var done = false
        init(found: @escaping (String) -> Void) { self.found = found }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for case .barcode(let b) in items {
                if let code = b.payloadStringValue {
                    done = true
                    scanner.stopScanning()
                    found(code)
                    return
                }
            }
        }
    }
}
#endif

// MARK: - Step 6: the thing's tile, and step 7: where did you stop?

/// A thing on Today (the prototype's reading tile): its cover, "p. 40 of 256 · about 5h left",
/// the bar, "Log pages" and "+10 pages", and what she read last time. A show has "Up next · ep. 5",
/// its dots and "Watched it". With nothing to follow, it asks what's next.
struct ThingTile: View {
    let tracker: Tracker
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(TodayState.self) private var ui

    var body: some View {
        let thing = session.queries.thing(of: tracker)
        let type = thing?.type ?? tracker.config.itemType ?? .book
        let unit = ThingUnit.of(type)
        let color = MiraTheme.Tracker.of(type)
        let reached = session.queries.reached(tracker, through: today)
        let total = thing?.total
        let asking = session.queries.asksToFinish(tracker, through: today)
        let style = tracker.config.resolvedTile
        Group {
            if let thing {
                if style == .widget {
                    TrackerShell {
                        HStack(alignment: .top, spacing: 12) {
                            // Tap the cover to open the book (or show) in its collection.
                            let item = session.queries.item(of: tracker)
                            Button { ui.opened = item } label: {
                                Group {
                                    if let item, item.photo != nil || item.coverRef != nil {
                                        CoverView(item: item, width: 56)
                                    } else {
                                        ZStack {
                                            CoverArt(title: thing.title, width: 56, height: 82)
                                            if thing.coverRef != nil { RemoteCover(ref: thing.coverRef, title: thing.title, width: 56).frame(height: 82).clipped() }
                                        }
                                    }
                                }
                                .frame(width: 56, height: 82)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            .buttonStyle(PressScale())
                            .disabled(item == nil)
                            .accessibilityLabel("Open \(thing.title)")
                            .accessibilityIdentifier("Open cover")
                            VStack(alignment: .leading, spacing: 3) {
                                TileKicker(tracker.name.capitalizedFirst, color: color)
                                Text(thing.title).font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                if isShow(type) {
                                    showProgress(reached: reached, total: total, color: color)
                                } else {
                                    let line = progressLine(reached: reached, total: total, type: type)
                                    if !line.isEmpty {
                                        Text(line).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                                    }
                                    // A book with no page count can't show progress: ask for it.
                                    if type == .book, total == nil, session.queries.item(of: tracker) != nil {
                                        Button("Add the page count") { ui.stopping = tracker }
                                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                                    }
                                    if let total, total > 0 {
                                        GeometryReader { g in
                                            Capsule().fill(color.opacity(0.18))
                                                .overlay(alignment: .leading) { Capsule().fill(color).frame(width: g.size.width * min(1, max(0, reached / total))) }
                                        }
                                        .frame(height: 5).padding(.vertical, 3)
                                        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9), value: reached)
                                    }
                                }
                                actions(asking: asking, unit: unit, color: color, type: type)
                                if !isShow(type) { lastTime(unit: unit) }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    // The card's body opens the book or show in its collection too (5.94).
                    .contentShape(Rectangle())
                    .onTapGesture { if let item = session.queries.item(of: tracker) { ui.opened = item } }
                    .accessibilityAction(named: "Open \(thing.title)") { if let item = session.queries.item(of: tracker) { ui.opened = item } }
                } else {
                    GoalTile(name: tracker.name, value: reached, goal: total, unit: unit.unit ?? "", style: style, color: color) {
                        // A film or game logs today once; a book or show asks where she stopped.
                        if !unit.isYes { ui.stopping = tracker }
                        else if !session.queries.loggedThing(tracker, on: today) { session.perform { $0.logThing(tracker, amount: 1, on: today).undo } }
                        else { ui.opened = session.queries.item(of: tracker) }
                    }
                }
            } else {
                Button { ui.findingNext = tracker } label: {
                    TrackerShell(stacked: true) {
                        TileKicker(tracker.name.capitalizedFirst, color: color)
                        Text(type == .book ? "What are you reading next?" : "What's next?")
                            .font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                        Text("Pick it, and this tile carries on.").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                    }
                }
                .buttonStyle(PressScale())
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tracker \(tracker.name)")
    }

    private func progressLine(reached: Double, total: Double?, type: ItemType) -> String {
        thingProgress(tracker, reached: reached, total: total, type: type, today: today, session: session)
    }

    private func isShow(_ type: ItemType) -> Bool { type == .show || type == .anime }

    /// The prototype's show tile: "Up next · ep. 5" and a dot for each episode. Tap either to say
    /// which episode she's on, when it isn't just the next one.
    private func showProgress(reached: Double, total: Double?, color: Color) -> some View {
        Button { ui.stopping = tracker } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(ShowTile.line(watched: reached, total: total))
                    .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                if let n = ShowTile.dots(total: total) {
                    HStack(spacing: 3) {
                        ForEach(0..<n, id: \.self) { i in
                            Capsule().fill(Double(i) < reached ? color : color.opacity(0.22)).frame(maxWidth: 14).frame(height: 5)
                        }
                    }
                    .animation(MiraTheme.Motion.ease, value: reached)
                } else if let total, total > 0 {
                    GeometryReader { g in
                        Capsule().fill(color.opacity(0.18))
                            .overlay(alignment: .leading) { Capsule().fill(color).frame(width: g.size.width * min(1, max(0, reached / total))) }
                    }
                    .frame(height: 5)
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ShowTile.line(watched: reached, total: total) + (total.map { ", \(Int(reached)) of \(Int($0)) watched" } ?? ""))
        .accessibilityHint("Say which episode you're on")
    }

    @ViewBuilder
    private func actions(asking: Bool, unit: ThingUnit, color: Color, type: ItemType) -> some View {
        if asking {
            FinishAsk(tracker: tracker, color: color)
        } else if session.queries.item(of: tracker)?.isDone == true {
            // Finished: it stays on the tile until she picks the next one.
            TileButton(type == .book ? "What are you reading next?" : [.film, .show, .anime].contains(type) ? "What are you watching next?" : "What's next?",
                       color: color) { ui.findingNext = tracker }
                .accessibilityIdentifier("What's next")
        } else if type == .film {
            // Watched it: logged and finished at once, with Undo.
            TileButton("Watched it", color: color) {
                session.perform { c in
                    Undo.combined("Watched", [c.logThing(tracker, amount: 1, on: today).undo, c.finishThing(tracker, on: today)])
                }
            }
            .accessibilityIdentifier("Watched it")
        } else if unit.isYes {
            // Once a day: done today shows as done, not as a button that does nothing.
            if session.queries.loggedThing(tracker, on: today) {
                HStack(spacing: 10) {
                    Text("\(type == .game ? "Played" : "Done") today ✓").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(color)
                    if type == .game {
                        Button("I finished it") { session.perform { $0.finishThing(tracker, on: today) } }
                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                }
                .frame(minHeight: 28)
            } else {
                // A verb, so it reads as a button and not as a status (UX review P7).
                TileButton(type == .game ? "Log a session" : "Log today", color: color) {
                    session.perform { $0.logThing(tracker, amount: 1, on: today).undo }
                }
                .accessibilityIdentifier("Log today")
            }
        } else if isShow(type) {
            // One tap an episode, with Undo.
            if ShowTile.isOver(watched: session.queries.reached(tracker, through: today), total: session.queries.thing(of: tracker)?.total) {
                TileButton("Finished", color: color) { session.perform { $0.finishThing(tracker, on: today) } }
            } else {
                TileButton("Watched it", color: color) { session.perform { $0.stepForward(tracker, by: 1, on: today).undo } }
                    .accessibilityIdentifier("Watched it")
            }
        } else {
            FlowLayout(spacing: 6) {
                TileButton("Log \(unit.unit ?? "pages")", color: color) { ui.stopping = tracker }
                    .accessibilityIdentifier("Log pages")
                if type == .book {
                    TileButton("+10 pages", color: color, quiet: true) {
                        session.perform { $0.stepForward(tracker, by: 10, on: today).undo }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lastTime(unit: ThingUnit) -> some View {
        if let u = unit.unit, let last = session.queries.lastDayLogged(tracker, before: today), last.amount > 0 {
            let when = last.day == today.adding(days: -1) ? "yesterday" : "on \(last.day.weekday.short)"
            Text("\(Int(last.amount)) \(last.amount == 1 ? String(u.dropLast()) : u) \(when)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
        }
    }
}

/// "Where did you stop?": the page she's on, not a sum. −/+, tap the number to type it,
/// +10/+20/+50, and "I finished it", which asks "Mark as finished?" once.
struct WhereDidYouStopSheet: View {
    let tracker: Tracker
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var page: Double = 0
    @State private var start: Double = 0
    @State private var typing = false
    @State private var typed = ""
    @State private var confirmFinish = false
    @State private var loaded = false
    /// A book's page count, asked for when it isn't known.
    @State private var length = ""

    var body: some View {
        let thing = session.queries.thing(of: tracker)
        let unitWord = ThingUnit.of(thing?.type ?? .book).unit ?? "pages"
        let total = thing?.total
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                Spacer()
                Text(thing?.title ?? tracker.name).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark, small: true)).keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("Save page")
            }
            Text("Where did you stop?").font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
            Text("Tap the number to type it.").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
            HStack(spacing: 18) {
                stepButton("−") { page = max(0, page - 1) }
                if typing {
                    NumberField(placeholder: "\(Int(page))", text: $typed)
                        .onSubmit { commitTyped() }
                        .frame(width: 110)
                } else {
                    Button { typed = ""; typing = true } label: {
                        Text("\(Int(page))").font(MiraTheme.Fonts.serif(46)).foregroundStyle(MiraTheme.ink).monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Page \(Int(page)). Type it")
                }
                stepButton("+") { page = min(total ?? .infinity, page + 1) }
            }
            .frame(maxWidth: .infinity)
            .animation(MiraTheme.Motion.pop, value: page)
            HStack(spacing: 8) {
                ForEach([10.0, 20, 50], id: \.self) { n in
                    TileButton("+\(Int(n))", color: MiraTheme.accent) { commitTyped(); page = min(total ?? .infinity, page + n) }
                }
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 3) {
                Text(WhereStopped.pageLine(page, total: total, unit: unitWord == "pages" ? "page" : String(unitWord.dropLast())))
                    .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                if page != start {
                    Text(WhereStopped.todayLine(from: start, to: page, unit: unitWord)).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                }
            }
            if total == nil, thing?.type == .book, session.queries.item(of: tracker) != nil {
                HStack(spacing: 8) {
                    Text("Pages in the book").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    NumberField(placeholder: "320", text: $length).frame(maxWidth: 110)
                }
            }
            if total != nil {
                Button("I finished it") { confirmFinish = true }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
        .padding(.top, 4)
        .miraSheet(.medium)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            start = session.queries.reached(tracker, through: today)
            page = start
        }
        .sheet(isPresented: $confirmFinish) {
            ConfirmSheet(title: "Mark as finished?", message: "Your \(session.queries.collection(for: thing?.type ?? .book)?.finishTag.map { "“\($0)” tag" } ?? "finish tag") goes on it.",
                         confirmLabel: "Mark as finished", danger: false) {
                session.perform { $0.finishThing(tracker, on: today) }
                dismiss()
            }
        }
    }

    private func stepButton(_ s: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: { commitTyped(); tap() }) {
            Text(s).font(MiraTheme.Fonts.inter(22).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .frame(width: 44, height: 44).background(MiraTheme.chip, in: Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(s == "+" ? "One more" : "One less")
    }

    private func commitTyped() {
        guard typing else { return }
        typing = false
        if let v = Double(typed.replacingOccurrences(of: ",", with: "")) { page = max(0, v) }
    }

    private func save() {
        commitTyped()
        if let n = Double(length.replacingOccurrences(of: ",", with: "")), n > 0, let item = session.queries.item(of: tracker) {
            session.perform { $0.setLength(of: item, to: n) }
        }
        guard page != start else { dismiss(); return }
        var ask = false
        session.perform { c in
            let r = c.logReached(tracker, page: page, on: today)
            ask = r.askToFinish
            return r.undo
        }
        _ = ask   // the tile asks "Mark as finished?" itself when it's due
        dismiss()
    }
}

// MARK: - The other two tile styles

/// "Progress ring" or "Just the number", for any tracker with a value and maybe a goal.
struct GoalTile: View {
    let name: String
    let value: Double
    let goal: Double?
    let unit: String
    let style: TileStyle
    let color: Color
    var tap: (() -> Void)?
    /// A one-tap button, such as "+1", beside the value.
    var add: (label: String, action: () -> Void)? = nil

    var body: some View {
        if let add {
            TrackerShell { content(add) }
                .contentShape(Rectangle())
                .onTapGesture { tap?() }
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: "Type an amount") { tap?() }
        } else {
            Button { tap?() } label: { TrackerShell { content(nil) } }
                .buttonStyle(PressScale())
                .disabled(tap == nil)
        }
    }

    private func content(_ add: (label: String, action: () -> Void)?) -> some View {
        HStack(spacing: 12) {
            if style == .ring {
                ZStack {
                    Circle().stroke(color.opacity(0.18), lineWidth: 7)
                    Circle().trim(from: 0, to: goal.map { min(1, value / max($0, 1)) } ?? 0)
                        .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(goal.map { "\(Int(min(100, value / max($0, 1) * 100)))%" } ?? "").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                }
                .frame(width: 58, height: 58)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9), value: value)
            }
            VStack(alignment: .leading, spacing: 3) {
                TileKicker(name.capitalizedFirst, color: color)
                BigValue(Labels.number(value), small: goal.map { " of \(Labels.number($0))\(unit.isEmpty ? "" : " \(unit)")" } ?? (unit.isEmpty ? "" : " \(unit)"))
                if let add {
                    TileButton(add.label, color: color, action: add.action)
                        .accessibilityLabel("Add \(add.label.dropFirst()) to \(name)")
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Words and places

struct WordsTile: View {
    let tracker: Tracker
    var body: some View {
        TrackerShell(stacked: true) {
            TileKicker(tracker.name.capitalizedFirst, color: MiraTheme.accent)
            Text(tracker.config.words ?? "").font(MiraTheme.Fonts.serifItalic(20)).foregroundStyle(MiraTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PlaceTile: View {
    let tracker: Tracker
    let today: LocalDay
    var body: some View {
        let c = tracker.config
        TrackerShell(stacked: true) {
            TileKicker(tracker.name.capitalizedFirst, color: MiraTheme.accent)
            Text(c.place ?? "").font(MiraTheme.Fonts.serif(22)).foregroundStyle(MiraTheme.ink).lineLimit(2)
            if let d = c.day {
                let n = today.days(until: d)
                Text(n > 1 ? "in \(n) days" : n == 1 ? "tomorrow" : n == 0 ? "today" : "since \(Labels.monthDay(d))")
                    .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
            }
        }
    }
}

// MARK: - Tile and goal, later from the tile (edit)

/// A thing's tile and goal as the edit sheet holds them until Save.
struct ThingSetupDraft: Equatable {
    var tile: TileStyle = .widget
    /// 0: so many a day, 1: finish by a date, 2: no goal.
    var goalKind = 2
    var perDay = ""
    var finishBy: LocalDay?

    init() {}
    init(_ c: TrackerConfig) {
        tile = c.resolvedTile
        goalKind = c.dailyGoal != nil ? 0 : c.finishBy != nil ? 1 : 2
        perDay = c.dailyGoal.map(Labels.number) ?? ""
        finishBy = c.finishBy
    }

    /// An empty "a day" field keeps 20, the placeholder she saw.
    var dailyGoal: Double? { goalKind == 0 ? Double(perDay) ?? 20 : nil }
    var finishByDay: LocalDay? { goalKind == 1 ? finishBy : nil }
}

/// A thing's tile and goal, in the edit sheet. Nothing is written until the sheet's Save.
struct ThingSetupFields: View {
    @Binding var setup: ThingSetupDraft
    /// "pages", "episodes"; nil for a film or a game, which has no daily goal.
    let unit: String?
    @Environment(MiraSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Tile")
            FlowLayout(spacing: 6) {
                ForEach(TileStyle.allCases, id: \.self) { s in ChipButton(s.label(for: .thing), isOn: setup.tile == s) { setup.tile = s } }
            }
            if let unit {
                FieldLabel("Goal")
                FlowLayout(spacing: 6) {
                    // The same words as the new-tracker flow: "20 pages a day".
                    ChipButton("\(setup.perDay.isEmpty ? "20" : setup.perDay) \(unit) a day", isOn: setup.goalKind == 0) { setup.goalKind = 0 }
                    ChipButton("Finish by a date", isOn: setup.goalKind == 1) { setup.goalKind = 1 }
                    ChipButton("No goal", isOn: setup.goalKind == 2) { setup.goalKind = 2 }
                }
                if setup.goalKind == 0 {
                    HStack(spacing: 6) {
                        NumberField(placeholder: "20", text: $setup.perDay)
                        Text("\(unit) a day").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                } else if setup.goalKind == 1 {
                    DayPicker(day: $setup.finishBy, today: session.today, noneLabel: nil, weekStart: session.weekStart)
                }
            }
        }
    }
}

// MARK: - Step 9: removing the thing

/// "This is on your Reading tracker. Remove it there too?" Keep it on the tracker (it keeps its
/// own copy), or remove from both (the tile then asks what's next).
struct RemoveTrackedSheet: View {
    let item: CollectionItem
    let tracker: Tracker
    let done: () -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("This is on your \(tracker.name.capitalizedFirst) tracker").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            Text("Remove it there too?").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            // Side by side when they fit; stacked on a narrow iPhone or with large text.
            ViewThatFits(in: .horizontal) {
                HStack {
                    keep
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                    Spacer()
                    both
                }
                VStack(alignment: .leading, spacing: 10) {
                    keep
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                    both
                }
            }
        }
        .miraSheet(.small)
    }

    private var keep: some View {
        Button("Keep it on the tracker") {
            session.perform { $0.remove(item, alsoTrackers: false, today: session.today) }
            dismiss(); done()
        }
        .buttonStyle(MiraButtonStyle(kind: .dark))
    }

    private var both: some View {
        Button("Remove from both") {
            session.perform { $0.remove(item, alsoTrackers: true, today: session.today) }
            dismiss(); done()
        }
        .buttonStyle(MiraButtonStyle(kind: .danger))
    }
}

/// A picked thing's picture: a link's own photo, a catalogue cover, or its title in type.
struct PickCover: View {
    let pick: ThingPick
    let width: CGFloat
    var body: some View {
        if let image = PhotoData.image(pick.photo) {
            image.resizable().scaledToFill().frame(width: width, height: width * 1.5).clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RemoteCover(ref: pick.coverRef, title: pick.title, width: width)
        }
    }
}

/// The line under a followed thing: "p. 40 of 256 · about 5h left", "ep. 3 of 10",
/// "Watched ✓ · today", "2 sessions this week". Shared by Today's tile and the collection's Now strip.
@MainActor
func thingProgress(_ tracker: Tracker, reached: Double, total: Double?, type: ItemType, today: LocalDay, session: MiraSession) -> String {
    let item = session.queries.item(of: tracker)
    // A film is watched or not; a game is played in sessions. Neither has a "so far" count.
    if type == .film {
        guard item?.isDone == true else { return "" }
        // The day she logged it, not the device clock.
        let day = session.queries.itemLogs(tracker).map(\.dayISO).max().flatMap(LocalDay.init(iso:))
        let when = day.map { $0 == today ? "today" : Labels.day($0, today: today) } ?? "today"
        return "Watched ✓ · \(when)"
    }
    if ThingUnit.of(type).isYes {
        let n = session.queries.sessions(tracker, inWeekOf: today, weekStart: session.weekStart)
        // Today's done state shows on the button row; this line is the week.
        return n == 0 ? "" : "\(n) \(type == .game ? (n == 1 ? "session" : "sessions") : (n == 1 ? "day" : "days")) this week"
    }
    return WhereStopped.progressLine(type: type, reached: reached, total: total)
}
