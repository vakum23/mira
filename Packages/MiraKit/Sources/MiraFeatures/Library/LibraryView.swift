import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Library (prototype `library.js`): the Notebook overview, Notes, Collections and People, with the
/// tabs as the header and each tab's own buttons beside them.
public struct LibraryView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var section: Section = .notebook
    @State private var detail: Detail?
    @State private var notesByTopic = true
    @State private var addingCollection = false
    @State private var addingPerson = false
    /// A thing Ask or Search asked to open, shown over its collection.
    @State private var showingItem: CollectionItem?

    enum Section: Hashable { case notebook, notes, collections, people }

    enum Detail: Equatable {
        case page(UUID?)
        case note(Entry)
        case collection(LibraryCollection)
        case person(Person)

        static func == (a: Detail, b: Detail) -> Bool {
            switch (a, b) {
            case let (.page(x), .page(y)): return x == y
            case let (.note(x), .note(y)): return x.id == y.id
            case let (.collection(x), .collection(y)): return x.id == y.id
            case let (.person(x), .person(y)): return x.id == y.id
            default: return false
            }
        }
    }

    public init() {
        // Debug launch flag, for screenshots: -MiraLibraryTab notes|collections|people
        switch UserDefaults.standard.string(forKey: "MiraLibraryTab") {
        case "notes": _section = State(initialValue: .notes)
        case "collections": _section = State(initialValue: .collections)
        case "people": _section = State(initialValue: .people)
        default: break
        }
    }

    private var detailIsGone: Bool {
        switch detail {
        case .note(let n)?: return n.deletedAt != nil
        case .collection(let c)?: return c.deletedAt != nil
        case .person(let p)?: return p.deletedAt != nil
        default: return false
        }
    }

    public var body: some View {
        content.onChange(of: session.opening, initial: true) { _, o in
            switch o {
            case .person(let id)?:
                session.opening = nil
                if let p = session.queries.people(today: session.today).first(where: { $0.id == id }) { section = .people; detail = .person(p) }
            case .collection(let id)?:
                session.opening = nil
                if let c = session.queries.collections().first(where: { $0.id == id }) { section = .collections; detail = .collection(c) }
            case .people?: session.opening = nil; section = .people; detail = nil
            case .collections?: session.opening = nil; section = .collections; detail = nil
            case .note(let id)?:
                session.opening = nil
                if let n = session.queries.entry(id: id.uuidString), n.kind == .note { section = .notes; detail = .note(n) }
            case .page(let id)?: session.opening = nil; section = .notebook; detail = .page(id)
            case .item(let id)?:
                session.opening = nil
                if let i = session.queries.collectionItem(id: id), let c = i.collection {
                    section = .collections; detail = .collection(c); showingItem = i
                }
            default: break
            }
        }
    }

    @ViewBuilder private var content: some View {
        let _ = session.revision
        if case .page(let id)? = detail {
            VStack(spacing: 0) {
                backBar("Notebook").padding(.horizontal, 16).padding(.vertical, 8)
                NotebookView(pageID: id)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    switch detail {
                    case .note(let n)?:
                        backBar("Notes")
                        NotePage(note: n, openPage: { detail = .page($0) }, openProject: { _ in })
                    case .collection(let c)?:
                        backBar("Collections")
                        CollectionPage(collection: c, showing: showingItem?.collection?.id == c.id ? showingItem : nil)
                    case .person(let p)?:
                        backBar("People")
                        PersonPage(person: p, openNote: { detail = .note($0) }, openPage: { detail = .page($0) })
                    default:
                        switch section {
                        case .notebook: NotebookOverview(open: { detail = .page($0) }, openNotebook: { detail = .page(nil) }, newPage: newPage)
                        case .notes: NotesList(byTopic: notesByTopic, open: { detail = .note($0) })
                        case .collections: CollectionsList(open: { detail = .collection($0) })
                        case .people: PeopleList(open: { detail = .person($0) })
                        }
                    }
                }
                .frame(maxWidth: 1180, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, sizeClass == .compact ? 16 : 28)
                .padding(.vertical, 20)
                .padding(.bottom, 60)
            }
            .background(MiraTheme.paper)
            .sheet(isPresented: $addingCollection) { CollectionEditSheet(collection: nil, created: { detail = .collection($0) }) }
            .sheet(isPresented: $addingPerson) { PersonEditSheet(person: nil, created: { detail = .person($0) }) }
            // Deleting the note, collection or person on show goes back to its list.
            .onChange(of: session.revision) { if detailIsGone { detail = nil } }
            .onChange(of: detail) { if case .collection = detail {} else { showingItem = nil } }
            .task {
                if let t = UserDefaults.standard.string(forKey: "MiraLibraryOpen"), detail == nil {
                    if let c = session.queries.collections().first(where: { $0.title == t }) { detail = .collection(c) }
                    else if let n = session.queries.notes().first(where: { $0.title == t }) { detail = .note(n) }
                    else if let p = session.queries.people(today: session.today).first(where: { $0.name == t }) { detail = .person(p) }
                }
            }
        }
    }

    private var header: some View {
        PageHeader("Library", sections: [(Section.notebook, "Notebook"), (.notes, "Notes"), (.collections, "Collections"), (.people, "People")],
                   selection: Binding(get: { section }, set: { section = $0; detail = nil })) {
            if detail == nil { actions }
        }
    }

    @ViewBuilder
    private var actions: some View {
        let compact = sizeClass == .compact
        switch section {
        case .notebook:
            if !compact { NotebookButtons(openNotebook: { detail = .page(nil) }, newPage: newPage) }
        case .notes:
            HStack(spacing: 10) {
                MiraSegment([.init(true, "By topic"), .init(false, "By date")], selection: $notesByTopic, small: true).fixedSize()
                Button {
                    if let made = try? session.commands.addNote(title: "Untitled note") { session.show(made.1); detail = .note(made.0) }
                } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New note") } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        case .collections:
            Button { addingCollection = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New collection") } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        case .people:
            Button { addingPerson = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("Add person") } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
    }

    private func newPage() {
        let made = session.commands.newPage(on: session.today)
        session.show(made.1)
        detail = .page(made.0.id)
    }

    private func backBar(_ label: String) -> some View {
        HStack {
            Button { detail = nil } label: {
                HStack(spacing: 4) {
                    LineIcon(.chevL, size: 12)
                    Text(label).font(MiraTheme.Fonts.inter(13.5))
                }
                .foregroundStyle(MiraTheme.accentInk)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            Spacer()
        }
    }
}

// MARK: - Notebook overview

/// "14 pages · 1 not parsed", search your handwriting, then every page as a small thumbnail by month.
/// New page and Open notebook.
struct NotebookButtons: View {
    let openNotebook: () -> Void
    let newPage: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Button(action: newPage) { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New page") } }
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            Button(action: openNotebook) { HStack(spacing: 6) { LineIcon(.pencil, size: 13); Text("Open notebook") } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
    }
}

struct NotebookOverview: View {
    let open: (UUID) -> Void
    var openNotebook: () -> Void = {}
    var newPage: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var width: CGFloat = 1000
    @State private var parsing: UUID?
    /// What Parse read on a page, shown for her to check before anything is filed, as in the
    /// notebook (sweep 4: Parse here used to file without asking).
    @State private var review: ReviewBatch?

    var body: some View {
        let all = session.queries.pages()
        let pages = session.queries.pages(matching: query)
        let unparsed = session.queries.unparsedPageCount()
        let cols = sizeClass == .compact ? 2 : max(3, min(5, Int(width / 190)))
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 4) {
                Text("\(all.count) \(all.count == 1 ? "page" : "pages")").foregroundStyle(MiraTheme.sub)
                if unparsed > 0 { Text("· \(unparsed) not parsed").foregroundStyle(MiraTheme.accentInk).fontWeight(.semibold) }
            }
            .font(MiraTheme.Fonts.inter(13.5))
            .padding(.top, -8)
            if sizeClass == .compact {
                HStack { Spacer(); NotebookButtons(openNotebook: openNotebook, newPage: newPage) }
            }
            HStack(spacing: 10) {
                LineIcon(.search, size: 16).foregroundStyle(MiraTheme.sub)
                TextField("Search your handwriting", text: $query)
                    .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint) }.buttonStyle(.plain).accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 16).frame(height: 44)
            .frame(maxWidth: 500)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
            if pages.isEmpty {
                Text(query.isEmpty ? "Pages you write show here, by month." : "No page has those words.")
                    .font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            let months = Dictionary(grouping: pages) { LocalDay(iso: $0.dayISO)?.monthsSinceEpoch ?? 0 }.sorted { $0.key > $1.key }
            ForEach(months, id: \.key) { _, group in
                if let d = LocalDay(iso: group[0].dayISO) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(Labels.monthName(d.month)).font(MiraTheme.Fonts.serifItalic(30)).foregroundStyle(MiraTheme.ink)
                        Text("\(String(d.year)) · \(group.count) \(group.count == 1 ? "page" : "pages")").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                    .padding(.top, 6)
                }
                if sizeClass == .compact {
                    VStack(spacing: 0) { ForEach(group) { p in phoneRow(p) } }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: cols), alignment: .leading, spacing: 22) {
                        ForEach(group) { p in tile(p) }
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $review) { batch in
            ParseReviewSheet(batch: batch) { lines in
                let (_, undo) = session.commands.file(lines, on: batch.page)
                session.show(undo)
            }
        }
    }

    private func pageLabel(_ p: Page) -> String {
        let day = LocalDay(iso: p.dayISO)
        let date = day.map { "\($0.weekdayName), \(Labels.shortMonthName($0.month)) \($0.day)" } ?? "Page"
        return [date, p.heading, p.hasUnparsedChanges ? "not parsed" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private func phoneRow(_ p: Page) -> some View {
        let day = LocalDay(iso: p.dayISO)
        return Button { open(p.id) } label: {
            HStack(spacing: 14) {
                PageThumbnail(page: p).frame(width: 46, height: 60)
                VStack(alignment: .leading, spacing: 2) {
                    if let day {
                        Text("\(day.weekdayName.prefix(3)), \(Labels.shortMonthName(day.month)) \(day.day) · \(p.createdAt.formatted(date: .omitted, time: .shortened))")
                            .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    }
                    if let h = p.heading { Text(h).font(MiraTheme.Fonts.hand(19)).foregroundStyle(Color.miraNavy).lineLimit(1) }
                }
                Spacer()
                if p.hasUnparsedChanges {
                    HStack(spacing: 5) { Circle().fill(MiraTheme.accent).frame(width: 6, height: 6); Text("Parse").font(MiraTheme.Fonts.hand(17)).underline() }
                        .foregroundStyle(MiraTheme.accentInk)
                }
            }
            .padding(.vertical, 8)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pageLabel(p))
        .accessibilityAddTraits(.isButton)
    }

    private func tile(_ p: Page) -> some View {
        let day = LocalDay(iso: p.dayISO)
        let lines = p.textLines.count + p.shownLines.filter { $0.bounds != nil }.count
        return VStack(alignment: .leading, spacing: 3) {
            Button { open(p.id) } label: {
                PageThumbnail(page: p, highlight: query)
                    .aspectRatio(0.76, contentMode: .fit)
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Page from \(day.map { $0.longLabel } ?? "")")
            if let day {
                Text("\(day.weekdayName.prefix(3)), \(Labels.shortMonthName(day.month)) \(day.day)").font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).padding(.top, 8)
            }
            Text("\(p.createdAt.formatted(date: .omitted, time: .shortened)) · \(lines) \(lines == 1 ? "line" : "lines")")
                .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
            if p.hasUnparsedChanges {
                HStack(spacing: 6) {
                    Circle().fill(MiraTheme.accent).frame(width: 6, height: 6)
                    Text("not parsed ·").font(MiraTheme.Fonts.hand(15)).foregroundStyle(MiraTheme.accentInk)
                    Button(parsing == p.id ? "Parsing…" : "Parse") {
                        guard parsing == nil, let d = day else { return }
                        parsing = p.id
                        Task {
                            let lines = await PageParser.read(p, day: d, session: session)
                            parsing = nil
                            if lines.isEmpty {
                                _ = session.commands.markRead(p)
                                session.changed()
                                session.toasts.show(message: "Nothing new to read on this page")
                            } else {
                                review = ReviewBatch(page: p, lines: lines, context: PageParser.parseContext(day: d, session: session))
                            }
                        }
                    }
                    .font(MiraTheme.Fonts.serif(15).weight(.semibold)).underline().foregroundStyle(MiraTheme.ink).buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
        }
    }
}

/// A notebook page drawn small: its paper, the heading in amber, each line in her hand.
struct PageThumbnail: View {
    let page: Page
    var highlight = ""

    var body: some View {
        let lines = page.textLines.map(\.text) + page.shownLines.filter { $0.bounds != nil }.sorted { $0.order < $1.order }.map(\.text)
        let q = highlight.trimmingCharacters(in: .whitespaces).lowercased()
        GeometryReader { g in
            let lh = max(12, g.size.height / 14.5)
            ZStack(alignment: .topLeading) {
                MiraTheme.cardWarm
                if page.paper == "lined" {
                    Canvas { ctx, size in
                        var y = lh * 1.25
                        while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(Color(miraHex: "#E6DCCB"))); y += lh }
                    }
                } else {
                    PaperPattern(paper: page.paper, lineHeight: lh * 1.2)
                }
                VStack(alignment: .leading, spacing: 0) {
                    if let h = page.heading {
                        Text(h).font(MiraTheme.Fonts.hand(lh * 0.82)).foregroundStyle(MiraTheme.accentInk).lineLimit(1).frame(height: lh, alignment: .bottom)
                    }
                    ForEach(Array(lines.prefix(12).enumerated()), id: \.offset) { _, t in
                        Text(t).font(MiraTheme.Fonts.hand(lh * 0.74)).foregroundStyle(Color.miraNavy).lineLimit(1)
                            .frame(height: lh, alignment: .bottom)
                            .background(alignment: .bottomLeading) {
                                if !q.isEmpty && t.lowercased().contains(q) { Rectangle().fill(MiraTheme.accent2.opacity(0.4)).frame(height: lh * 0.45) }
                            }
                    }
                }
                .padding(.horizontal, g.size.width * 0.08)
                .padding(.top, lh * 0.25)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(MiraTheme.line))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.12), radius: 6, y: 4)
    }
}

// MARK: - Notes

/// Notes as small ruled cards in her hand: pinned first, then by topic (a card per topic) or by date.
struct NotesList: View {
    let byTopic: Bool
    let open: (Entry) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var renaming: String?
    @State private var newName = ""
    @State private var width: CGFloat = 1000
    @State private var addingTopic = false
    @State private var topicName = ""
    @State private var topicFailed = false
    @State private var deleting: String?
    @State private var merging: (from: String, into: String)?

    var body: some View {
        let notes = session.queries.notes()
        let pinned = notes.filter(\.isPinned)
        let cols = sizeClass == .compact ? 1 : width < 1000 ? 2 : 3
        VStack(alignment: .leading, spacing: 18) {
            Text("\(notes.count) \(notes.count == 1 ? "note" : "notes")").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.top, -8)
            if notes.isEmpty {
                Text("No notes yet.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            if !pinned.isEmpty {
                kicker("Pinned")
                grid(cols) { ForEach(pinned) { RuledNoteCard(note: $0, open: open) } }
            }
            if byTopic {
                let groups = Dictionary(grouping: notes.filter { !$0.isPinned || true }) { $0.topic ?? "" }
                let keys = groups.keys.sorted { a, b in a.isEmpty ? false : b.isEmpty ? true : a.localizedStandardCompare(b) == .orderedAscending }
                Masonry(columns: cols, spacing: 18) {
                    ForEach(keys, id: \.self) { key in topicCard(key, groups[key] ?? []) }
                    addTopicCard
                }
            } else {
                let rest = notes.filter { !$0.isPinned }
                ForEach(dateGroups(rest), id: \.0) { label, group in
                    kicker(label)
                    grid(cols) { ForEach(group) { RuledNoteCard(note: $0, open: open) } }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(isPresented: Binding(get: { merging != nil }, set: { if !$0 { merging = nil } })) {
            if let m = merging {
                let n = notes.filter { $0.topic == m.from }.count
                ConfirmSheet(title: "Merge into \(m.into)?",
                             message: "\(m.from)’s \(n) \(n == 1 ? "note joins" : "notes join") \(m.into). No note is deleted.",
                             confirmLabel: "Merge", danger: false) {
                    if let u = try? session.commands.renameTopic(m.from, to: m.into) {
                        session.show(Undo("Merged into \(m.into)", revert: u.revert))
                        renaming = nil
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            if let t = deleting {
                let n = notes.filter { $0.topic == t }.count
                let to = session.commands.topicAfterDeleting(t)
                ConfirmSheet(title: "Delete \(t)?",
                             message: "Its \(n) \(n == 1 ? "note moves" : "notes move") \(to.map { "to \($0)" } ?? "to no topic"). No note is deleted.",
                             confirmLabel: "Delete topic") {
                    try? session.perform { try $0.deleteTopic(t) }
                }
            }
        }
    }

    private func kicker(_ t: String) -> some View {
        Text(t.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
    }

    private func grid<C: View>(_ cols: Int, @ViewBuilder _ c: () -> C) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: cols), alignment: .leading, spacing: 18, content: c)
    }

    private func dateGroups(_ notes: [Entry]) -> [(String, [Entry])] {
        let today = session.today
        let weekStart = today.startOfWeek(session.weekStart)
        var out: [(String, [Entry])] = []
        func add(_ label: String, _ e: Entry) {
            if let i = out.firstIndex(where: { $0.0 == label }) { out[i].1.append(e) } else { out.append((label, [e])) }
        }
        for n in notes.sorted(by: { $0.createdAt > $1.createdAt }) {
            let d = LocalDay(n.createdAt)
            if d >= weekStart { add("This week", n) }
            else if d.month == today.month && d.year == today.year { add("Earlier in \(Labels.monthName(d.month))", n) }
            else { add(d.year == today.year ? Labels.monthName(d.month) : "\(Labels.monthName(d.month)) \(d.year)", n) }
        }
        return out
    }

    private func topicCard(_ key: String, _ items: [Entry]) -> some View {
        Card {
            if renaming == key {
                HStack(spacing: 8) {
                    PlainField(placeholder: "Topic", text: $newName, failed: newName.trimmingCharacters(in: .whitespaces).isEmpty) { rename(key) }
                    Button("Save") { rename(key) }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
                Button("Delete topic") { renaming = nil; deleting = key }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(key.isEmpty ? "No topic" : key).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    Text("\(items.count)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                    Spacer()
                    if !key.isEmpty {
                        Button { newName = key; renaming = key } label: { LineIcon(.pencil, size: 12).foregroundStyle(MiraTheme.faint) }
                            .buttonStyle(.plain).accessibilityLabel("Rename \(key)")
                    }
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1).offset(y: 6) }
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { i, n in
                Button { open(n) } label: { NoteRow(note: n) }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) { if i < items.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
                    .contextMenu {
                        Button(n.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(n, !n.isPinned) } }
                        Button("Delete", role: .destructive) { session.perform { $0.delete(n) } }
                    }
            }
        }
    }

    @ViewBuilder
    private var addTopicCard: some View {
        if addingTopic {
            HStack(spacing: 8) {
                PlainField(placeholder: "A topic, like Ideas", text: $topicName, failed: topicFailed) { addTopic() }
                    .onChange(of: topicName) { topicFailed = false }
                Button("Add") { addTopic() }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
        } else {
            Button { addingTopic = true } label: {
                HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("Add a topic").font(MiraTheme.Fonts.serifItalic(17)) }
                    .foregroundStyle(MiraTheme.accentInk)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
            }
            .buttonStyle(PressScale())
        }
    }

    private func addTopic() {
        let t = topicName.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { topicFailed = true; return }
        if let made = try? session.commands.addNote(title: "Untitled note") {
            var d = EntryDraft(made.0)
            d.topic = t
            try? session.commands.save(made.0, draft: d)
            session.show(made.1)
            open(made.0)
        }
        topicName = ""
        addingTopic = false
    }

    private func rename(_ old: String) {
        let t = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        // The same name again just closes the field.
        if t == old { renaming = nil; return }
        // A name another topic has merges the two: ask first (call-out 17).
        if let other = session.queries.notes().compactMap(\.topic).first(where: { $0 != old && $0.caseInsensitiveCompare(t) == .orderedSame }) {
            merging = (old, other)
            return
        }
        if (try? session.perform({ try $0.renameTopic(old, to: newName) })) != nil { renaming = nil }
    }
}

/// One note in a topic card: title, a line of her hand, date and chips.
struct NoteRow: View {
    let note: Entry
    @Environment(MiraSession.self) private var session
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(note.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                if let first = note.body.split(separator: "\n").first {
                    Text(String(first)).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 4) {
                Text(note.createdAt.formatted(.dateTime.month(.abbreviated).day())).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                NoteChips(note: note, vertical: true)
            }
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }
}

/// The project and people a note is tied to, as small chips.
struct NoteChips: View {
    let note: Entry
    var vertical = false
    var body: some View {
        let chips = [note.project?.title].compactMap { $0 } + (note.people ?? []).filter { $0.deletedAt == nil }.map { "@" + $0.name.lowercased() }
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 4)) : AnyLayout(HStackLayout(spacing: 5))
        layout {
            ForEach(chips, id: \.self) { c in
                Text(c).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(MiraTheme.chip, in: Capsule()).lineLimit(1)
            }
        }
    }
}

/// A pinned note as a little ruled card with a pink margin: italic title, her hand, date · topic and chips.
struct RuledNoteCard: View {
    let note: Entry
    let open: (Entry) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        Button { open(note) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(note.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1).frame(height: 30, alignment: .bottom)
                ForEach(Array(note.body.split(separator: "\n").prefix(4).enumerated()), id: \.offset) { _, l in
                    Text(String(l)).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.ink.opacity(0.8)).lineLimit(1).frame(height: 23, alignment: .bottom)
                }
                FlowRow(spacing: 6) {
                    Text([note.createdAt.formatted(.dateTime.month(.abbreviated).day()), note.topic].compactMap { $0 }.joined(separator: " · "))
                        .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                    NoteChips(note: note)
                }
                .padding(.top, 8)
            }
            .padding(EdgeInsets(top: 8, leading: 20, bottom: 14, trailing: 16))
            .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
            .background {
                ZStack(alignment: .leading) {
                    MiraTheme.cardWarm
                    Canvas { ctx, size in
                        var y: CGFloat = 38
                        while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(Color(miraHex: "#EDE3D2"))); y += 23 }
                    }
                    Rectangle().fill(MiraTheme.margin.opacity(0.6)).frame(width: 1).padding(.leading, 11)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
            .overlay(alignment: .topTrailing) { LineIcon(.pin, size: 11).foregroundStyle(MiraTheme.faint).padding(10) }
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 8, y: 6)
        }
        .buttonStyle(PressScale())
        .contextMenu {
            Button(note.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(note, !note.isPinned) } }
            Button("Delete", role: .destructive) { session.perform { $0.delete(note) } }
        }
    }
}

/// Columns filled shortest first, for cards of different heights.
struct Masonry: Layout {
    var columns: Int
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 900
        let (_, heights) = place(width: w, subviews: subviews)
        return CGSize(width: w, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (frames, _) = place(width: bounds.width, subviews: subviews)
        for (i, f) in frames.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(width: f.width, height: f.height))
        }
    }

    private func place(width: CGFloat, subviews: Subviews) -> ([CGRect], [CGFloat]) {
        let n = max(1, columns)
        let colW = (width - spacing * CGFloat(n - 1)) / CGFloat(n)
        var heights = Array(repeating: CGFloat(0), count: n)
        var frames: [CGRect] = []
        for s in subviews {
            let c = heights.enumerated().min { $0.element < $1.element }!.offset
            let h = s.sizeThatFits(ProposedViewSize(width: colW, height: nil)).height
            frames.append(CGRect(x: CGFloat(c) * (colW + spacing), y: heights[c], width: colW, height: h))
            heights[c] += h + spacing
        }
        return (frames, heights.map { max(0, $0 - spacing) })
    }
}

/// A note's page: the title, "Ideas · Dec 15", topic, pinned and delete; the note as text to
/// edit; links and the page it came from.
struct NotePage: View {
    let note: Entry
    let openPage: (UUID) -> Void
    let openProject: (Project) -> Void
    @Environment(MiraSession.self) private var session
    @State private var title = ""
    @State private var text = ""
    @State private var loaded = false
    @State private var confirmDelete = false
    @State private var newTopic: String?
    @FocusState private var writing: Bool
    @State private var width: CGFloat = 1000

    var body: some View {
        let wide = width >= 860
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                TextField("Title", text: $title)
                    .font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain).onSubmit(save)
                    // An emptied title goes back to what it was.
                    .onChange(of: title) { _, t in if t.isEmpty && !note.title.isEmpty { title = note.title } }
                Text([note.topic, note.createdAt.formatted(.dateTime.month(.abbreviated).day())].compactMap { $0 }.joined(separator: " · "))
                    .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) { toolbar; newTopicRow; paper }.frame(maxWidth: .infinity)
                    VStack(spacing: 14) { links; fromPage }.frame(width: 250)
                }
            } else {
                toolbar
                newTopicRow
                paper
                links
                fromPage
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onAppear {
            guard !loaded else { return }
            title = note.title
            text = note.body
            loaded = true
        }
        .onDisappear(perform: save)
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(note.title)?", message: "It stays in Trash until you empty it.", confirmLabel: "Delete") {
                session.perform { $0.delete(note) }
            }
        }
    }

    private var toolbar: some View {
        let topics = Array(Set(session.queries.notes().compactMap(\.topic))).sorted()
        return HStack(spacing: 10) {
            // Notes are typed; to write by hand, use the Notebook.
            Text(wordCount)
                .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
            Spacer()
            copyButton
            Menu {
                ForEach(topics, id: \.self) { t in Button(t) { moveTo(t) } }
                Button("No topic") { moveTo(nil) }
                Divider()
                Button("New topic…") { newTopic = "" }
            } label: {
                HStack(spacing: 5) {
                    Text("Topic").foregroundStyle(MiraTheme.sub)
                    Text(note.topic ?? "None").foregroundStyle(MiraTheme.ink).fontWeight(.semibold)
                    LineIcon(.chev, size: 10).foregroundStyle(MiraTheme.faint)
                }
                .font(MiraTheme.Fonts.inter(12.5))
                .padding(.horizontal, 12).frame(height: 30)
                .background(MiraTheme.card, in: Capsule()).overlay(Capsule().strokeBorder(MiraTheme.line))
            }
            Button(note.isPinned ? "Pinned" : "Pin") { session.perform { $0.setPinned(note, !note.isPinned) } }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 11).frame(height: 28)
                .background(note.isPinned ? MiraTheme.chip : .clear, in: Capsule())
                .buttonStyle(.plain)
            Button("Delete") { confirmDelete = true }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
        }
    }

    /// The topic is the note's own, changed only here, so its Undo sticks: typing never
    /// writes it back (sweep 2).
    private func moveTo(_ t: String?) {
        save()
        guard (t ?? "") != (note.topic ?? "") else { return }
        session.perform { $0.setTopic(note, t) }
    }

    @ViewBuilder private var newTopicRow: some View {
        if newTopic != nil {
            let failed = newTopic == "\u{0}"
            HStack(spacing: 8) {
                PlainField(placeholder: "New topic", text: Binding(get: { failed ? "" : newTopic ?? "" }, set: { newTopic = $0 }), failed: failed) { addTopic() }
                Button("Move here") { addTopic() }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                Button("Cancel") { newTopic = nil }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }

    private func addTopic() {
        let t = (newTopic ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // An empty name shakes the field (marked by a NUL, which nobody types).
        guard !t.isEmpty, t != "\u{0}" else { newTopic = "\u{0}"; return }
        newTopic = nil
        moveTo(t)
    }

    private var copyButton: some View {
        Button {
            #if os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            #elseif os(iOS)
            UIPasteboard.general.string = text
            #endif
            session.toasts.show(message: "Text copied")
        } label: { HStack(spacing: 5) { LineIcon(.check, size: 11); Text("Copy text") } }
        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private var wordCount: String {
        let n = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        return n == 0 ? "" : n == 1 ? "1 word" : "\(n) words"
    }

    /// The note as a full page to type on, like a notepad: warm paper, a red margin rule,
    /// generous type, and it saves as you go.
    private var paper: some View {
        ZStack(alignment: .topLeading) {
            MiraTheme.cardWarm
            Rectangle().fill(MiraTheme.margin.opacity(0.7)).frame(width: 1.2).padding(.leading, 34).allowsHitTesting(false)
            if text.isEmpty {
                Text("Start typing…")
                    .font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.faint)
                    .padding(.leading, 53).padding(.top, 26)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(MiraTheme.Fonts.inter(17))
                .foregroundStyle(MiraTheme.ink)
                .lineSpacing(7)
                .scrollContentBackground(.hidden)
                .focused($writing)
                .padding(.leading, 48).padding(.trailing, 22).padding(.top, 18).padding(.bottom, 18)
                .accessibilityLabel("Note")
        }
        // Fills the screen below the title, like a notepad page.
        .containerRelativeFrame(.vertical, alignment: .top) { h, _ in max(h - 230, width >= 600 ? 620 : 440) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.05)))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.12), radius: 14, y: 10)
        .contentShape(Rectangle())
        .onTapGesture { writing = true }
        // Saves a moment after typing stops, so nothing is lost if the app is closed.
        .task(id: text) {
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { save() }
        }
    }

    @ViewBuilder
    private var links: some View {
        let people = (note.people ?? []).filter { $0.deletedAt == nil }
        if note.project != nil || !people.isEmpty {
            Card {
                Text("LINKS").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                if let p = note.project { linkRow("Project", p.title, icon: .book) }
                ForEach(people) { linkRow("Person", $0.name, icon: .person) }
            }
        }
    }

    private func linkRow(_ k: String, _ v: String, icon: MiraIcon) -> some View {
        HStack(spacing: 10) {
            LineIcon(icon, size: 13).foregroundStyle(MiraTheme.sub)
            VStack(alignment: .leading, spacing: 0) {
                Text(k.uppercased()).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                Text(v).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private var fromPage: some View {
        if let line = note.sourceLine, !line.isErased, let page = line.page, page.deletedAt == nil, let d = LocalDay(iso: page.dayISO) {
            Button { openPage(page.id) } label: {
                Card {
                    HStack(spacing: 14) {
                        PageThumbnail(page: page).frame(width: 76, height: 100)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("FROM YOUR PAGE").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                            Text("\(d.weekdayName.prefix(3)), \(Labels.shortMonthName(d.month)) \(d.day)").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            Text("Open the page →").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .buttonStyle(PressScale())
        }
    }

    /// Saves the words as she goes, quietly: a note saving itself isn't an action to undo, and
    /// a toast at every pause was noise whose Undo the next save wrote straight back (sweep 2).
    /// The keyboard's own undo takes back typing.
    private func save() {
        guard note.deletedAt == nil, title != note.title || text != note.body else { return }
        var d = EntryDraft(note)
        d.title = title
        d.body = text
        _ = try? session.performQuietly { try $0.save(note, draft: d) }
    }
}
