import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Ask Mira (prototype `/ask`): Ask · What Mira did. The conversation sits in one card: a TODAY
/// divider, her question on the right, Mira's answer beside her orb with the key facts marked, the
/// sources it came from, suggestion chips and the "Ask Mira…" field with the mic and send.
public struct AskView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var question = ""
    @State private var turns: [Turn] = []
    @State private var thinking = false
    @State private var editing: EditorTarget?
    @State private var tab: Tab = .ask
    @State private var width: CGFloat = 1000
    @FocusState private var focused: Bool

    enum Tab: Hashable { case ask, log }
    enum AskLayout { case tabs, stacked, columns }

    private var askLayout: AskLayout {
        if sizeClass == .compact { return .tabs }
        if Device.isMac { return width >= 900 ? .columns : .stacked }
        return width >= 900 ? .tabs : .stacked
    }
    @State private var listening = false

    struct Turn: Identifiable {
        let id = UUID()
        let question: String
        let at = Date()
        var answer: AskAnswer
        var text: String
        var done = false
    }

    public init() {}

    public var body: some View {
        let done = session.actionLog.filter { !$0.undone }.count
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Ask Mira").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                    // As the prototype: iPhone and iPad landscape use tabs; iPad portrait stacks the
                    // conversation over the last five things Mira did; the Mac puts them side by side.
                    switch askLayout {
                    case .tabs:
                        SectionTabs([(Tab.ask, "Ask"), (.log, done > 0 && sizeClass != .compact ? "What Mira did · \(done)" : "What Mira did")], selection: $tab)
                        switch tab {
                        case .ask: conversation.id("conv")
                        case .log: MiraDidCard(max: nil)
                        }
                    case .stacked:
                        conversation.id("conv")
                        MiraDidCard(max: 5)
                    case .columns:
                        HStack(alignment: .top, spacing: 20) {
                            conversation.id("conv").frame(maxWidth: .infinity)
                            MiraDidCard(max: 6).frame(width: 360)
                        }
                    }
                }
                .frame(maxWidth: 1180, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, sizeClass == .compact ? 16 : 28)
                .padding(.vertical, 20)
                .padding(.bottom, 60)
            }
            .onChange(of: turns.count) { withAnimation { proxy.scrollTo("conv", anchor: .bottom) } }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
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
    }

    private var conversation: some View {
        VStack(alignment: .leading, spacing: 16) {
            if turns.isEmpty {
                VStack(spacing: 10) {
                    Orb(size: 64, breathes: true)
                    Text("Ask about your own things").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    Text("Your pages, tasks and projects").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 28)
            } else {
                Text("TODAY").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint).frame(maxWidth: .infinity)
                ForEach($turns) { $turn in TurnView(turn: $turn, open: open) }
                if thinking {
                    HStack(spacing: 10) { Orb(size: 26, breathes: true); ThinkingDots() }
                }
            }
            FlowRow(spacing: 8) {
                ForEach(AskEngine.suggestions.prefix(turns.isEmpty ? 5 : 3), id: \.self) { s in
                    Button { ask(s) } label: {
                        HStack(spacing: 6) { Orb(size: 10, breathes: false); Text(s) }
                            .font(MiraTheme.Fonts.inter(12.5).weight(.medium)).foregroundStyle(MiraTheme.ink)
                            .padding(.horizontal, 11).frame(height: 30)
                            .background(MiraTheme.chip, in: Capsule())
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel(s)
                }
            }
            composer
        }
        .padding(22)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 14, y: 8)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            Orb(size: 20, breathes: true)
            TextField("Ask Mira…", text: $question)
                .font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .focused($focused).submitLabel(.send).onSubmit { ask(question) }
            Button { listening = true } label: {
                LineIcon(.mic, size: 16).foregroundStyle(MiraTheme.sub).frame(width: 34, height: 34).background(MiraTheme.paper2, in: Circle())
            }
            .buttonStyle(PressScale()).accessibilityLabel("Speak")
            Button { ask(question) } label: {
                LineIcon(.chevR, size: 15).foregroundStyle(MiraTheme.onDark).frame(width: 36, height: 36).background(MiraTheme.dark, in: Circle())
            }
            .buttonStyle(PressScale()).accessibilityLabel("Ask")
        }
        .padding(.leading, 14).padding(.trailing, 6).frame(height: 48)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 8, y: 4)
    }

    private func takePending() {
        guard let q = session.pendingQuestion else { return }
        session.pendingQuestion = nil
        tab = .ask
        ask(q)
    }

    private func ask(_ q: String) {
        let text = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        question = ""
        let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow(),
                               weekStart: session.weekStart,
                               readsNotes: session.preferences.askReadsNotes, readsPeople: session.preferences.askReadsPeople)
        let answer = engine.answer(text)
        let turn = Turn(question: text, answer: answer, text: answer.text)
        turns.append(turn)
        guard answer.action == nil, !answer.facts.isEmpty, session.preferences.proactivity != .quiet else { return }
        thinking = true
        Task {
            if let phrased = await AskPhraser.phrase(question: text, facts: answer.facts),
               let i = turns.firstIndex(where: { $0.id == turn.id }) {
                turns[i].text = phrased
            }
            thinking = false
        }
    }

    /// Every card opens what it names: an item in its editor; a project in Vision; a person,
    /// a collection or something in one in the Library (sweep 5).
    private func open(_ doc: SearchDoc) {
        guard let target = session.queries.target(of: doc) else { return }
        switch target {
        case .entry(let e): editing = EditorTarget(mode: .edit(e, day: e.day))
        case .project(let p): session.opening = .project(p.id); openPlace(.vision)
        case .person(let p): session.opening = .person(p.id); openPlace(.library)
        case .collection(let c): session.opening = .collection(c.id); openPlace(.library)
        case .item(let i):
            if let c = i.collection { session.opening = .collection(c.id) }
            openPlace(.library)
        }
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
        .accessibilityLabel("Thinking…")
    }
}

/// One question and Mira's answer: the facts marked, where they came from, and a confirm for a change.
struct TurnView: View {
    @Binding var turn: AskView.Turn
    let open: (SearchDoc) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer(minLength: 80)
                Text(turn.question).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(MiraTheme.chip, in: RoundedRectangle(cornerRadius: 16))
            }
            HStack(alignment: .top, spacing: 12) {
                Orb(size: 26, breathes: false)
                VStack(alignment: .leading, spacing: 10) {
                    Text(emphasized(turn.text, terms: turn.answer.citations.map(\.title)))
                        .font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                    if !turn.answer.citations.isEmpty {
                        FlowRow(spacing: 8) {
                            Text("FROM").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                            ForEach(turn.answer.citations.prefix(4)) { c in
                                Button { open(c) } label: { SourceCard(doc: c) }.buttonStyle(PressScale())
                            }
                        }
                    }
                    if let action = turn.answer.action {
                        let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow())
                        if turn.done {
                            Text("Done. You can undo it from What Mira did.").font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.pencil)
                        } else {
                            Text(action.label(queries: session.queries, today: session.today))
                                .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                            HStack(spacing: 8) {
                                Button { if (try? session.performFromAsk({ try engine.apply(action, with: $0) })) != nil { turn.done = true } } label: {
                                    HStack(spacing: 5) { LineIcon(.check, size: 12); Text("Do it") }
                                }
                                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                                Button("Not now") { turn.answer.action = nil; turn.text = "Okay, I left it." }
                                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            }
                        }
                    }
                    Text(turn.at.formatted(date: .omitted, time: .shortened)).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                }
            }
        }
    }

    /// Numbers, dates, times and the names of what it cites, in bold with a highlighter under them.
    private func emphasized(_ text: String, terms: [String]) -> AttributedString {
        var a = AttributedString(text)
        let patterns = [#"\b\d+ of \d+\b"#,
                        #"\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]* \d{1,2}\b"#,
                        #"\b\d{1,2}(:\d{2})? ?(AM|PM)\b"#] + terms.filter { $0.count > 3 }.map { NSRegularExpression.escapedPattern(for: $0) }
        let ns = text as NSString
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]) else { continue }
            for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                guard let r = Range(m.range, in: text), let ar = Range(r, in: a) else { continue }
                a[ar].font = MiraTheme.Fonts.serif(16.5).weight(.semibold)
                a[ar].backgroundColor = MiraTheme.accent2.opacity(0.28)
            }
        }
        return a
    }
}

/// A source Mira used, as a small card: an icon for what it is, the title and a line under it.
struct SourceCard: View {
    let doc: SearchDoc
    @Environment(MiraSession.self) private var session

    /// A book or film in a collection says where it lives ("in Books"), not "collection".
    private var itemPlace: String {
        if case .item(let i)? = session.queries.target(of: doc), let c = i.collection { return "in \(c.title)" }
        return "in your Library"
    }
    var body: some View {
        HStack(spacing: 8) {
            Group {
                switch doc.kind {
                case .project: Circle().fill(MiraTheme.ink).frame(width: 6, height: 6)
                case .note: LineIcon(.book, size: 12)
                case .person: LineIcon(.person, size: 12)
                default: RoundedRectangle(cornerRadius: 3).strokeBorder(MiraTheme.ink, lineWidth: 1.3).frame(width: 11, height: 11)
                }
            }
            .foregroundStyle(MiraTheme.ink)
            .frame(width: 24, height: 24).background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 0) {
                Text(doc.title).font(MiraTheme.Fonts.serif(14)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                Text(sub).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
            }
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 6)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
    }
    private var sub: String {
        let today = session.today
        switch doc.kind {
        case .note: return ["note", doc.day.map { "\(Labels.shortMonthName($0.month)) \($0.day)" }].compactMap { $0 }.joined(separator: " · ")
        case .project: return "project"
        case .person: return "person"
        case .collection: return doc.id.hasPrefix("i:") ? itemPlace : "collection"
        case .item: return doc.day.map { Labels.day($0, today: today).lowercased() } ?? "anytime"
        }
    }
}

/// What Mira did: her changes from Ask (each with Undo) and what she filed from your pages.
struct MiraDidCard: View {
    let max: Int?
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        // What she filed from pages and voice, each with why and a Take back that lasts.
        let filings = session.queries.miraDid(since: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
        Card {
            CalCardHead("What Mira did")
            if session.actionLog.isEmpty && filings.isEmpty {
                Text("Nothing yet. When Mira files a page or makes a change you ask for, it shows here with Undo.")
                    .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(session.actionLog.prefix(max ?? .max)) { l in
                row(at: l.at, text: l.message, undone: l.undone) {
                    if l.undone {
                        Text("undone").font(MiraTheme.Fonts.hand(16)).foregroundStyle(MiraTheme.pencil)
                    } else {
                        Button { session.undoLogged(l.id) } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Undo") } }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
            }
            ForEach(Array(filings.prefix(Swift.max(0, (max ?? .max) - session.actionLog.count)))) { a in
                row(at: a.at, text: a.what, undone: false) {
                    Button { session.perform { $0.takeBack(a) } } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Take back") } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
        }
    }

    private func row<T: View>(at: Date, text: String, undone: Bool, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 12) {
            Text(at.formatted(date: .omitted, time: .shortened)).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint).frame(width: 64, alignment: .leading)
            Text(text).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(undone ? MiraTheme.faint : MiraTheme.ink).strikethrough(undone).lineLimit(2)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 7)
        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }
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
