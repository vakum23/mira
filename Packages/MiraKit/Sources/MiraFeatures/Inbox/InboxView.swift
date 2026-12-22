import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Inbox (prototype `/inbox`): lines Mira wasn't sure about, each as its own card: not sure how to
/// file (with Mira's guess), a possible duplicate (Merge or Keep both), couldn't read this (type
/// it), couldn't file, an erased line. Beside them, what Mira filed today and the older unsorted
/// lines. On iPhone the top card shows in full with the rest as "next up" rows. Every action has
/// an Undo.
public struct InboxView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @State private var editing: EditorTarget?
    @State private var tab: Tab = .waiting
    /// Each card's open drawer and half-typed words, by entry id, held here so turning the iPad,
    /// resizing the window or switching tabs never wipes them (review 04, UI 9).
    @State private var drawers: [UUID: InboxDrawer] = [:]
    @State private var typed: [UUID: String] = [:]
    /// iPhone: the card brought to the top from "next up", and whether every row shows.
    @State private var top: UUID?
    @State private var showAllNext = false

    enum Tab: Hashable { case waiting, filed, unsorted }
    enum Layout { case wide, portrait, phone }

    public init() {}

    /// The same test as Today: side by side only when wider than tall (review 04, designer 12).
    private var layout: Layout {
        switch miraLayout {
        case .mac, .padL: return .wide
        case .padP: return .portrait
        case .phone: return .phone
        }
    }

    public var body: some View {
        let _ = session.revision
        let today = session.today
        let waiting = session.queries.waitingInbox(today: today)
        let older = session.queries.olderInbox(today: today)
        let count = session.queries.waitingCount(today: today)
        let accept = session.queries.acceptableGuesses(today: today)
        let layout = self.layout
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TitleRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Inbox").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                        // iPhone: the tab carries the count, so the header is only the title.
                        if layout != .phone {
                            Text(count == 0 ? "Nothing waiting" : "\(count) waiting").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                } trailing: {
                    if layout != .phone && accept.count > 1 { acceptAll(accept) }
                }
                switch layout {
                case .wide:
                    // Mac and iPad landscape: the list beside Filed today and Unsorted.
                    HStack(alignment: .top, spacing: 22) {
                        waitingList(waiting).frame(maxWidth: .infinity)
                        VStack(spacing: 18) {
                            FiledTodayCard(hidesWhenEmpty: true); InboxMiraDidCard(); UnsortedCard(entries: older, hidesWhenEmpty: true)
                        }
                        .frame(width: Device.isMac ? 380 : 320)
                    }
                case .portrait:
                    // iPad portrait (padP): Filed today in two columns, then what's waiting, then Unsorted.
                    FiledTodayCard(columns: 2, hidesWhenEmpty: true)
                    InboxMiraDidCard(stacked: false)
                    waitingList(waiting)
                    UnsortedCard(entries: older, hidesWhenEmpty: true)
                case .phone:
                    SectionTabs([(Tab.waiting, count == 0 ? "Waiting" : "Waiting · \(count)"), (.filed, "Filed"), (.unsorted, "Unsorted")], selection: $tab)
                    switch tab {
                    // One at a time: two tabs never fade over each other.
                    case .waiting:
                        VStack(alignment: .leading, spacing: 16) {
                            waitingStack(waiting)
                            if accept.count > 1 { acceptAll(accept) }
                        }
                        .transition(.identity)
                    case .filed: VStack(spacing: 16) { FiledTodayCard(); InboxMiraDidCard() }.transition(.identity)
                    case .unsorted: UnsortedCard(entries: older).transition(.identity)
                    }
                }
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .miraPagePadding(miraLayout, top: 20, bottom: 80)
        }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { EditorSheet(target: $0) }
    }

    private func acceptAll(_ lines: [Entry]) -> some View {
        Button { session.perform { $0.fileAll(lines) } } label: {
            HStack(spacing: 6) { LineIcon(.check, size: 12); Text("Accept every guess") }
        }
        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
    }

    private func card(_ entry: Entry) -> InboxCard {
        InboxCard(entry: entry,
                  drawer: Binding(get: { drawers[entry.id] }, set: { drawers[entry.id] = $0 }),
                  typed: Binding(get: { typed[entry.id] ?? "" }, set: { typed[entry.id] = $0 }),
                  edit: { editing = EditorTarget(mode: .edit(entry, day: entry.day), direct: true) })
    }

    @ViewBuilder
    private func erasedCards() -> some View {
        let erased = session.queries.erasedButOpen()
        if !erased.isEmpty {
            VStack(spacing: 14) {
                ForEach(erased, id: \.line.id) { pair in ErasedCard(line: pair.line, entry: pair.entry) }
            }
        }
    }

    @ViewBuilder
    private func waitingList(_ items: [Entry]) -> some View {
        erasedCards()
        if items.isEmpty && session.queries.erasedButOpen().isEmpty {
            InboxClear()
        } else {
            VStack(spacing: 14) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, entry in
                    card(entry)
                        .miraEntrance(delay: 0.05 + Double(min(i, 6)) * 0.06)
                        .transition(InboxCard.leaving)
                }
            }
            .animation(MiraTheme.Motion.ease, value: items.map(\.id))
        }
    }

    /// iPhone: one card on top with a stacked edge under it, the rest as short "next up" rows that
    /// bring a card to the top, three at first, then "+N more" (prototype `inboxStack`).
    @ViewBuilder
    private func waitingStack(_ items: [Entry]) -> some View {
        erasedCards()
        if items.isEmpty && session.queries.erasedButOpen().isEmpty {
            InboxClear()
        } else if let first = items.first(where: { $0.id == top }) ?? items.first {
            let rest = items.filter { $0.id != first.id }
            let shown = showAllNext ? rest : Array(rest.prefix(3))
            VStack(alignment: .leading, spacing: 12) {
                card(first)
                    .id(first.id)
                    .transition(InboxCard.leaving)
                    .background(alignment: .bottom) {
                        if !rest.isEmpty {
                            RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).fill(MiraTheme.card)
                                .padding(.horizontal, 12).offset(y: 7).miraCardShadow()
                        }
                    }
                if !rest.isEmpty {
                    VStack(spacing: 0) {
                        Text("NEXT UP").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4)
                        ForEach(shown) { e in NextUpRow(entry: e) { top = e.id } }
                        if rest.count > shown.count {
                            Button("+\(rest.count - shown.count) more") { withAnimation(MiraTheme.Motion.ease) { showAllNext = true } }
                                .font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).buttonStyle(.plain)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                        }
                    }
                    .padding(.top, 14)
                }
            }
            .animation(MiraTheme.Motion.ease, value: items.map(\.id))
        }
    }
}

/// An Inbox card's change drawer: what it is, when, and which project.
struct InboxDrawer: Equatable {
    enum As: Hashable { case task, event, note, habit, collection, tracker }
    var kind: As
    /// nil is Anytime (a note has no day; an event can't be Anytime).
    var day: LocalDay?
    var project: Project?
    /// The collection or tracker it goes into, for those two.
    var targetID: UUID? = nil
    /// "New collection…": the name she types for it.
    var newCollection: String? = nil

    static func == (a: InboxDrawer, b: InboxDrawer) -> Bool {
        a.kind == b.kind && a.day == b.day && a.project?.id == b.project?.id && a.targetID == b.targetID
            && a.newCollection == b.newCollection
    }

    var entryKind: EntryKind { kind == .event ? .event : kind == .note ? .note : .task }
    /// A collection or a tracker: no day and no project, just where it goes.
    var goesInto: Bool { kind == .collection || kind == .tracker }
    var label: String {
        switch kind {
        case .task: "task"; case .event: "event"; case .note: "note"; case .habit: "habit"
        case .collection: "collection"; case .tracker: "tracker"
        }
    }
}

/// An Inbox line as a short "next up" row on iPhone: its type and the line, with a ›.
struct NextUpRow: View {
    let entry: Entry
    let bringToTop: () -> Void
    var body: some View {
        Button(action: bringToTop) {
            HStack(spacing: 10) {
                // The line gets the row; what's wrong with it sits above.
                VStack(alignment: .leading, spacing: 2) {
                    Text(InboxCard.kicker(for: entry)).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.1).foregroundStyle(MiraTheme.accentInk)
                        .lineLimit(1)
                    Group {
                        if entry.suggestion == "illegible" { Text("(handwriting)").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
                        else if entry.sourceLine != nil { Text(entry.sourceLine?.shownText ?? entry.title).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.handInk) }
                        else { EmojiTitle(entry.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink) }
                    }
                    .lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                LineIcon(.chevR, size: 13).foregroundStyle(MiraTheme.faint)
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(InboxCard.kicker(for: entry).capitalized): \(entry.title). Bring to the top")
    }
}

/// "Inbox clear": a warm card with a circle that draws itself, then a tick (prototype `.sy-clear`).
struct InboxClear: View {
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().trim(from: 0, to: drawn || reduceMotion ? 1 : 0)
                    .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                TickShape().trim(from: 0, to: drawn || reduceMotion ? 1 : 0)
                    .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .padding(19)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.8), value: drawn)
            }
            .frame(width: 60, height: 60)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.9), value: drawn)
            Text("Inbox clear").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
        }
        // A modest card, not most of the column (QA, iPad landscape).
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28).padding(.horizontal, 20)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
        .onAppear { drawn = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Inbox clear")
    }
}

/// One line to sort, as a card in the way that fits it.
struct InboxCard: View {
    let entry: Entry
    @Binding var drawer: InboxDrawer?
    @Binding var typed: String
    let edit: () -> Void
    @Environment(MiraSession.self) private var session
    @State private var failed = false
    @State private var typing = false

    enum Kind { case notSure, duplicate(Entry), illegible, couldntFile }

    /// Filing slides right and shrinks; the rest just fades (prototype `.sy-filing`).
    static var leaving: AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)),
                    removal: .offset(x: 60).combined(with: .scale(scale: 0.97)).combined(with: .opacity))
    }

    private var kind: Kind {
        if entry.suggestion == "illegible" { return .illegible }
        if let twin = session.queries.duplicate(of: entry, today: session.today) { return .duplicate(twin) }
        if entry.suggestion == nil || entry.suggestion?.isEmpty == true { return .couldntFile }
        return .notSure
    }

    static func kicker(for entry: Entry) -> String {
        if entry.suggestion == "illegible" { return "COULDN’T READ THIS" }
        // A question for her, not an error (recheck N15).
        if entry.suggestion == nil || entry.suggestion?.isEmpty == true { return "WHERE DOES THIS GO?" }
        return "NOT SURE HOW TO FILE"
    }

    var body: some View {
        let kind = self.kind
        VStack(alignment: .leading, spacing: 12) {
            InboxCardTop(label: label(kind), source: InboxSource.of(entry, today: session.today)) {
                let u = session.performQuietly { $0.deleteFromInbox(entry) }
                session.show(u)
            } deleteLabel: { "Delete \(entry.title)" }
            switch kind {
            case .notSure:
                words
                guessRow
                if let why = entry.sourceLine?.marginNote { Text(why).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk) }
                if drawer != nil { drawerView }
                FlowLayout(spacing: 8) { acceptButton; changeButton; editLink }
            case .duplicate(let twin):
                Fits {
                    HStack(spacing: 12) { newBox; Text("≈").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.faint); haveBox(twin) }
                } narrow: {
                    VStack(alignment: .leading, spacing: 8) { newBox; Text("≈").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.faint); haveBox(twin) }
                }
                FlowLayout(spacing: 8) {
                    Button { session.perform { Undo("Merged into \(twin.title)", revert: $0.delete(entry).revert) } } label: { HStack(spacing: 5) { LineIcon(.check, size: 11); Text("Merge") } }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        .accessibilityLabel("Merge \(entry.title) into \(twin.title)")
                    Button("Keep both") { session.perform { Undo("Kept both", revert: $0.file(entry).revert) } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        .accessibilityLabel("Keep both \(entry.title) and \(twin.title)")
                }
            case .illegible:
                InboxScribbleView()
                if typing {
                    // An underline-only field in her hand, as the prototype's `.sy-inkin`.
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        TextField("type what it says", text: $typed)
                            .font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.handInk)
                            .textFieldStyle(.plain)
                            .onSubmit(retype)
                            .padding(.bottom, 4)
                            .overlay(alignment: .bottom) { Rectangle().fill(failed ? MiraTheme.danger : MiraTheme.line).frame(height: 1) }
                        Button("File it", action: retype).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    }
                } else {
                    // As the prototype: "Yes, that" when Mira has a guess, and "Type it"; the ✕ deletes.
                    let guess = session.queries.unreadGuess(for: entry)
                    if let guess { guessLine(guess.label) }
                    FlowLayout(spacing: 8) {
                        if let guess {
                            Button { try? session.perform { try $0.acceptUnread(entry) } } label: {
                                HStack(spacing: 5) { LineIcon(.check, size: 11); Text("Yes, that") }
                            }
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                            .accessibilityLabel("Yes, that: \(guess.words)")
                        }
                        Button { typing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("Type it") } }
                            .buttonStyle(MiraButtonStyle(kind: guess == nil ? .dark : .ghost, small: true))
                            .accessibilityLabel("Type out the line Mira couldn’t read")
                    }
                }
            case .couldntFile:
                words
                if drawer != nil {
                    guessRow
                    drawerView
                    FlowLayout(spacing: 8) { acceptButton; changeButton; editLink }
                } else {
                    // Mira asks, and the answers are right under the question: one tap files it
                    // (UX review, Dec 21: "File it" used to open choices first, then file).
                    // Wraps on a narrow card; the handwriting's lean never cuts its last word (real-data crawl, Dec 21).
                    Text(hint).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    FlowLayout(spacing: 8) {
                        answerButton("Task", .task)
                        answerButton("Event", .event)
                        answerButton("Note", .note)
                        Button(action: openDrawer) { HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("More") }.hitArea(minHeight: HitSize.chip) }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            .accessibilityLabel("More ways to file \(entry.title)")
                        editLink
                    }
                }
            }
        }
        .inboxCardShell(unsure: { if case .notSure = kind { return true }; return false }(), editing: drawer != nil)
        .accessibilityElement(children: .contain)
    }

    private func label(_ kind: Kind) -> String {
        switch kind {
        case .notSure: return "NOT SURE HOW TO FILE"
        case .duplicate: return "POSSIBLE DUPLICATE"
        case .illegible: return "COULDN’T READ THIS"
        case .couldntFile: return "WHERE DOES THIS GO?"
        }
    }

    /// Her line: in her hand and ink when it came from her page, typed otherwise (designer 8).
    @ViewBuilder private var words: some View {
        if let line = entry.sourceLine {
            Text(line.shownText ?? entry.title).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.handInk)
        } else {
            EmojiTitle(entry.title).font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
        }
    }

    private var newBox: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("NEW").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
            if entry.sourceLine != nil {
                Text(entry.title.emojiSpaced).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.handInk)
            } else {
                EmojiTitle(entry.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
    }

    private func haveBox(_ twin: Entry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ALREADY HAVE").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
            HStack(spacing: 6) {
                KindGlyph(GuessChip.glyph(for: twin.kind), size: 11).foregroundStyle(MiraTheme.ink)
                EmojiTitle(twin.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            }
            if let p = twin.project, p.deletedAt == nil { Chip(p.title) }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Mira's question when she has no guess: a person named in it makes it "a note about Maria, or a task?".
    private var hint: String {
        let people = session.queries.people(today: session.today)
        // By the name's words: "🌙 Dad" is written "dad" on a page.
        if let p = people.first(where: { NameMatch.mentions(entry.title, name: ThingTitle.lookup($0.name)) }) {
            return "a note about \(ThingTitle.lookup(p.name)), or a task?"
        }
        return "a task, an event or a note?"
    }

    /// The guess, or what the drawer now says, so the chip and Accept always agree (UI 7).
    private var shownGuess: String? {
        guard let d = drawer else { return entry.suggestion.flatMap { $0.isEmpty ? nil : $0 } }
        if d.goesInto {
            let name = d.kind == .collection ? (d.newCollection.flatMap { $0.isEmpty ? nil : $0 }
                                                ?? session.queries.collections().first { $0.id == d.targetID }?.title)
                                             : session.queries.trackers().first { $0.id == d.targetID }?.name
            return name.map { "\(d.label) · \($0)" } ?? d.label
        }
        var parts = [d.label]
        if d.kind != .note && d.kind != .habit {
            parts.append(d.day.map { Labels.day($0, today: session.today) } ?? (d.kind == .event ? "Today" : "Anytime"))
        }
        if let p = d.project { parts.append(p.title) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var guessRow: some View {
        // Once she changes it, it's hers, not Mira's guess.
        if let g = shownGuess { guessLine(g, mine: drawer != nil && drawer != guessDrawer) }
    }

    private func guessLine(_ g: String, mine: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(mine ? "YOUR PICK" : "MIRA’S GUESS").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                .lineLimit(1).fixedSize()
            GuessChip(g).pop(on: drawer != nil).id(g)
        }
    }

    /// One answer to "a task, an event or a note?": files it as that, on the line's day.
    private func answerButton(_ title: String, _ kind: EntryKind) -> some View {
        Button {
            let day: LocalDay? = kind == .note || entry.isAnytime ? nil : entry.day
            try? session.perform { try $0.fileAs(entry, kind: kind, day: day, project: entry.project) }
        } label: { Text(title).hitArea(minHeight: HitSize.chip) }
        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
        .accessibilityLabel("File \(entry.title) as \(kind == .event ? "an event" : "a " + title.lowercased())")
    }

    /// The drawer as it opens: what Mira guessed. Anything else is her own pick.
    private var guessDrawer: InboxDrawer? {
        guard let s = entry.suggestion, !s.isEmpty else { return nil }
        let g = s.lowercased()
        let kind: InboxDrawer.As = g.hasPrefix("event") ? .event : g.hasPrefix("note") ? .note : g.hasPrefix("habit") ? .habit
            : entry.kind == .event ? .event : entry.kind == .note ? .note : .task
        let day: LocalDay? = entry.isAnytime || g.contains("anytime") ? nil : entry.day
        return InboxDrawer(kind: kind, day: day, project: entry.project)
    }

    private var acceptButton: some View {
        Button {
            if let d = drawer {
                let collection = session.queries.collections().first { $0.id == d.targetID }
                let tracker = session.queries.trackers().first { $0.id == d.targetID }
                // Into a collection or a tracker needs one picked first.
                let newName = d.newCollection?.trimmingCharacters(in: .whitespaces) ?? ""
                if d.kind == .collection && collection == nil && newName.isEmpty || d.kind == .tracker && tracker == nil { return }
                try? session.perform { c in
                    switch d.kind {
                    case .habit: return try c.fileAsHabit(entry)
                    case .collection:
                        if let collection { return try c.fileIntoCollection(entry, collection) }
                        return try c.fileIntoNewCollection(entry, title: newName)
                    case .tracker: return c.logToTracker(entry, tracker!)
                    default: return try c.fileAs(entry, kind: d.entryKind, day: d.day, project: d.project)
                    }
                }
                drawer = nil
            } else {
                session.perform { $0.accept(entry) }
            }
        } label: { HStack(spacing: 5) { LineIcon(.check, size: 11); Text(drawer == nil ? "Accept" : "File it") }.hitArea(minHeight: HitSize.chip) }
            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            .accessibilityLabel("\(drawer == nil ? "Accept" : "File") \(entry.title)")
            .accessibilityIdentifier("Accept")
    }

    private var changeButton: some View {
        Button { if drawer == nil { openDrawer() } else { withAnimation(MiraTheme.Motion.ease) { drawer = nil } } } label: {
            HStack(spacing: 5) { if drawer == nil { LineIcon(.pencil, size: 11) }; Text(drawer == nil ? "Change" : "Close") }
                .hitArea(minHeight: HitSize.chip)
        }
        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
        .accessibilityLabel(drawer == nil ? "Change how \(entry.title) is filed" : "Close")
    }

    /// Opens the drawer set to Mira's guess, so a choice or two is all it takes.
    private func openDrawer() {
        let g = (entry.suggestion ?? "").lowercased()
        let kind: InboxDrawer.As = g.hasPrefix("event") ? .event : g.hasPrefix("note") ? .note : g.hasPrefix("habit") ? .habit
            : entry.kind == .event ? .event : entry.kind == .note ? .note : .task
        let day: LocalDay? = entry.isAnytime || g.contains("anytime") ? nil : entry.day
        withAnimation(MiraTheme.Motion.ease) { drawer = InboxDrawer(kind: kind, day: day, project: entry.project) }
    }

    /// As is a small fixed set, so chips; When is Anytime or the shared day picker; Project is the
    /// shared dropdown of every project (astrid's rules; review 04, designer 6 and UI 3).
    @ViewBuilder private var drawerView: some View {
        let projects = session.queries.projects()
        let collections = session.queries.collections()
        let trackers = session.queries.trackers()
        // Collection and Tracker only when she has one to put it in (UX review W8).
        // Collection always (a new one can be made here); Tracker when she has one.
        let kinds: [InboxDrawer.As] = [.task, .event, .note, .habit, .collection]
            + (trackers.isEmpty ? [] : [.tracker])
        VStack(alignment: .leading, spacing: 10) {
            drawerRow("As") {
                FlowLayout(spacing: 6) {
                    ForEach(kinds, id: \.self) { k in
                        ChipButton(InboxDrawer(kind: k).label.capitalized, isOn: drawer?.kind == k) {
                            if drawer?.kind != k { drawer?.targetID = nil; drawer?.newCollection = nil }
                            drawer?.kind = k
                        }
                    }
                }
            }
            if drawer?.kind == .collection {
                drawerRow("Into") {
                    MiraDropdown("Pick a collection",
                                 options: collections.map { .init(id: $0.id.uuidString, label: $0.title) } + [.init(id: "new", label: "New collection…")],
                                 selection: Binding(get: { drawer?.newCollection != nil ? "new" : drawer?.targetID?.uuidString },
                                                    set: { id in
                                                        if id == "new" { drawer?.targetID = nil; drawer?.newCollection = drawer?.newCollection ?? "" }
                                                        else { drawer?.newCollection = nil; drawer?.targetID = id.flatMap(UUID.init(uuidString:)) }
                                                    }))
                }
                if drawer?.newCollection != nil {
                    drawerRow("Name") {
                        TextField("Albums, Recipes, Places…", text: Binding(get: { drawer?.newCollection ?? "" }, set: { drawer?.newCollection = $0 }))
                            .font(MiraTheme.Fonts.inter(14)).textFieldStyle(.plain)
                            .padding(.horizontal, 10).frame(minHeight: 34)
                            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            if drawer?.kind == .tracker {
                drawerRow("Log on") {
                    MiraDropdown("Pick a tracker", options: trackers.map { .init(id: $0.id.uuidString, label: $0.name) },
                                 selection: Binding(get: { drawer?.targetID?.uuidString }, set: { drawer?.targetID = $0.flatMap(UUID.init(uuidString:)) }))
                }
            }
            if let d = drawer, d.kind != .note && d.kind != .habit && !d.goesInto {
                drawerRow("When") {
                    // An event can't be Anytime: no "Anytime" choice for one (UI 4).
                    DayPicker(day: Binding(get: { drawer?.day }, set: { drawer?.day = $0 }), today: session.today,
                              noneLabel: d.kind == .event ? nil : "Anytime", weekStart: session.weekStart)
                }
            }
            if !projects.isEmpty && drawer?.goesInto != true {
                drawerRow("Project") {
                    MiraDropdown("Pick a project", options: projects.map { .init(id: $0.id.uuidString, label: $0.title) },
                                 selection: Binding(get: { drawer?.project?.id.uuidString },
                                                    set: { id in drawer?.project = projects.first { $0.id.uuidString == id } }),
                                 noneLabel: "None")
                }
            }
        }
        .padding(12)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func drawerRow<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.faint)
            content()
        }
    }

    private var editLink: some View {
        Button("Edit…", action: edit)
            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            .frame(minHeight: 26)
            .accessibilityLabel("Edit \(entry.title)")
    }

    private func retype() {
        do {
            try session.perform { try $0.retype(entry, as: typed) }
            typed = ""
            failed = false
        } catch {
            failed = true
        }
    }
}

extension InboxDrawer {
    init(kind: As) { self.init(kind: kind, day: nil, project: nil) }
}

/// Where a line came from, for the card's source row: her page (with the pencil). Captures from
/// voice, the Watch or typing don't record where they came from yet, so they show no source
/// (review 04, designer 8: the capture origin needs a schema stage, held for the architect).
enum InboxSource {
    static func of(_ entry: Entry, today: LocalDay) -> String? {
        guard let p = entry.sourceLine?.page, let d = LocalDay(iso: p.dayISO) else { return nil }
        if d == today { return "from today’s page" }
        if d.days(until: today) < 7 { return "from \(d.weekdayName)’s page" }
        return "from your page of \(Labels.shortMonthName(d.month)) \(d.day)"
    }
}

/// The top of every Inbox card: the accent-ink kicker, where it came from, and the ✕.
struct InboxCardTop: View {
    let label: String
    let source: String?
    let delete: () -> Void
    let deleteLabel: () -> String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Side by side where both fit whole, else where it came from goes under.
            Fits {
                HStack(spacing: 8) { kicker; from }
            } narrow: {
                VStack(alignment: .leading, spacing: 3) { kicker; from }
            }
            Button(action: delete) {
                LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-14)
            .accessibilityLabel(deleteLabel())
        }
    }

    private var kicker: some View {
        Text(label).font(MiraTheme.Fonts.inter(10.5).weight(.bold)).tracking(1.4).foregroundStyle(MiraTheme.accentInk).lineLimit(1)
    }

    @ViewBuilder private var from: some View {
        if let source {
            HStack(spacing: 4) { LineIcon(.pencil, size: 10); Text(source).lineLimit(1) }
                .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
        }
    }
}

extension View {
    /// The Inbox card's shell (prototype `.sy-ib`): card, a 3 pt bar inset 14 pt (line, or accent-2
    /// for "not sure"), a ring while its drawer is open, and the shared card shadow.
    func inboxCardShell(unsure: Bool, editing: Bool) -> some View {
        self
            .padding(EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                    .fill(unsure ? MiraTheme.accent2 : MiraTheme.line)
                    .frame(width: 3).padding(.vertical, 14)
            }
            .overlay { if editing { RoundedRectangle(cornerRadius: 20).strokeBorder(MiraTheme.accent2, lineWidth: 1.5) } }
            .miraCardShadow()
    }
}

/// The pencil scribble for a line Mira couldn't read, drawn in once (prototype `.sy-scrib.draw`,
/// 1.6 s; it draws even with Reduce Motion, as the prototype's does).
struct InboxScribbleView: View {
    @State private var drawn = false
    var body: some View {
        InboxScribble().trim(from: 0, to: drawn ? 1 : 0)
            .stroke(MiraTheme.handInk, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: 170, height: 30)
            .onAppear { withAnimation(.easeInOut(duration: 1.6)) { drawn = true } }
            .accessibilityElement()
            .accessibilityLabel("Handwriting Mira could not read")
    }
}

/// A pencil scribble for a line Mira couldn't read.
struct InboxScribble: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + 6))
        let n = 9
        for i in 1...n {
            let x = r.minX + r.width * CGFloat(i) / CGFloat(n)
            let y = r.midY + (i % 2 == 0 ? 8 : -10) * (i % 3 == 0 ? 0.6 : 1)
            p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - r.width / CGFloat(n) / 2, y: i % 2 == 0 ? r.minY : r.maxY))
        }
        return p
    }
}

/// "Filed today": a ring of how much of today's sorting is done (filed ÷ filed and waiting, from
/// Queries) with the count, and each line Mira filed, with where it went.
struct FiledTodayCard: View {
    /// iPad portrait: the lines in two columns (`.dev-padP .sy-flist`).
    var columns = 1
    /// Beside the list (Mac, iPad): nothing at all until something is filed or waiting, so a
    /// clear Inbox is one card, not three saying nothing (UX review, Dec 21).
    var hidesWhenEmpty = false
    @Environment(MiraSession.self) private var session
    @State private var showAll = false
    var body: some View {
        let _ = session.revision
        // Lines Parse filed and Inbox lines she filed herself, from one query.
        let filed = session.queries.filedToday(today: session.today)
        let fraction = session.queries.filedTodayFraction(today: session.today)
        if !(hidesWhenEmpty && filed.isEmpty && session.queries.waitingCount(today: session.today) == 0) { card(filed, fraction) }
    }

    private func card(_ filed: [(at: Date, text: String, filedTo: String)], _ fraction: Double) -> some View {
        Card {
            Text("Filed today").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            ZStack {
                Circle().stroke(MiraTheme.line, lineWidth: 5)
                Circle().trim(from: 0, to: fraction).stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    .animation(MiraTheme.Motion.ease, value: fraction)
                VStack(spacing: 0) {
                    Text("\(filed.count)").font(MiraTheme.Fonts.serif(28)).foregroundStyle(MiraTheme.ink)
                    Text("filed").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                }
            }
            .frame(width: 84, height: 84).padding(.vertical, 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(filed.count) filed today")
            if filed.isEmpty {
                Text("Nothing filed yet today.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .top), count: columns), spacing: 0) {
                ForEach(Array(filed.prefix(showAll ? filed.count : 6).enumerated()), id: \.offset) { _, f in
                    HStack(alignment: .top, spacing: 10) {
                        LineIcon(.check, size: 11).foregroundStyle(MiraTheme.faint).padding(.top, 3)
                        VStack(alignment: .leading, spacing: 1) {
                            EmojiTitle(f.text).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Text(f.filedTo).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                        }
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                }
            }
            if filed.count > 6 {
                Button(showAll ? "Show fewer" : "+\(filed.count - 6) more") { showAll.toggle() }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }
}

/// What Mira did on her own this week: what changed, why, and a "Take back" on each.
/// Shows nothing until she has done something.
struct InboxMiraDidCard: View {
    /// Only iPad portrait has the width for one row each.
    var stacked = true
    @Environment(MiraSession.self) private var session
    @State private var showAll = false
    var body: some View {
        let _ = session.revision
        let did = session.queries.miraDid()
        if !did.isEmpty {
            Card {
                // The same rows as Ask's What Mira did.
                TitleRow {
                    Text("Mira did").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                } trailing: {
                    Text("this week").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                }
                ForEach(showAll ? did : Array(did.prefix(5))) { a in MiraDidRow(action: a, stacked: stacked) }
                if did.count > 5 {
                    Button(showAll ? "Show fewer" : "Show all \(did.count)") { showAll.toggle() }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
            }
        }
    }
}

/// One thing Mira did: when, what, why, and a ghost "Take back" with the undo icon, as Ask draws it.
struct MiraDidRow: View {
    let action: MiraAction
    let stacked: Bool
    @Environment(MiraSession.self) private var session
    var body: some View {
        MiraDidLine(at: action.at, text: action.what, why: action.why, stacked: stacked) {
            Button { session.perform { $0.takeBack(action) } } label: { HStack(spacing: 4) { LineIcon(.undo, size: 11); Text("Take back") } }
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                .accessibilityLabel("Take back: \(action.what)")
        }
    }
}

/// Older lines still waiting, with how long, "File these" (folds them into the Unsorted note),
/// and the note's last lines on ruled paper.
struct UnsortedCard: View {
    let entries: [Entry]
    /// Under or beside the list: nothing when nothing older waits and there's no Unsorted note.
    var hidesWhenEmpty = false
    @Environment(MiraSession.self) private var session
    @State private var opening: EditorTarget?
    @State private var showAll = false
    var body: some View {
        let note = session.queries.unsortedNote()
        if !(hidesWhenEmpty && entries.isEmpty && note == nil) { card(note) }
    }

    private func card(_ note: Entry?) -> some View {
        Card {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Unsorted").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                if !entries.isEmpty { Text("\(entries.count) older").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint) }
            }
            if entries.isEmpty && note == nil {
                Text("Nothing older is waiting.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            VStack(spacing: 0) {
                ForEach(showAll ? entries : Array(entries.prefix(6))) { e in
                    let days = LocalDay(e.createdAt).days(until: session.today)
                    TitleRow {
                        if e.sourceLine != nil {
                            Text(e.sourceLine?.shownText ?? e.title).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.handInk).lineLimit(2)
                        } else {
                            EmojiTitle(e.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                        }
                    } trailing: {
                        Text(days == 1 ? "1 day" : "\(days) days").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                            .lineLimit(1).fixedSize()
                    }
                    .padding(.vertical, 3)
                    .transition(.asymmetric(insertion: .opacity, removal: .offset(y: 12).combined(with: .opacity)))
                }
            }
            .animation(MiraTheme.Motion.ease, value: entries.map(\.id))
            if entries.count > 6 {
                Button(showAll ? "Show fewer" : "+\(entries.count - 6) more") { showAll.toggle() }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            if !entries.isEmpty {
                Button("File these") { withAnimation(MiraTheme.Motion.ease) { session.perform { $0.foldIntoUnsorted(entries) } } }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    .accessibilityLabel("Fold \(entries.count) older lines into the Unsorted note")
            }
            if let note {
                let lines = note.body.split(separator: "\n").map(String.init).suffix(4)
                Button { opening = EditorTarget(mode: .edit(note, day: nil)) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 5) { LineIcon(.book, size: 11); Text("UNSORTED NOTE").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2) }
                            .foregroundStyle(MiraTheme.faint).padding(.bottom, 4)
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                            Text(l).font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.handInk).lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 26, alignment: .bottomLeading)
                                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
                        }
                    }
                    .padding(EdgeInsets(top: 12, leading: 22, bottom: 12, trailing: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .leading) { Rectangle().fill(MiraTheme.margin.opacity(0.6)).frame(width: 1).padding(.leading, 12) }
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Unsorted note, \(note.body.split(separator: "\n").count) lines")
            }
        }
        .sheet(item: $opening) { EditorSheet(target: $0) }
    }
}

/// A line erased from its page whose thing is still open: did the erasing mean the thing too?
/// The same shell as every Inbox card (prototype `ib` erased).
struct ErasedCard: View {
    let line: CaptureLine
    let entry: Entry
    @Environment(MiraSession.self) private var session

    var body: some View {
        let word = entry.kind.label.lowercased()
        VStack(alignment: .leading, spacing: 12) {
            InboxCardTop(label: "ERASED LINE", source: line.page.flatMap { p in LocalDay(iso: p.dayISO).map { d in
                d == session.today ? "from today’s page" : "from \(d.weekdayName)’s page" } }) {
                session.perform { $0.resolveErased(line, keep: true) }
            } deleteLabel: { "Stop asking about \(entry.title)" }
            Text(line.text.isEmpty ? entry.title : line.text).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                .strikethrough(color: MiraTheme.pencil)
            Text("This was erased from your page. Delete its \(word) too?")
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            FlowLayout(spacing: 8) {
                Button("Keep the \(word)") { session.perform { $0.resolveErased(line, keep: true) } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    .accessibilityLabel("Keep \(entry.title)")
                Button("Delete the \(word)") { session.perform { $0.resolveErased(line, keep: false) } }
                    .buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                    .accessibilityLabel("Delete \(entry.title)")
            }
        }
        .inboxCardShell(unsure: false, editing: false)
    }
}
