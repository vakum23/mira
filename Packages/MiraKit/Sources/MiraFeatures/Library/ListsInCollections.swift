import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// Build 13: lists live in Library › Collections, under the collections, on iPhone, iPad and Mac
// (they were Calendar › Year › Lists). They stay plain tick-off lists: tap a line's box to tick
// it, tap its words to change them. The page's + makes a list; held, it offers a collection.

/// The Lists part of the Collections page: a card of her lists in her order, each opening its
/// page, with how much is done. Drag a row, or Move up / Move down, to reorder.
struct ListsShelf: View {
    let open: (MasterList) -> Void
    /// The page's + asked for a new list: its name field shows at the top of the card.
    @Binding var naming: Bool
    @Environment(MiraSession.self) private var session
    @State private var newTitle = ""
    @State private var titleFailed = false
    @State private var showAll = false
    @FocusState private var nameFocused: Bool

    /// Lists come first on the page, five of them, then "N more" (build 14, 5.80).
    static let shownFirst = 5
    /// A list row: compact, still a full tap tall.
    static let rowHeight: CGFloat = 48

    /// How many rows show, and how many wait behind "N more".
    static func shown(_ count: Int, all: Bool) -> (rows: Int, more: Int) {
        all || count <= shownFirst ? (count, 0) : (shownFirst, count - shownFirst)
    }

    var body: some View {
        let _ = session.revision
        let lists = session.queries.masterLists()
        let cut = Self.shown(lists.count, all: showAll)
        let shown = Array(lists.prefix(cut.rows))
        VStack(alignment: .leading, spacing: 10) {
            ListsHeading(title: "Lists", count: lists.count)
            if lists.isEmpty && !naming { EmptyShelf(.lists) { naming = true } }
            if naming || !lists.isEmpty {
                VStack(spacing: 0) {
                    if naming { nameRow.edgeRule(.bottom, when: !lists.isEmpty) }
                    ForEach(shown) { l in
                        row(l, lists)
                            .edgeRule(.bottom, when: l.id != shown.last?.id || cut.more > 0)
                    }
                    if cut.more > 0 || showAll && lists.count > Self.shownFirst {
                        Button(showAll ? "Show fewer" : "\(cut.more) more") { showAll.toggle() }
                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                            .frame(maxWidth: .infinity, minHeight: HitSize.full, alignment: .leading)
                            .accessibilityLabel(showAll ? "Show fewer lists" : "\(cut.more) more lists")
                    }
                }
                .padding(.horizontal, 14)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
                .miraCardShadow()
            }
        }
    }

    private func row(_ l: MasterList, _ all: [MasterList]) -> some View {
        let left = session.queries.linesLeft(in: l).words
        let moves = listMoves(session, all, l) { $0.moveList($1, in: $2, before: $3) }
        return Button { open(l) } label: {
            HStack(spacing: 12) {
                ListBadge(title: l.title)
                VStack(alignment: .leading, spacing: 1) {
                    Text(l.title.withoutLeadingEmoji).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(3).multilineTextAlignment(.leading)
                    if !left.isEmpty {
                        Text(left).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint).quietWords()
                    }
                }
                Spacer(minLength: 6)
                LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
            }
            .frame(minHeight: Self.rowHeight)
            .miraHover(.wash, radius: 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.title)
        .accessibilityValue(left)
        .accessibilityHint("Opens the list")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(l) }
        .reorderable("mira.list:", id: l.id.uuidString, moves: moves, menu: false) { id in
            listDrop(session, all, id: id, idOf: { $0.id }, before: l) { $0.moveList($1, in: $2, before: $3) }
        }
        .contextMenu {
            ReorderMenuItems(moves)
            Button("Delete list", role: .destructive) { session.perform { $0.delete(l) } }
        }
        .accessibilityAction(named: "Delete list") { session.perform { $0.delete(l) } }
    }

    private var nameRow: some View {
        HStack(spacing: 10) {
            ListBadge(title: newTitle)
            TitleField("Name this list", text: $newTitle, submit: addList)
                .font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                .textFieldStyle(.plain)
                .focused($nameFocused)
                .shake(when: titleFailed)
            Button("Cancel") { naming = false; newTitle = ""; titleFailed = false }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            Button("Add", action: addList).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        .frame(minHeight: Self.rowHeight)
        .onAppear { nameFocused = true }
    }

    private func addList() {
        do {
            var made: MasterList?
            try session.perform { c in
                let (l, undo) = try c.addList(newTitle)
                made = l
                return undo
            }
            newTitle = ""
            titleFailed = false
            naming = false
            // Straight in, to write its first lines.
            if let made { open(made) }
        } catch {
            titleFailed = true
        }
    }
}

/// "Lists · 4": a part of the Collections page.
struct ListsHeading: View {
    let title: String
    let count: Int
    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
            if count > 0 { Text("· \(count)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A list's small square: the emoji its name starts with, else a few lines.
struct ListBadge: View {
    static let badge: CGFloat = 36
    let title: String
    var body: some View {
        Group {
            if let e = title.leadingEmoji { Text(String(e.prefix(1))).font(.system(size: 18)) } else { LineIcon(.list, size: 15).foregroundStyle(MiraTheme.sub) }
        }
        .frame(width: Self.badge, height: Self.badge)
        .background(MiraTheme.chip, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

/// One list, opened: its name to change, how much is done, then its lines, each with a box to
/// tick and words to change in place, and a line to write the next one. The menu clears the
/// ticked lines (a shopping list after the shop) or unticks them all (a packing list to use again).
///
/// Writing (build 14, 5.24 to 5.28): tapping a line only puts the cursor in its words. Return
/// saves the line and opens an empty one right under it (on the last line, "Add a line"); Return
/// on an empty line finishes. A line left empty is deleted, with Undo, and Backspace in an empty
/// line deletes it and goes to the end of the line above. A line's other actions are on a press
/// and hold, and a swipe left deletes it.
struct ListPage: View {
    let list: MasterList
    /// The line a search opened it at: scrolled to and marked for a moment.
    var line: Int?
    /// Bumped by the page's +: the cursor goes to the new line.
    var addRequest: Int = 0
    @Environment(MiraSession.self) private var session
    @State private var title = ""
    @State private var newLine = ""
    @State private var edits: [Int: String] = [:]
    @State private var marked: Int?
    /// The empty line Return opened, under this line (-1: at the top), and what's written in it.
    @State private var opened: Int?
    @State private var draft = ""
    @FocusState private var focus: Field?

    enum Field: Hashable { case title, line(Int), opened, add }

    var body: some View {
        let _ = session.revision
        let left = session.queries.linesLeft(in: list)
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TitleField("Name this list", text: $title, submit: { focus = nil; rename() })
                        .font(MiraTheme.Fonts.serifItalic(30)).foregroundStyle(MiraTheme.ink)
                        .textFieldStyle(.plain)
                        .focused($focus, equals: .title)
                        .accessibilityLabel("List name")
                    MiraMenu {
                        Button("Clear ticked") { session.perform { $0.clearTicked(of: list) } }.disabled(left.done == 0)
                        Button("Untick all") { session.perform { $0.untickAll(of: list) } }.disabled(left.done == 0)
                        Button("Delete list", role: .destructive) { session.perform { $0.delete(list) } }
                    } label: {
                        MoreDots()
                    }
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel("List actions")
                }
                if !left.words.isEmpty {
                    Text(left.words).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.faint)
                }
                VStack(spacing: 0) {
                    ForEach(ListSlot.slots(lines: list.lines.count, opened: opened), id: \.self) { slot in
                        switch slot {
                        case .line(let index): lineRow(index, list.lines[index]).id(Self.lineID(index))
                        case .opened: openedRow.id(Self.openedID)
                        }
                    }
                    HStack(spacing: 4) {
                        Color.clear.frame(width: HitSize.full, height: MiraTheme.Metrics.hairline)
                        // Wraps as it grows; Return still adds the line (build 14 review, 5.99).
                        TextField("Add a line", text: ReturnKey.binding(EmptyLineKey.binding($newLine, armed: focus == .add, backspace: backspaceInAdd),
                                                                         onReturn: addLine), axis: .vertical)
                            .font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                            .textFieldStyle(.plain)
                            .focused($focus, equals: .add)
                            .submitLabel(.return)
                            .onSubmit(addLine)
                    }
                    .frame(minHeight: 48)
                    .reorderEnd(linePrefix) { moveLine(from: $0, before: nil) }
                    .id(Self.addID)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
                .miraCardShadow()
            }
            .task(id: line) {
                guard let line, list.lines.indices.contains(line) else { return }
                // After the page has settled at its top, go to the line and mark it a moment.
                try? await Task.sleep(for: .milliseconds(250))
                withAnimation(MiraTheme.Motion.ease) { proxy.scrollTo(Self.lineID(line), anchor: .center); marked = line }
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(MiraTheme.Motion.ease) { marked = nil }
            }
            // A tap on the page away from the lines leaves the line being written: an empty open
            // line closes, words are saved (build 14 review).
            .background(Color.clear.contentShape(Rectangle()).onTapGesture { focus = nil })
            .onChange(of: addRequest) {
                focus = .add
                withAnimation(MiraTheme.Motion.ease) { proxy.scrollTo(Self.addID, anchor: .center) }
            }
            .onChange(of: focus) { old, new in
                // Leaving a field saves it.
                if old == .title { rename() }
                if case .line(let i)? = old { saveLine(i, next: new) }
                if old == .opened, new != .opened { saveOpened(next: new) }
                // Leaving "Add a line" with words in it adds them, as the opened line does; the
                // cursor stays where she went (build 14: Done lost the words).
                if old == .add, new != .add { saveNewLine() }
                // What's being written stays clear of the keyboard and its bar (5.28).
                if let id = Self.scrollID(focus) {
                    withAnimation(MiraTheme.Motion.ease) { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
        .onAppear { title = list.title }
        // A new, empty list opens with the cursor in its first line (build 14, 5.43).
        .task { if list.lines.isEmpty { try? await Task.sleep(for: .milliseconds(300)); focus = .add } }
        .onChange(of: list.title) { _, t in if focus != .title { title = t } }
    }

    static func lineID(_ index: Int) -> String { "list-line-\(index)" }
    static let openedID = "list-opened"
    static let addID = "list-add"

    static func scrollID(_ field: Field?) -> String? {
        switch field {
        case .line(let i)?: lineID(i)
        case .opened?: openedID
        case .add?: addID
        case .title?, nil: nil
        }
    }

    /// A line: the box ticks it (a real 44-point button), the words change it in place. Tapping
    /// the words only puts the cursor there: no buttons come up (5.24). The rest is on a press and
    /// hold, a swipe left, and VoiceOver's actions.
    private func lineRow(_ index: Int, _ text: String) -> some View {
        let done = list.isDone(line: index)
        let active = focus == .line(index)
        let toggle = { _ = try? session.perform { try $0.toggleLine(at: index, of: list) } }
        let task = { makeTask(index) }
        let delete = { deleteLine(index) }
        return HStack(spacing: 4) {
            Check(isDone: done, size: 22, label: text, action: toggle)
                .frame(width: HitSize.full, height: HitSize.full)
            // The whole line, wrapped, read and changed alike: never "…" (build 14 review, 5.99).
            TextField("", text: ReturnKey.binding(EmptyLineKey.binding(Binding(get: { edits[index] ?? text }, set: { edits[index] = $0 }),
                                                                       armed: active, backspace: { backspaceInLine(index) }),
                                                  onReturn: { returnInLine(index) }), axis: .vertical)
                .font(MiraTheme.Fonts.hand(22)).wholeLetters()
                .foregroundStyle(done && !active ? MiraTheme.faint : MiraTheme.Today.pageInk)
                .strikethrough(done && !active, color: MiraTheme.faint)
                .textFieldStyle(.plain)
                .focused($focus, equals: .line(index))
                .submitLabel(.return)
                .onSubmit { returnInLine(index) }
                .accessibilityLabel("Change line")
        }
        .frame(minHeight: 48)
        .background(marked == index ? MiraTheme.accent2.opacity(0.3) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .background(MiraTheme.cardWarm)
        .swipeToDelete(action: delete)
        .edgeRule(.bottom, MiraTheme.Today.pageRule)
        .reorderable(linePrefix, id: String(index), moves: lineMoves(index), menu: false) { moveLine(from: $0, before: index) }
        .contextMenu {
            Button(done ? "Untick" : "Tick", action: toggle)
            ReorderMenuItems(lineMoves(index))
            Button(ListLineWords.makeTask, action: task)
            Button(ListLineWords.delete, role: .destructive, action: delete)
        }
        .accessibilityAction(named: ListLineWords.makeTask, task)
        .accessibilityAction(named: ListLineWords.delete, delete)
    }

    /// The empty line Return opened under a line: no box until it's saved.
    private var openedRow: some View {
        HStack(spacing: 4) {
            Color.clear.frame(width: HitSize.full, height: MiraTheme.Metrics.hairline)
            TextField("", text: ReturnKey.binding(EmptyLineKey.binding($draft, armed: focus == .opened, backspace: backspaceInOpened),
                                                  onReturn: returnInOpened), axis: .vertical)
                .font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk)
                .textFieldStyle(.plain)
                .focused($focus, equals: .opened)
                .submitLabel(.return)
                .onSubmit(returnInOpened)
                .accessibilityLabel("New line")
        }
        .frame(minHeight: 48)
        .edgeRule(.bottom, MiraTheme.Today.pageRule)
    }

    /// A line drags as "mira.listline:<list>:<index>", so it only lands in its own list.
    private var linePrefix: String { "mira.listline:\(list.id.uuidString):" }

    private func lineMoves(_ index: Int) -> ReorderMoves {
        let n = list.lines.count
        return ReorderMoves(up: index > 0 ? { moveLine(from: String(index), before: index - 1) } : nil,
                            down: index + 1 < n ? { moveLine(from: String(index), before: index + 2 < n ? index + 2 : nil) } : nil)
    }

    private func moveLine(from id: String, before: Int?) {
        guard let from = Int(id), from != before else { return }
        edits = [:]
        session.perform { $0.moveLine(of: list, from: from, before: before) }
    }

    private func rename() {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t != list.title else { return }
        if t.isEmpty || (try? session.perform({ try $0.rename(list, to: t) })) == nil { title = list.title }
    }

    // MARK: Writing lines

    /// Saves a line's new words. Left empty, the line is deleted, with Undo (5.27). `next` is the
    /// field the cursor went to: a line under a deleted one moves up by one.
    private func saveLine(_ index: Int, next: Field?) {
        guard let t = edits[index] else { return }
        edits[index] = nil
        guard list.lines.indices.contains(index) else { return }
        let words = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if words.isEmpty {
            deleteLine(index)
            focus = ListSlot.shifted(next, removedAt: index)
            return
        }
        guard words != list.lines[index] else { return }
        _ = try? session.perform { try $0.editLine(at: index, of: list, to: words) }
    }

    /// Return on a line: saves it and opens an empty line right under it, or, on the last line,
    /// goes to "Add a line". On an empty line it finishes (and the empty line goes).
    private func returnInLine(_ index: Int) {
        let words = (edits[index] ?? list.lines[safe: index] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if words.isEmpty {
            saveLine(index, next: nil)
            focus = nil
            return
        }
        saveLine(index, next: nil)
        if index == list.lines.count - 1 {
            focus = .add
        } else {
            draft = ""
            opened = index
            focus = .opened
        }
    }

    /// Return in the opened line: saves it under its line and opens the next one under it. Empty,
    /// it finishes.
    private func returnInOpened() {
        guard let at = opened else { return }
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else {
            closeOpened()
            focus = nil
            return
        }
        guard (try? session.perform({ try $0.insertLine(words, after: at, of: list) })) != nil else { return }
        edits = [:]
        draft = ""
        opened = at + 1
        focus = .opened
    }

    /// The cursor left the opened line: its words are saved under its line; empty, it just goes.
    private func saveOpened(next: Field?) {
        guard let at = opened else { return }
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        closeOpened()
        guard !words.isEmpty, (try? session.perform({ try $0.insertLine(words, after: at, of: list) })) != nil else { return }
        edits = [:]
        focus = ListSlot.shifted(next, insertedAt: at + 1)
    }

    private func closeOpened() {
        opened = nil
        draft = ""
    }

    private func addLine() {
        let words = newLine.trimmingCharacters(in: .whitespacesAndNewlines)
        // Return on the empty "Add a line" finishes.
        guard !words.isEmpty else { focus = nil; return }
        if (try? session.perform({ try $0.addLine(words, to: list) })) != nil { newLine = "" }
        // Keep writing: the cursor stays on the next line.
        focus = .add
    }

    /// The cursor left "Add a line": its words become the last line; empty, nothing happens.
    private func saveNewLine() {
        let words = newLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return }
        if (try? session.perform({ try $0.addLine(words, to: list) })) != nil { newLine = "" }
    }

    /// Backspace in an empty line deletes it and goes to the end of the line above (5.27).
    private func backspaceInLine(_ index: Int) {
        edits = [:]
        deleteLine(index)
        focus = index > 0 ? .line(index - 1) : nil
    }

    private func backspaceInOpened() {
        guard let at = opened else { return }
        closeOpened()
        focus = at >= 0 ? .line(at) : nil
    }

    private func backspaceInAdd() {
        if !list.lines.isEmpty { focus = .line(list.lines.count - 1) }
    }

    private func deleteLine(_ index: Int) {
        edits = [:]
        // The open empty line stays under the line it was opened under (build 14 review).
        opened = ListSlot.opened(opened, removedAt: index)
        _ = try? session.perform { try $0.deleteLine(at: index, of: list) }
    }

    /// "Make it a task": the line stays; the toast says where the task went, with Undo and Open (5.25).
    private func makeTask(_ index: Int) {
        guard let made = try? session.commands.makeTask(fromLineAt: index, of: list) else { return }
        let (task, undo) = made
        session.show(undo, open: { session.opening = .entry(task.id) })
    }
}

/// The words of a line's actions (5.24, 5.25).
enum ListLineWords {
    static let makeTask = "Make it a task"
    static let delete = "Delete line"
}

/// The rows of a list's card: its lines in order, with the empty line Return opened right under
/// its line (or at the top). The opened line keeps one identity as it moves down, so its field
/// keeps the keyboard.
enum ListSlot: Hashable {
    case line(Int), opened

    static func slots(lines count: Int, opened: Int?) -> [ListSlot] {
        var out = (0..<count).map { ListSlot.line($0) }
        if let opened, opened >= -1, opened < count { out.insert(.opened, at: opened + 1) }
        return out
    }

    /// The open empty line after the line at `index` was taken out: it stays under the same line,
    /// which is one up when it was below; opened under the line that went, it sits under the one
    /// before (or at the top).
    static func opened(_ opened: Int?, removedAt index: Int) -> Int? {
        guard let opened else { return nil }
        return opened >= index ? opened - 1 : opened
    }

    /// Where the cursor goes after the line at `index` was taken out: a line under it is one up.
    static func shifted(_ field: ListPage.Field?, removedAt index: Int) -> ListPage.Field? {
        guard case .line(let j)? = field else { return field }
        if j == index { return nil }
        return .line(j > index ? j - 1 : j)
    }

    /// Where the cursor goes after a line came in at `index`: a line at or under it is one down.
    static func shifted(_ field: ListPage.Field?, insertedAt index: Int) -> ListPage.Field? {
        guard case .line(let j)? = field else { return field }
        return .line(j >= index ? j + 1 : j)
    }
}

/// Backspace in an empty field. SwiftUI says nothing when Backspace finds nothing to delete, so
/// an empty line's field holds one zero-width space while the cursor is in it (`armed`), never
/// saved: Backspace taking it is the sign. Away from the cursor the field is truly empty, so its
/// prompt ("Add a line") shows.
enum EmptyLineKey {
    static let mark = "\u{200B}"

    /// What the field shows for these words.
    static func shown(_ words: String, armed: Bool = true) -> String { armed && words.isEmpty ? mark : words }

    enum Change: Equatable { case words(String), backspaceWhenEmpty }

    /// What a keystroke did, from the words before (`was`) and the field's text after.
    static func change(was: String, now: String, armed: Bool = true) -> Change {
        if armed && was.isEmpty && now.isEmpty { return .backspaceWhenEmpty }
        return .words(now.replacingOccurrences(of: mark, with: ""))
    }

    @MainActor
    static func binding(_ words: Binding<String>, armed: Bool, backspace: @escaping @MainActor () -> Void) -> Binding<String> {
        Binding(get: { shown(words.wrappedValue, armed: armed) }, set: { now in
            switch change(was: words.wrappedValue, now: now, armed: armed) {
            case .backspaceWhenEmpty: backspace()
            case .words(let w): words.wrappedValue = w
            }
        })
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
