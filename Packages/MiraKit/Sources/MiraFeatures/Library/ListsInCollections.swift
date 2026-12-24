import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// Build 13: lists live in Library › Collections, under the collections, on iPhone, iPad and Mac
// (they were Calendar › Year › Lists). They stay plain tick-off lists: tap a line's box to tick
// it, tap its words to change them. The page's + makes a list; held, it offers a collection.

/// The Lists part of the Collections page: a card of her lists in her order, each opening its
/// page, with what's left to tick. Drag a row, or Move up / Move down, to reorder.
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
                        .lineLimit(2).multilineTextAlignment(.leading)
                    if !left.isEmpty {
                        Text(left).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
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
            TextField("Name this list", text: $newTitle)
                .font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                .textFieldStyle(.plain)
                .focused($nameFocused)
                .submitLabel(.done)
                .onSubmit(addList)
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
            if let e = title.leadingEmoji { Text(String(e.prefix(1))).font(.system(size: 18)) } else { LineIcon(.text, size: 15).foregroundStyle(MiraTheme.sub) }
        }
        .frame(width: Self.badge, height: Self.badge)
        .background(MiraTheme.chip, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

/// One list, opened: its name to change, what's left, then its lines, each with a box to tick
/// and words to change in place, and a line to write the next one. The menu clears the ticked
/// lines (a shopping list after the shop) or unticks them all (a packing list to use again).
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
    @FocusState private var focus: Field?

    private enum Field: Hashable { case title, line(Int), add }

    var body: some View {
        let _ = session.revision
        let left = session.queries.linesLeft(in: list)
        let ticked = left.total - left.left
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField("Name this list", text: $title)
                        .font(MiraTheme.Fonts.serifItalic(30)).foregroundStyle(MiraTheme.ink)
                        .textFieldStyle(.plain)
                        .focused($focus, equals: .title)
                        .submitLabel(.done)
                        .onSubmit(rename)
                        .accessibilityLabel("List name")
                    MiraMenu {
                        Button("Clear ticked") { session.perform { $0.clearTicked(of: list) } }.disabled(ticked == 0)
                        Button("Untick all") { session.perform { $0.untickAll(of: list) } }.disabled(ticked == 0)
                        Button("Delete list", role: .destructive) { session.perform { $0.delete(list) } }
                    } label: {
                        IconTap(.dots, size: 16, color: MiraTheme.sub, side: HitSize.chip)
                    }
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel("List actions")
                }
                if !left.words.isEmpty {
                    Text(left.words).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.faint)
                }
                VStack(spacing: 0) {
                    ForEach(Array(list.lines.enumerated()), id: \.offset) { index, text in
                        lineRow(index, text).id(Self.lineID(index))
                    }
                    HStack(spacing: 4) {
                        Color.clear.frame(width: HitSize.full, height: MiraTheme.Metrics.hairline)
                        TextField("Add a line", text: $newLine)
                            .font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                            .textFieldStyle(.plain)
                            .focused($focus, equals: .add)
                            .submitLabel(.next)
                            .onSubmit(addLine)
                    }
                    .frame(minHeight: 48)
                    .reorderEnd(linePrefix) { moveLine(from: $0, before: nil) }
                    .id("list-add")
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
            .onChange(of: addRequest) {
                focus = .add
                withAnimation(MiraTheme.Motion.ease) { proxy.scrollTo("list-add", anchor: .center) }
            }
        }
        .onAppear { title = list.title }
        // A new, empty list opens with the cursor in its first line (build 14, 5.43).
        .task { if list.lines.isEmpty { try? await Task.sleep(for: .milliseconds(300)); focus = .add } }
        .onChange(of: list.title) { _, t in if focus != .title { title = t } }
        .onChange(of: focus) { old, _ in
            // Leaving a field saves it.
            if old == .title { rename() }
            if case .line(let i)? = old { saveLine(i) }
        }
    }

    static func lineID(_ index: Int) -> String { "list-line-\(index)" }

    /// A line: the box ticks it (a real 44-point button), the words change it in place. Its other
    /// actions show on the line being changed, and on a long press or to VoiceOver on every line.
    private func lineRow(_ index: Int, _ text: String) -> some View {
        let done = list.isDone(line: index)
        let active = focus == .line(index)
        let toggle = { _ = try? session.perform { try $0.toggleLine(at: index, of: list) } }
        let send = { _ = try? session.perform { try $0.sendToAnytime(lineAt: index, of: list) } }
        let delete = {
            edits = [:]
            _ = try? session.perform { try $0.deleteLine(at: index, of: list) }
        }
        return HStack(spacing: 4) {
            Check(isDone: done, size: 22, label: text, action: toggle)
                .frame(width: HitSize.full, height: HitSize.full)
            TextField("", text: Binding(get: { edits[index] ?? text }, set: { edits[index] = $0 }))
                .font(MiraTheme.Fonts.hand(22)).wholeLetters()
                .foregroundStyle(done && !active ? MiraTheme.faint : MiraTheme.Today.pageInk)
                .strikethrough(done && !active, color: MiraTheme.faint)
                .textFieldStyle(.plain)
                .lineLimit(1)
                .focused($focus, equals: .line(index))
                .submitLabel(.done)
                .onSubmit { saveLine(index) }
                .accessibilityLabel("Change line")
            if active {
                Button("→ Anytime", action: send)
                    .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accent)
                    .buttonStyle(.plain)
                    .fixedSize()
                    .frame(minHeight: 44)
                    .accessibilityLabel("Send \(text) to Anytime")
                Button(action: delete) { IconTap(.close, size: 12) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete \(text)")
            }
        }
        .frame(minHeight: 48)
        .background(marked == index ? MiraTheme.accent2.opacity(0.3) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .edgeRule(.bottom, MiraTheme.Today.pageRule)
        .reorderable(linePrefix, id: String(index), moves: lineMoves(index), menu: false) { moveLine(from: $0, before: index) }
        .contextMenu {
            Button(done ? "Untick" : "Tick", action: toggle)
            ReorderMenuItems(lineMoves(index))
            Button("Send to Anytime", action: send)
            Button("Delete line", role: .destructive, action: delete)
        }
        .accessibilityAction(named: "Send to Anytime", send)
        .accessibilityAction(named: "Delete line", delete)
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

    private func saveLine(_ index: Int) {
        guard let t = edits[index] else { return }
        edits[index] = nil
        guard list.lines.indices.contains(index), t.trimmingCharacters(in: .whitespacesAndNewlines) != list.lines[index] else { return }
        _ = try? session.perform { try $0.editLine(at: index, of: list, to: t) }
    }

    private func addLine() {
        if (try? session.perform({ try $0.addLine(newLine, to: list) })) != nil { newLine = "" }
        // Keep writing: the cursor stays on the next line.
        focus = .add
    }
}
