import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Ask Mira: questions about your plans, answered from your own data with citations.
/// Changes are offered with a confirm, and every change lands in Mira's action log with Undo.
public struct AskView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var question = ""
    @State private var turns: [Turn] = []
    @State private var thinking = false
    @State private var editing: EditorTarget?
    @State private var showLog = false

    struct Turn: Identifiable {
        let id = UUID()
        let question: String
        var answer: AskAnswer
        var text: String
        var done = false
    }

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 12) {
                            Orb(size: 40)
                            Text("Ask Mira").font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                            Spacer()
                            if !session.actionLog.isEmpty {
                                Button("Mira's changes") { showLog = true }
                                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            }
                        }
                        if turns.isEmpty {
                            FlowLayout(spacing: 8, rowSpacing: 8) {
                                ForEach(AskEngine.suggestions, id: \.self) { s in
                                    ChipButton(s) { ask(s) }
                                }
                            }
                        }
                        ForEach($turns) { $turn in
                            TurnView(turn: $turn, open: open)
                                .id(turn.id)
                        }
                        if thinking {
                            Text("Thinking…").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                        }
                    }
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, sizeClass == .compact ? 16 : 28)
                    .padding(.vertical, 20)
                }
                .onChange(of: turns.count) { if let last = turns.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } } }
            }
            HStack(spacing: 8) {
                PlainField(placeholder: "Ask about your day, projects or people", text: $question, submit: { ask(question) })
                Button { ask(question) } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(MiraTheme.onDark)
                        .frame(width: 36, height: 36)
                        .background(MiraTheme.dark, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Ask")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(MiraTheme.paper2)
        }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $showLog) { ActionLogSheet() }
    }

    private func ask(_ q: String) {
        let text = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        question = ""
        let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow(),
                               weekStart: session.weekStart)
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

    private func open(_ doc: SearchDoc) {
        guard let target = session.queries.target(of: doc) else { return }
        if case .entry(let e) = target { editing = EditorTarget(mode: .edit(e, day: e.day)) }
    }
}

/// One question and Mira's answer, with citations and a confirm for any change.
struct TurnView: View {
    @Binding var turn: AskView.Turn
    let open: (SearchDoc) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turn.question)
                .font(MiraTheme.Fonts.bodyStrong)
                .foregroundStyle(MiraTheme.ink)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Card(warm: true) {
                Text(turn.text).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !turn.answer.citations.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(turn.answer.citations) { c in
                            ChipButton(c.title) { open(c) }
                        }
                    }
                }
                if let action = turn.answer.action {
                    let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow())
                    if turn.done {
                        Text("Done.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                    } else {
                        Text(action.label(queries: session.queries, today: session.today))
                            .font(MiraTheme.Fonts.calloutStrong).foregroundStyle(MiraTheme.accentInk)
                        HStack(spacing: 8) {
                            Button("Do it") {
                                if (try? session.performFromAsk({ try engine.apply(action, with: $0) })) != nil { turn.done = true }
                            }
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                            Button("No thanks") { turn.answer.action = nil; turn.text = "Okay, I left it." }
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        }
                    }
                }
            }
        }
    }
}

/// Everything Ask Mira changed this session, each with Undo.
struct ActionLogSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mira's changes").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            if session.actionLog.isEmpty {
                Text("Nothing yet.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            ForEach(session.actionLog, id: \.id) { entry in
                HStack {
                    Text(entry.message).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Button("Undo") { session.undoLogged(entry.id) }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
            Spacer()
            Button("Close") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .background(MiraTheme.paper)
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
