import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraServices
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Ask Mira (prototype `/ask`): Ask · What Mira did. A TODAY divider, her question on the right,
/// the orb and dots while Mira thinks, then the answer writing in beside the orb with the key facts
/// marked, the sources it came from, and the "Ask Mira…" field with the mic and send.
public struct AskView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.openPlace) private var openPlace
    @State private var question = ""
    @State private var turns: [Turn] = []
    @State private var editing: EditorTarget?
    @State private var tab: Tab = .ask
    @State private var listening = false
    @State private var shake = 0
    @FocusState private var focused: Bool

    enum Tab: Hashable { case ask, log }
    enum AskLayout { case phone, tabs, stacked, columns }

    /// By device and orientation, as Today does (padP, padL), not by a fixed width: an iPad in
    /// portrait stacks the conversation over the log whatever its size.
    private var askLayout: AskLayout {
        switch miraLayout {
        case .phone: return .phone
        case .mac: return .columns
        case .padL: return .tabs
        case .padP: return .stacked
        }
    }

    struct Turn: Identifiable {
        let id = UUID()
        let question: String
        let at = Date()
        var answer: AskAnswer
        var text: String
        /// The orb and dots show until the answer is ready (at least about a second).
        var thinking = true
        /// The change made from this turn, in the action log, for its inline Undo.
        var logID: UUID?
        /// What happened after the answer: "left it", "That's gone now."
        var note: String?
        /// The change was made as soon as she asked: the reply is its own words, with Undo.
        var actedNow = false
    }

    public init() {}

    public var body: some View {
        let phone = askLayout == .phone
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // iPhone shows the tabs only; iPad and Mac keep the title.
                    if !phone {
                        Text("Ask Mira").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    switch askLayout {
                    case .phone, .tabs:
                        SectionTabs([(Tab.ask, "Ask"), (.log, logCount > 0 && !phone ? "What Mira did · \(logCount)" : "What Mira did")], selection: $tab)
                        // One at a time: the two never fade over each other. The tab is its title,
                        // so the card doesn't say it again (build 14, 5.64).
                        switch tab {
                        case .ask: conversation(card: !phone).id("conv").transition(.identity)
                        case .log: MiraDidCard(max: nil, stacked: phone, titled: false).transition(.identity)
                        }
                    case .stacked:
                        conversation(card: true).id("conv")
                        MiraDidCard(max: tab == .log ? nil : 5, seeAll: { tab = .log })
                    case .columns:
                        HStack(alignment: .top, spacing: 20) {
                            conversation(card: true).id("conv").frame(maxWidth: .infinity)
                            MiraDidCard(max: tab == .log ? nil : 6, stacked: true, seeAll: { tab = .log }).frame(width: 360)
                        }
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(maxWidth: 1180, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .miraPagePadding(miraLayout, top: 20, bottom: phone ? 32 : 80)
            }
            .onChange(of: turns.count) { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
            .onChange(of: turns.last?.thinking) { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
        }
        // iPhone: the chips and the field dock at the bottom, above the tab bar (`sy-ask-dock`).
        .safeAreaInset(edge: .bottom) {
            if phone && tab == .ask {
                VStack(spacing: 8) { chips; composer }
                    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
                    .background(MiraTheme.paper)
            }
        }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $listening) { VoiceCaptureSheet(askMira: { ask($0) }) }
        .sensoryFeedback(.impact(weight: .light), trigger: turns.count)
        .task {
            // Debug launch flag, for screenshots: -MiraAsk "what's due soon?"
            var first = turns.isEmpty ? UserDefaults.standard.string(forKey: "MiraAsk") : nil
            #if DEBUG
            // The prototype's afternoon opens with one question already asked.
            if first == nil, turns.isEmpty, UserDefaults.standard.bool(forKey: "MiraPreviewWorld"),
               !UserDefaults.standard.bool(forKey: "MiraAskEmpty") {
                first = "what's left for the social club?"
            }
            #endif
            if let first { ask(first) }
            takePending()
        }
        .onChange(of: session.pendingQuestion) { takePending() }
        .onChange(of: session.pendingAskLog) { takePending() }
    }

    /// What Mira did's tab count: the rows it shows that can still be undone.
    private var logCount: Int {
        let _ = session.revision
        return session.actionLog.filter { !$0.undone }.count + session.queries.miraDid().count
    }

    @ViewBuilder
    private func conversation(card: Bool) -> some View {
        let inner = VStack(alignment: .leading, spacing: 16) {
            if turns.isEmpty {
                VStack(spacing: 10) {
                    Orb(size: 64, breathes: true)
                    Text("Ask about your own things").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    Text("Your pages, tasks and projects").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 28)
            } else {
                Text("TODAY").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint).frame(maxWidth: .infinity)
                ForEach($turns) { $turn in
                    TurnView(turn: $turn, open: open, go: go, searchInstead: searchInstead)
                }
            }
            if card {
                chips
                composer
            }
        }
        if card {
            inner.padding(22)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
                .miraCardShadow()
        } else {
            inner
        }
    }

    /// iPhone: one row that scrolls, so the dock leaves the conversation its room.
    @ViewBuilder private var chips: some View {
        if askLayout == .phone {
            ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { chipButtons }.padding(.trailing, 24) }
                .trailingFade()
        } else {
            FlowRow(spacing: 8) { chipButtons }
        }
    }

    private var chipButtons: some View {
            ForEach(AskEngine.suggestions.prefix(turns.isEmpty ? 5 : 3), id: \.self) { s in
                Button { ask(s) } label: {
                    HStack(spacing: 6) { Orb(size: 10, breathes: false); Text(s).lineLimit(1) }
                        .font(MiraTheme.Fonts.inter(12.5).weight(.medium)).foregroundStyle(MiraTheme.ink)
                        .padding(.horizontal, 11).frame(minHeight: 30)
                        .background(MiraTheme.chip, in: Capsule())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel(s)
            }
    }

    private var composer: some View {
        let empty = question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 10) {
            Orb(size: 20, breathes: true)
            TextField("Ask Mira…", text: $question)
                .font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .focused($focused).submitLabel(.send).onSubmit { send() }
            Button { listening = true } label: {
                LineIcon(.mic, size: 16).foregroundStyle(MiraTheme.sub).frame(width: 34, height: 34).background(MiraTheme.paper2, in: Circle())
            }
            .buttonStyle(PressScale()).accessibilityLabel("Speak")
            // Dimmed until there's a question; tapping it empty shakes the field (no button does nothing).
            Button { send() } label: {
                LineIcon(.chevR, size: 15).foregroundStyle(MiraTheme.onDark).frame(width: 36, height: 36)
                    .background(MiraTheme.dark.opacity(empty ? 0.35 : 1), in: Circle())
            }
            .buttonStyle(PressScale()).accessibilityLabel("Ask")
            .accessibilityHint(empty ? "Type a question first" : "")
        }
        .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 48)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
        .miraCardShadow()
        .modifier(Shake(amount: CGFloat(shake)))
        .animation(.default, value: shake)
    }

    private func send() {
        if question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { shake += 1; return }
        ask(question)
    }

    private func takePending() {
        // Settings' "What Mira did" opens the list itself (build 13, 3.5).
        if session.pendingAskLog {
            session.pendingAskLog = false
            tab = .log
        }
        guard let q = session.pendingQuestion else { return }
        session.pendingQuestion = nil
        tab = .ask
        ask(q)
    }

    private func ask(_ q: String) {
        let text = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        question = ""
        var engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow(),
                               weekStart: session.weekStart,
                               readsNotes: session.preferences.askReadsNotes, readsPeople: session.preferences.askReadsPeople)
        let connections = self.connections
        engine.calendarEvents = { day in
            calendarEvents(connections, day).map { AskEvent(title: $0.title, startMinute: $0.startMinute, durationMinutes: $0.durationMinutes) }
        }
        engine.planToday = { [session] in PlanMyDay.plan(session, connections) }
        let answer = engine.answer(text)
        var turn = Turn(question: text, answer: answer, text: answer.text)
        // A plain request is done at once, and the reply says what and where, with Undo; no toast
        // over the Ask box (build 14, 5.61–5.63). "Already done today" is the reply's own words.
        if answer.actsNow, let action = answer.action {
            AskView.actNow(action, engine: engine, session: session, turn: &turn)
        }
        withAnimation(MiraTheme.Motion.ease) { turns.append(turn) }
        // Her Claude key words the answer when it's on; else the on-device model; else the rules.
        // The wording happens while the dots show, never after the answer is on screen. Quiet
        // is about reminders only, so it doesn't change how answers are worded (question 16).
        let cloud = session.cloud
        Task {
            let started = ContinuousClock.now
            let w = await AskWording.text(for: answer, question: text, cloud: cloud,
                                          onDevice: { q, f in await AskPhraser.phrase(question: q, facts: f) })
            let waited = ContinuousClock.now - started
            if waited < .milliseconds(900) { try? await Task.sleep(for: .milliseconds(900) - waited) }
            guard let i = turns.firstIndex(where: { $0.id == turn.id }) else { return }
            withAnimation(MiraTheme.Motion.ease) {
                if let w { turns[i].text = w }
                turns[i].thinking = false
            }
        }
    }

    /// Makes a change she asked for straight away. The reply becomes the change's own words
    /// ("Added “milk” to Anytime."), with its Undo beside it; nothing is left to confirm.
    static func actNow(_ action: ProposedAction, engine: AskEngine, session: MiraSession, turn: inout Turn) {
        do {
            let id = try session.performFromAsk(toast: false) { try engine.apply(action, with: $0) }
            turn.logID = id
            turn.actedNow = true
            turn.text = AskView.reply(session.actionLog.first { $0.id == id }?.message ?? "")
            turn.answer.text = turn.text
        } catch DomainError.alreadyDone {
            turn.answer.action = nil
            turn.text = "That’s already done today."
            turn.answer.text = turn.text
        } catch {
            turn.answer.action = nil
            turn.text = "That's gone now."
            turn.answer.text = turn.text
        }
    }

    /// A change's words as Mira's reply: "Added “milk” to Anytime."
    static func reply(_ message: String) -> String {
        message.isEmpty || message.hasSuffix(".") ? message : message + "."
    }

    /// Opens Search with the question filled in.
    private func searchInstead(_ q: String) {
        session.pendingSearch = q
        openPlace(.search)
    }

    /// Every card opens what it names: an item in its editor; a note on its Library page; a
    /// project in Vision; a person or collection in the Library; a thing in its own sheet over its
    /// collection; a habit on its page; a handwritten line on its notebook page.
    private func open(_ doc: SearchDoc) {
        guard let target = session.queries.target(of: doc) else {
            session.toasts.show(message: "That's gone now")
            return
        }
        AskView.open(target, session: session, openPlace: openPlace, edit: { editing = EditorTarget(mode: .edit($0, day: $0.day)) })
    }

    /// Opens the day or list an answer's line or "+27 more" stands for.
    private func go(_ place: AskPlace, _ question: String) {
        switch place {
        case .day(let d) where d == session.today: openPlace(.today)
        case .day(let d): session.opening = .day(d); openPlace(.calendar)
        case .project(let id): session.opening = .project(id); openPlace(.vision)
        case .person(let id): session.opening = .person(id); openPlace(.library)
        case .inbox: openPlace(.inbox)
        case .people: session.opening = .people; openPlace(.library)
        case .habits: session.opening = .habits; openPlace(.vision)
        case .anytime: session.opening = .anytime; openPlace(.vision)
        case .vision: openPlace(.vision)
        case .search: searchInstead(question)
        }
    }

    /// One place that decides where a found thing opens, for Ask and Search alike.
    static func open(_ target: SearchTarget, session: MiraSession, openPlace: (Place) -> Void, edit: (Entry) -> Void) {
        switch target {
        case .entry(let e):
            if e.kind == .note { session.opening = .note(e.id); openPlace(.library) } else { edit(e) }
        case .project(let p): session.opening = .project(p.id); openPlace(.vision)
        case .person(let p): session.opening = .person(p.id); openPlace(.library)
        case .collection(let c): session.opening = .collection(c.id); openPlace(.library)
        case .item(let i): session.opening = .item(i.id); openPlace(.library)
        case .habit(let h): session.opening = .habit(h.id); openPlace(.vision)
        case .page(let p, _): session.opening = .page(p.id); openPlace(.library)
        case .day(let d): session.opening = .day(d); openPlace(.calendar)
        case .list(let l, let line): session.opening = .list(l.id, line: line); openPlace(.library)
        case .routine(let r): session.opening = .routine(r.id); openPlace(.vision)
        case .tracker(let t): session.opening = .tracker(t.id, finish: false); openPlace(.today)
        }
    }
}

/// A small side-to-side shake, for an empty send.
struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 6 * sin(amount * .pi * 4), y: 0))
    }
}

/// Three pencil dots while Mira thinks.
struct ThinkingDots: View {
    @State private var on = false
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { i in
                Circle().fill(MiraTheme.faint).frame(width: 6, height: 6)
                    .opacity(on ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.18), value: on)
            }
        }
        .onAppear { on = true }
        .accessibilityElement()
        .accessibilityLabel("Mira is thinking")
    }
}

/// One question and Mira's answer: the facts marked, where they came from, and a confirm for a change.
struct TurnView: View {
    @Binding var turn: AskView.Turn
    let open: (SearchDoc) -> Void
    let go: (AskPlace, String) -> Void
    let searchInstead: (String) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var showCards = false
    @State private var showFooter = false

    /// Under a sentence, the few things it came from.
    private let maxCards = 3

    /// The rules' own list, with each line opening what it names. A reworded answer is a sentence.
    private var isList: Bool { !turn.answer.rows.isEmpty && turn.text == turn.answer.text }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer(minLength: 40)
                Text(turn.question).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(MiraTheme.chip, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel("You asked: \(turn.question)")
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            if turn.thinking {
                HStack(spacing: 10) { Orb(size: 26, breathes: true); ThinkingDots() }
                    .transition(.opacity)
            } else {
                answer
                    .transition(.opacity.combined(with: .offset(y: 6)))
                    .onAppear {
                        withAnimation(MiraTheme.Motion.ease.delay(0.5)) { showCards = true }
                        withAnimation(MiraTheme.Motion.ease.delay(0.7)) { showFooter = true }
                    }
            }
        }
    }

    private var answer: some View {
        HStack(alignment: .top, spacing: 12) {
            Orb(size: 26, breathes: false).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                if isList { list } else { sentence }
                if let more = turn.answer.more {
                    Button(more.label) { go(more.place, turn.question) }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .opacity(showCards ? 1 : 0)
                }
                planCard
                actionRow
                footer.opacity(showFooter ? 1 : 0)
            }
        }
    }

    /// The count in a sentence, then plain lines: nothing marked, each one opens what it names.
    private var list: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(turn.answer.lead)
                .font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Mira: \(turn.answer.lead)")
            ForEach(Array(turn.answer.rows.enumerated()), id: \.offset) { _, row in
                if row.doc == nil && row.place == nil {
                    line(row).accessibilityElement(children: .ignore).accessibilityLabel(row.text).accessibilityIdentifier("Ask line")
                } else {
                    Button { if let d = row.doc { open(d) } else if let p = row.place { go(p, turn.question) } } label: {
                        line(row).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .miraHover(.wash, radius: 8)
                    .accessibilityLabel(row.text)
                    .accessibilityHint("Opens it")
                    .accessibilityIdentifier("Ask line")
                }
            }
        }
    }

    private func line(_ row: AskRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(MiraTheme.faint).frame(width: 4, height: 4).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
            EmojiTitle(row.text).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                .lineLimit(2).multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
    }

    /// A plain sentence, with what it came from in small cards under it.
    @ViewBuilder
    private var sentence: some View {
        Text(turn.text.contains("• ") ? AttributedString(turn.text) : emphasized(turn.text))
            .font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink).lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Mira: \(turn.text)")
        if !turn.answer.citations.isEmpty {
            FlowRow(spacing: 8) {
                ForEach(turn.answer.citations.prefix(maxCards)) { c in
                    Button { open(c) } label: { SourceCard(doc: c) }.buttonStyle(PressScale())
                }
            }
            .opacity(showCards ? 1 : 0)
            .offset(y: showCards ? 0 : 6)
        }
    }

    /// The same card as Today's Plan my day. It reads the day as it is now, so a turn from this
    /// morning never offers to move something already done.
    @ViewBuilder
    private var planCard: some View {
        if turn.answer.plansDay, turn.logID == nil, turn.note == nil {
            let _ = session.revision
            let _ = connections?.revision
            if let plan = PlanMyDay.plan(session, connections) {
                PlanMyDayContent(plan: plan, today: session.today, move: { choices in
                    let id = PlanMyDay.accept(plan, choices, session)
                    withAnimation(MiraTheme.Motion.ease) { turn.logID = id }
                }, notNow: {
                    withAnimation(MiraTheme.Motion.ease) { turn.note = "left it" }
                })
                .padding(16)
                .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("Plan my day")
            } else {
                Text("Nothing needs to move now.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
        }
    }

    @ViewBuilder
    private var actionRow: some View {
        if let id = turn.logID {
            // The change, with its Undo right here (Ask shows no toast for it, build 14).
            let undone = session.isUndone(id)
            HStack(spacing: 10) {
                // What and where ("Moved “x” to Friday"), not "Done." (build 14, 5.62). A change
                // made at once already says it in the reply, so only its Undo is here.
                if undone || !turn.actedNow {
                    Text(undone ? "Undone." : AskView.reply(session.actionLog.first { $0.id == id }?.message ?? ""))
                        .font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                }
                if undone {
                    Text("undone").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                } else {
                    Button { session.undoLogged(id) } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Undo") } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
        } else if let action = turn.answer.action {
            Text(action.label(queries: session.queries, today: session.today))
                .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
            FlowRow(spacing: 8) {
                if action.asksScope {
                    // As the editor: "Just this one" or "All future".
                    Button("Just this one") { apply(action, scope: .thisDayOnly) }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    Button("All future") { apply(action, scope: .everyTime) }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                } else {
                    Button { apply(action, scope: .thisDayOnly) } label: {
                        HStack(spacing: 5) { LineIcon(.check, size: 12); Text("Do it") }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
                // "Not now" keeps Mira's answer and drops only the change.
                Button("Not now") { withAnimation(MiraTheme.Motion.ease) { turn.answer.action = nil; turn.note = "left it" } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        } else if let note = turn.note {
            Text(note).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text(turn.at.formatted(date: .omitted, time: .shortened)).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
            // Nothing found: a way on to Search, with the question filled in.
            if turn.answer.citations.isEmpty, turn.answer.action == nil, turn.logID == nil, turn.answer.facts.isEmpty, !turn.answer.alreadyDone,
               !turn.answer.plansDay {
                Button { searchInstead(turn.question) } label: { HStack(spacing: 5) { LineIcon(.search, size: 11); Text("Search instead") }.hitArea() }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
    }

    private func apply(_ action: ProposedAction, scope: RepeatScope) {
        let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow())
        do {
            // The turn shows the change and its Undo: no toast over the Ask box (build 14, 5.63).
            let id = try session.performFromAsk(toast: false) { try engine.apply(action, scope: scope, with: $0) }
            withAnimation(MiraTheme.Motion.ease) { turn.logID = id }
        } catch DomainError.alreadyDone {
            turn.answer.action = nil
            turn.note = "already done today"
        } catch {
            // Deleted since the answer: say so in the turn.
            turn.answer.action = nil
            turn.note = "That's gone now."
        }
    }

    /// The progress, dates and times in a sentence, with a highlighter under them.
    private func emphasized(_ text: String) -> AttributedString {
        var a = AttributedString(text)
        let patterns = [#"\b\d+ of \d+\b"#,
                        #"\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]* \d{1,2}\b"#,
                        #"\b\d{1,2}(:\d{2})? ?(AM|PM)\b"#]
        let ns = text as NSString
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]) else { continue }
            for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                guard let r = Range(m.range, in: text), let ar = Range(r, in: a) else { continue }
                a[ar].backgroundColor = MiraTheme.accent2.opacity(0.28)
            }
        }
        return a
    }
}

/// The one mark for each kind of thing, the same in Ask, Search and where it lives (prototype
/// `U.glyph`): ● an event or project, ▢ a task, ≡ a note, a monogram for a person, a cover for a
/// collection thing, a ring for a habit, a pen line for handwriting.
struct ItemMark: View {
    let doc: SearchDoc
    var size: CGFloat = 24
    @Environment(MiraSession.self) private var session

    var body: some View {
        Group {
            switch doc.kind {
            // A project's own mark, not an event's dot (recheck N20): a small diamond.
            case .project: RoundedRectangle(cornerRadius: 1.5).strokeBorder(MiraTheme.ink, lineWidth: 1.4)
                .frame(width: 9, height: 9).rotationEffect(.degrees(45))
            case .item:
                if doc.isEvent { Circle().fill(MiraTheme.ink).frame(width: 7, height: 7) }
                else { RoundedRectangle(cornerRadius: 3).strokeBorder(MiraTheme.ink, lineWidth: 1.3).frame(width: 11, height: 11) }
            case .note:
                VStack(spacing: 2) { ForEach(0..<3) { _ in Rectangle().fill(MiraTheme.ink).frame(width: 10, height: 1.3) } }
            case .person:
                // Their avatar: the emoji their name starts with, else the initial (as in People).
                Text(doc.title.leadingEmoji.map { String($0.prefix(1)) }
                     ?? ThingTitle.lookup(doc.title).first.map { String($0).uppercased() } ?? String(doc.title.prefix(1)))
                    .font(MiraTheme.Fonts.serifItalic(size * 0.5)).foregroundStyle(MiraTheme.sub)
            case .habit: Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.5).frame(width: 10, height: 10)
            case .handwriting: LineIcon(.pencil, size: 12)
            case .date: LineIcon(.calendar, size: 12)
            case .list: LineIcon(.text, size: 12)
            case .routine: LineIcon(.loop, size: 12)
            case .tracker: LineIcon(.data, size: 12)
            case .collection:
                if case .item(let i)? = session.queries.target(of: doc) {
                    CoverView(item: i, width: size * 0.66)
                } else {
                    LineIcon(.book, size: 12)
                }
            }
        }
        .foregroundStyle(MiraTheme.ink)
        .frame(width: size, height: size)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 7))
        .accessibilityHidden(true)
    }
}

/// A source Mira used, as a small card: the mark for what it is, the title and the shared sub line.
struct SourceCard: View {
    let doc: SearchDoc
    @Environment(MiraSession.self) private var session

    var body: some View {
        HStack(spacing: 8) {
            ItemMark(doc: doc)
            VStack(alignment: .leading, spacing: 0) {
                EmojiTitle(doc.title).font(MiraTheme.Fonts.serif(14)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                if !doc.sub.isEmpty {
                    Text(doc.sub).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                }
            }
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 6)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([doc.title, doc.sub].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Opens \(doc.title)")
        .accessibilityAddTraits(.isButton)
    }
}

/// What Mira did: her changes from Ask (each with Undo) and what she filed from your pages
/// (with why, and Undo), as one list, newest first, under a day heading. The same query and
/// the same row fields as Inbox's Mira did.
struct MiraDidCard: View {
    let max: Int?
    /// A narrow card: the words across it, with the time and the button under them.
    var stacked = false
    /// False under the What Mira did tab, which already names it.
    var titled = true
    var seeAll: (() -> Void)? = nil
    @Environment(MiraSession.self) private var session
    /// The full list shows this many at a time.
    @State private var showing = 30

    private enum Row: Identifiable {
        case asked(MiraSession.LoggedAction)
        case filed(MiraAction)
        var id: String {
            switch self {
            case .asked(let l): return "a:\(l.id)"
            case .filed(let a): return "f:\(a.id)"
            }
        }
        var at: Date {
            switch self {
            case .asked(let l): return l.at
            case .filed(let a): return a.at
            }
        }
    }

    var body: some View {
        let _ = session.revision
        let rows = (session.actionLog.map(Row.asked) + session.queries.miraDid().map(Row.filed)).sorted { $0.at > $1.at }
        let shown = Array(rows.prefix(max ?? showing))
        Card {
            if titled { CalCardHead("What Mira did") }
            if rows.isEmpty {
                Text("Nothing yet. When Mira files a page or makes a change you ask for, it shows here with Undo.")
                    .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, r in
                if i == 0 || !Calendar.current.isDate(shown[i - 1].at, inSameDayAs: r.at) {
                    Text(dayHeading(r.at)).font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4)
                        .foregroundStyle(MiraTheme.faint).padding(.top, i == 0 ? 0 : 6)
                        .accessibilityAddTraits(.isHeader)
                }
                switch r {
                case .asked(let l):
                    row(at: l.at, text: l.message, why: l.why, undone: l.undone) {
                        if l.undone {
                            Text("undone").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                        } else {
                            Button { session.undoLogged(l.id) } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Undo") } }
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                                .accessibilityLabel("Undo: \(l.message)")
                        }
                    }
                case .filed(let a):
                    // "Undo", as on every other row: one word for one action (build 14, 5.64).
                    row(at: a.at, text: a.what, why: a.why, undone: false) {
                        Button { session.perform { $0.takeBack(a) } } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Undo") } }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            .accessibilityLabel("Undo: \(a.what)")
                    }
                }
            }
            if max == nil, rows.count > showing {
                Button("+\(rows.count - showing) more") { showing += 60 }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            if let max, rows.count > max, let seeAll {
                Button("See all \(rows.count)", action: seeAll).buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }

    private func dayHeading(_ d: Date) -> String {
        if Calendar.current.isDateInToday(d) { return "TODAY" }
        if Calendar.current.isDateInYesterday(d) { return "YESTERDAY" }
        return d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()).uppercased()
    }

    private func row<T: View>(at: Date, text: String, why: String, undone: Bool, @ViewBuilder trailing: @escaping () -> T) -> some View {
        MiraDidLine(at: at, text: text, why: why, undone: undone, stacked: stacked, trailing: trailing)
    }
}

/// One thing Mira did, here and in Inbox: what, why, when, and its Undo, in two lines so more
/// than six fit (build 14, 5.64). In a narrow card the words take the first line and the time,
/// why and Undo the second.
struct MiraDidLine<T: View>: View {
    let at: Date
    let text: String
    let why: String
    var undone = false
    let stacked: Bool
    @ViewBuilder let trailing: () -> T

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 3) {
                    Text(text).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(undone ? MiraTheme.faint : MiraTheme.ink).strikethrough(undone)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 8) {
                        time
                        if !why.isEmpty { Text(why).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
                        Spacer(minLength: 8)
                        trailing()
                    }
                }
            } else {
                HStack(spacing: 12) { time.frame(minWidth: 64, alignment: .leading); words; Spacer(minLength: 8); trailing() }
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }

    private var time: some View {
        Text(at.formatted(date: .omitted, time: .shortened)).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
            .lineLimit(1).fixedSize()
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(text).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(undone ? MiraTheme.faint : MiraTheme.ink).strikethrough(undone)
                .lineLimit(MiraDidRules.lines(hasWhy: !why.isEmpty))
            if !why.isEmpty { Text(why).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
        }
        .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
    }
}

/// What Mira did's line rules a test can read.
enum MiraDidRules {
    /// Every entry is two lines at most: what, then why (or what alone over two).
    static let most = 2
    /// The lines the words "what" may take beside the time.
    static func lines(hasWhy: Bool) -> Int { hasWhy ? most - 1 : most }
}

/// Rewords a rules answer with the on-device model, when there is one. It is given only the
/// facts the rules found, and told not to add any.
enum AskPhraser {
    static func phrase(question: String, facts: [String]) async -> String? {
        #if canImport(FoundationModels)
        guard SystemLanguageModel.default.isAvailable else { return nil }
        // Lists keep the rules' own words. In testing, the on-device model summed up eight open
        // items as "nothing left to do", so it only rewords single-fact answers.
        guard facts.count == 1 else { return nil }
        // The model writes only the opening sentence. The facts are added back word for word,
        // so it can never drop a time or invent an item.
        let session = LanguageModelSession(instructions: """
            You are Mira, a calm planner talking to the user. Write one short sentence of plain words \
            that answers the question, addressing the user as "you". Do not list the items, and never \
            mention items, times or dates that are not in the facts.
            """)
        let prompt = "Question: \(question)\nFacts:\n" + facts.map { "- \($0)" }.joined(separator: "\n")
        guard let lead = try? await session.respond(to: prompt).content
            .trimmingCharacters(in: .whitespacesAndNewlines), !lead.isEmpty else { return nil }
        return lead + "\n" + facts.map { "• \($0)" }.joined(separator: "\n")
        #else
        return nil
        #endif
    }
}
