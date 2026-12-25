import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Library (prototype `library.js`): the Notebook overview, Notes, Collections and People, under the
/// shared page header: the tabs, then Notebook's search or Notes' order (build 10).
public struct LibraryView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var section: Section = .notebook
    @State private var detail: Detail?
    @State private var scroll = ScrollPosition(edge: .top)
    @State private var notesByTopic = true
    /// Search your handwriting, in the header's second row.
    @State private var notebookQuery = ""
    @State private var addingCollection = false
    @State private var addingPerson = false
    /// A thing Ask or Search asked to open, shown over its collection.
    @State private var showingItem: CollectionItem?
    /// The page's + on Collections: a new list's name field (build 13).
    @State private var namingList = false
    /// The + tapped on Collections: a list or a collection? (build 14, 5.43). What she picked is
    /// opened once the question has gone.
    @State private var choosingNew = false
    @State private var choseNew: AddTarget?
    /// The line a search opened the list at.
    @State private var listLine: Int?
    /// Bumped by the + on an open list: the cursor goes to its next line.
    @State private var addLine = 0

    enum Section: Hashable { case notebook, notes, collections, people }

    enum Detail: Equatable {
        case page(UUID?)
        case note(Entry)
        case collection(LibraryCollection)
        case person(Person)
        /// A list, in Library › Collections (build 13).
        case list(MasterList)

        static func == (a: Detail, b: Detail) -> Bool {
            switch (a, b) {
            case let (.page(x), .page(y)): return x == y
            case let (.note(x), .note(y)): return x.id == y.id
            case let (.collection(x), .collection(y)): return x.id == y.id
            case let (.person(x), .person(y)): return x.id == y.id
            case let (.list(x), .list(y)): return x.id == y.id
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
        case .list(let l)?: return l.deletedAt != nil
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
            case .list(let id, let line)?:
                session.opening = nil
                if let l = session.queries.masterList(id: id) { section = .collections; listLine = line; detail = .list(l) }
            default: break
            }
        }
        // The page's + (build 10): a page, a note, a collection or a person. An open collection
        // or person says for itself; an open note or page has none.
        .offersAdd(addSpot) { t in
            switch t {
            case .page: newPage()
            case .note: newNote()
            case .collection: addingCollection = true
            case .list: choosingNew = true
            case .line: addLine += 1
            case .person: addingPerson = true
            default: break
            }
        }
    }

    /// The +'s question on Collections: tap offers both; held, the + still offers them first.
    static let newOnCollections = (title: "Add to Collections", list: "New list", collection: "New collection")

    /// What this page says to the shell's +.
    private var addSpot: AddSpot {
        switch detail {
        case .page?, .note?: return .hidden
        case .list?: return .list
        case .some: return .other
        case nil:
            switch section {
            case .notebook: return .notebook
            case .notes: return .notes
            case .collections: return .collections
            case .people: return .people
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
                        NotePage(note: n, openPage: { detail = .page($0) },
                                 openProject: { session.opening = .project($0.id); openPlace(.vision) },
                                 openPerson: { detail = .person($0) })
                    case .collection(let c)?:
                        backBar("Collections")
                        CollectionPage(collection: c, showing: showingItem?.collection?.id == c.id ? showingItem : nil)
                    case .list(let l)?:
                        backBar("Collections")
                        ListPage(list: l, line: listLine, addRequest: addLine)
                    case .person(let p)?:
                        backBar("People")
                        PersonPage(person: p, openNote: { detail = .note($0) }, openPage: { detail = .page($0) })
                    default:
                        switch section {
                        case .notebook: NotebookOverview(open: { detail = .page($0) }, query: notebookQuery)
                        case .notes: NotesList(byTopic: notesByTopic, open: { detail = .note($0) }, add: newNote)
                        case .collections: CollectionsList(open: { detail = .collection($0) },
                                                           openList: { listLine = nil; detail = .list($0) }, namingList: $namingList,
                                                           addCollection: { addingCollection = true })
                        case .people: PeopleList(open: { detail = .person($0) }, add: { addingPerson = true })
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .miraPagePadding(miraLayout, top: 20, bottom: 80)
            }
            // A new tab or page starts at its top.
            .scrollPosition($scroll)
            // Writing a list: Done above the keyboard, and dragging the page down closes it (5.28).
            .keyboardDoneBar(writingList)
            .onChange(of: section) { scroll.scrollTo(edge: .top) }
            .onChange(of: detail) { scroll.scrollTo(edge: .top) }
            .background(MiraTheme.paper)
            .sheet(isPresented: $choosingNew, onDismiss: {
                switch choseNew {
                case .collection?: addingCollection = true
                case .list?: namingList = true
                default: break
                }
                choseNew = nil
            }) {
                ConfirmSheet(title: Self.newOnCollections.title, confirmLabel: Self.newOnCollections.list, danger: false,
                             secondaryLabel: Self.newOnCollections.collection, secondary: { choseNew = .collection },
                             equalChoices: true) { choseNew = .list }
            }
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
                // Photos saved before they were kept small shrink a few at a time.
                if session.commands.shrinkOldPhotos() > 0 { session.changed() }
            }
        }
    }

    private var writingList: Bool {
        if case .list? = detail { return true }
        return false
    }

    private var headerPage: HeaderPage {
        switch section {
        case .notebook: return .notebook
        case .notes: return .notes
        case .collections: return .collections
        case .people: return .people
        }
    }

    /// The tabs, and under them (or beside them on iPad and Mac) the list's one control. Never a
    /// count line or an add button: the floating + adds.
    private var header: some View {
        PageHeader("Library", sections: [(Section.notebook, "Notebook"), (.notes, "Notes"), (.collections, "Collections"), (.people, "People")],
                   selection: Binding(get: { section }, set: { section = $0; detail = nil }),
                   control: detail == nil ? headerPage.control : .none) {
            if detail == nil {
                switch section {
                case .notebook:
                    HeaderSearch("Search your handwriting", text: $notebookQuery)
                case .notes:
                    MiraSegment(HeaderPage.notesOrders.map { .init($0.0, $0.1) }, selection: $notesByTopic, fill: true)
                case .collections, .people:
                    EmptyView()
                }
            }
        }
    }

    private func newNote() {
        if let made = try? session.commands.addNote(title: "Untitled note") { session.show(made.1); detail = .note(made.0) }
    }

    private func newPage() {
        let made = session.commands.newPage(on: session.today)
        session.show(made.1)
        detail = .page(made.0.id)
    }

    private func backBar(_ label: String) -> some View {
        HStack {
            MiraBackLink(label, trim: 10) { detail = nil }
                .keyboardShortcut(.cancelAction)
            Spacer()
        }
    }
}

// MARK: - Notebook overview

/// Every page as a small thumbnail by month, each month saying how many aren't parsed. The search
/// field and Open notebook are in the page header.
struct NotebookOverview: View {
    let open: (UUID) -> Void
    /// What the header's search field holds.
    var query: String = ""
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var width: CGFloat = 1000
    @State private var parsing: UUID?
    /// What Parse read on a page, shown for her to check before anything is filed, as in the
    /// notebook (sweep 4: Parse here used to file without asking).
    @State private var review: ReviewBatch?

    var body: some View {
        let all = session.queries.pages()
        // By the page's date, newest month first, whatever was edited last (build 12).
        let months = session.queries.pagesByMonth(matching: query)
        let cols = sizeClass == .compact ? 2 : max(3, min(5, Int(width / 190)))
        VStack(alignment: .leading, spacing: 18) {
            if months.isEmpty {
                Text(query.isEmpty ? "Pages you write show here, by month." : "No page has those words.")
                    .font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            ForEach(months, id: \.month) { month, group in
                if let d = month {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(Labels.monthName(d.month)).font(MiraTheme.Fonts.serifItalic(30)).foregroundStyle(MiraTheme.ink)
                        Text(CountRules.section(group.count, page: all.count).map { "\(String(d.year)) · \($0) \($0 == 1 ? "page" : "pages")" } ?? String(d.year)).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                        // How many of this month's pages aren't parsed, beside its name (build 10:
                        // no count line under the header).
                        let unparsed = group.filter(\.hasUnparsedChanges).count
                        if unparsed > 0 {
                            Text("· \(unparsed) not parsed").font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                        }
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
        return [Self.rowTitle(p), date, p.hasUnparsedChanges ? "not parsed" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    /// What a page's row leads with: its heading, else its first line, typed or written. Nil
    /// for a page with nothing on it yet, which shows its date alone (build 14, 5.47).
    static func rowTitle(_ p: Page) -> String? {
        let first = p.heading ?? p.textLines.first?.text ?? p.shownLines.first?.text
        let words = first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return words.isEmpty ? nil : words
    }

    private func phoneRow(_ p: Page) -> some View {
        let day = LocalDay(iso: p.dayISO)
        let title = Self.rowTitle(p)
        return Button { open(p.id) } label: {
            HStack(spacing: 14) {
                PageThumbnail(page: p).frame(width: MiraTheme.Metrics.Cover.pageThumb.width, height: MiraTheme.Metrics.Cover.pageThumb.height)
                // Its heading or first line, then the date under it (build 14, 5.47).
                VStack(alignment: .leading, spacing: 2) {
                    if let title { Text(title).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(Color.miraNavy).lineLimit(3) }
                    if let day {
                        let date = "\(day.weekdayName.prefix(3)), \(Labels.shortMonthName(day.month)) \(day.day) · \(p.createdAt.formatted(date: .omitted, time: .shortened))"
                        if title != nil {
                            Text(date).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                        } else {
                            Text(date).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        }
                    }
                }
                Spacer()
                if p.hasUnparsedChanges {
                    // The month heading says how many aren't parsed; each row only marks it (UI review 11).
                    Dot(MiraTheme.accent)
                }
            }
            .padding(.vertical, 8)
            .edgeRule(.top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pageLabel(p))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(p.id) }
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
                    Dot(MiraTheme.accent, size: MiraTheme.Metrics.smallDot)
                    Text("not parsed ·").font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                    Button {
                        guard parsing == nil else { return }
                        parsing = p.id
                        Task {
                            // The same Parse as the Notebook's bar.
                            let batch = await session.readForReview(p)
                            parsing = nil
                            review = batch
                        }
                    } label: { Text(parsing == p.id ? "Parsing…" : "Parse").hitArea() }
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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let lines = page.textLines.map(\.text) + page.shownLines.filter { $0.bounds != nil }.sorted { $0.order < $1.order }.map(\.text)
        let q = highlight.trimmingCharacters(in: .whitespaces).lowercased()
        GeometryReader { g in
            let lh = max(12, g.size.height / 14.5)
            // A lit sheet in dark mode too, as the page itself.
            ZStack(alignment: .topLeading) {
                NotebookPaper.sheet(scheme)
                if page.paperID == "lined" {
                    Canvas { ctx, size in
                        var y = lh * 1.25
                        while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(MiraTheme.Notebook.rule)); y += lh }
                    }
                } else {
                    PaperPattern(paper: page.paperID, lineHeight: lh * 1.2)
                }
                VStack(alignment: .leading, spacing: 0) {
                    if let h = page.heading {
                        Text(h).font(MiraTheme.Fonts.hand(lh * 0.82)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineLimit(1).frame(height: lh, alignment: .bottom)
                    }
                    ForEach(Array(lines.prefix(12).enumerated()), id: \.offset) { _, t in
                        Text(t).font(MiraTheme.Fonts.hand(lh * 0.74)).wholeLetters().foregroundStyle(Color.miraNavy).lineLimit(1)
                            .frame(height: lh, alignment: .bottom)
                            .background(alignment: .bottomLeading) {
                                if !q.isEmpty && t.lowercased().contains(q) { Rectangle().fill(MiraTheme.accent2.opacity(0.4)).frame(height: lh * 0.45) }
                            }
                    }
                }
                .padding(.horizontal, g.size.width * 0.08)
                .padding(.top, lh * 0.25)
                .environment(\.colorScheme, .light)
            }
        }
        // Dimmed in dark mode, so a list of pages isn't a column of bright sheets (UI review 44).
        .overlay { if scheme == .dark { MiraTheme.paper.opacity(0.38).allowsHitTesting(false) } }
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
    /// The empty page's "Add a note" (build 14, 5.44).
    var add: () -> Void = {}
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
    @State private var deletingNote: Entry?
    @State private var expanded: Set<String> = []

    var body: some View {
        let notes = session.queries.notes()
        let pinned = notes.filter(\.isPinned)
        let cols = sizeClass == .compact ? 1 : width < 1000 ? 2 : 3
        VStack(alignment: .leading, spacing: 18) {
            if notes.isEmpty { EmptyShelf(.notes, add: add) }
            if !pinned.isEmpty {
                kicker("Pinned")
                grid(cols) { ForEach(pinned) { RuledNoteCard(note: $0, open: open) } }
            }
            if byTopic {
                // Pinned notes show once, under Pinned (build 13, 3.14: `!isPinned || true` showed
                // them twice). Their topic keeps its card, as does one she made with no note yet.
                let groups = Dictionary(grouping: notes.filter { !$0.isPinned }) { $0.topic ?? "" }
                let keys = NoteTopics.keys(noteTopics: notes.map(\.topic), made: madeTopics(notes))
                    .filter { !$0.isEmpty || !(groups[""] ?? []).isEmpty }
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
        .sheet(item: $deletingNote) { DeleteNoteSheet(note: $0) }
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
                Button("Delete topic") {
                    renaming = nil
                    // A made topic with no notes just goes; one with notes asks where they go.
                    if session.queries.notes().contains(where: { $0.topic == key }) { deleting = key }
                    else { session.preferences.madeTopics = (session.preferences.madeTopics ?? []).filter { $0 != key } }
                }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
            } else {
                // The topic keeps the whole width; the count and pencil go under it when tight.
                TitleRow(spacing: 8) {
                    Text(key.isEmpty ? "No topic" : key).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                } meta: {
                    if let n = CountRules.section(items.count, page: session.queries.notes().count) {
                        Text("\(n)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                    }
                } trailing: {
                    if !key.isEmpty {
                        // A whole finger's worth to tap, not the 12-point pencil alone (QA Q15).
                        Button { newName = key; renaming = key } label: {
                            LineIcon(.pencil, size: 12).foregroundStyle(MiraTheme.faint)
                                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }
                        .padding(.vertical, -14)
                            .buttonStyle(.plain).accessibilityLabel("Rename \(key)")
                    }
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) { Rule().offset(y: 6) }
            }
            if items.isEmpty && !key.isEmpty {
                let pinnedHere = session.queries.notes().contains { $0.isPinned && $0.topic == key }
                // The page's + adds a note; its Topic list offers this one (FloatingAddTests: no second add here).
                Text(pinnedHere ? "Its notes are pinned above." : "No notes yet. Add one with + and pick this topic.")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            // Five, then "+N more" (prototype library.js:672).
            let shown = expanded.contains(key) ? items : Array(items.prefix(CountRules.shown(items.count, limit: 5)))
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, n in
                Button { open(n) } label: { NoteRow(note: n) }
                    .buttonStyle(.plain)
                    .edgeRule(.bottom, when: i < shown.count - 1)
                    .contextMenu {
                        Button(n.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(n, !n.isPinned) } }
                        Button("Delete", role: .destructive) { deletingNote = n }
                    }
            }
            if items.count > shown.count {
                Button("+\(items.count - shown.count) more") { expanded.insert(key) }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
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

    /// Topics she made that no note has yet.
    private func madeTopics(_ notes: [Entry]) -> [String] {
        NoteTopics.stillEmpty(session.preferences.madeTopics ?? [], noteTopics: notes.map(\.topic))
    }

    /// "Add a topic" makes the topic and stays on the list (build 13, 3.14: it made an "Untitled
    /// note" and opened it). The card waits empty until a note joins it.
    private func addTopic() {
        let notes = session.queries.notes()
        let made = madeTopics(notes)
        guard let next = NoteTopics.adding(topicName, to: made, existing: notes.compactMap(\.topic)) else { topicFailed = true; return }
        session.preferences.madeTopics = next
        session.toasts.show(message: "Added \(next.last ?? "")")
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
        // A made topic with no notes yet is renamed where it's kept.
        if let made = session.preferences.madeTopics, made.contains(old), !session.queries.notes().contains(where: { $0.topic == old }) {
            session.preferences.madeTopics = made.map { $0 == old ? t : $0 }
            renaming = nil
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
        // The title has the row while the date and chips fit beside it whole; else they go under.
        let date = Text(note.createdAt.formatted(.dateTime.month(.abbreviated).day())).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
        Fits {
            HStack(alignment: .top, spacing: 10) {
                words
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 4) { date; NoteChips(note: note, vertical: true) }
            }
        } narrow: {
            VStack(alignment: .leading, spacing: 4) {
                words
                HStack(alignment: .firstTextBaseline, spacing: 8) { date; NoteChips(note: note, vertical: false) }
            }
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Titles get the room: two lines before "…" (adaptive layout rule 3; UI review 28).
            Text(note.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(2).multilineTextAlignment(.leading)
            if let first = note.body.split(separator: "\n").first {
                Text(String(first)).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.handInk).quietWords()
            }
        }
    }
}

/// The project and people a note is tied to, as small chips.
struct NoteChips: View {
    let note: Entry
    var vertical = false
    var body: some View {
        let chips = [note.project?.title].compactMap { $0 } + note.livePeople.map { "@" + $0.name.lowercased() }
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
    @State private var confirmDelete = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 26
    @ScaledMetric(relativeTo: .title3) private var titleHeight: CGFloat = 30
    /// A slight tilt, one way or the other, that straightens on press (prototype `--tilt`).
    private var tilt: Double { note.id.uuidString.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 2 == 0 ? 0.6 : -0.6 }
    var body: some View {
        Button { open(note) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(note.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).ownWords().frame(minHeight: titleHeight, alignment: .bottom)
                ForEach(Array(note.body.split(separator: "\n").prefix(4).enumerated()), id: \.offset) { _, l in
                    Text(String(l)).font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.handInk).ownWords().frame(minHeight: lineHeight, alignment: .bottom)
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
                    Canvas { [titleHeight, lineHeight] ctx, size in
                        var y: CGFloat = titleHeight + 8
                        while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(MiraTheme.Library.noteRule)); y += lineHeight }
                    }
                    Rule(MiraTheme.margin.opacity(0.6), axis: .vertical).padding(.leading, 11)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
            .overlay(alignment: .top) { BrassPin().offset(y: -5) }
            .miraCardShadow()
        }
        .buttonStyle(TiltPress(tilt: tilt))
        .contextMenu {
            Button(note.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(note, !note.isPinned) } }
            Button("Delete", role: .destructive) { confirmDelete = true }
        }
        .sheet(isPresented: $confirmDelete) { DeleteNoteSheet(note: note) }
    }
}

/// A small brass pushpin on a pinned note (prototype `.nt-pin`).
struct BrassPin: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [MiraTheme.Library.pinA, MiraTheme.Library.pinB], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 8))
            .frame(width: MiraTheme.Metrics.pin, height: MiraTheme.Metrics.pin)
            .shadow(color: MiraTheme.ink.opacity(0.25), radius: 1.5, y: 1.5)
            .accessibilityHidden(true)
    }
}

/// A card that sits a little crooked and straightens while pressed.
struct TiltPress: ButtonStyle {
    let tilt: Double
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .rotationEffect(.degrees(configuration.isPressed ? 0 : tilt))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(MiraTheme.Motion.spring, value: configuration.isPressed)
    }
}

/// "Delete …?": asked wherever a note is deleted, on its page or from a list (library review UI #9).
struct DeleteNoteSheet: View {
    let note: Entry
    var deleted: () -> Void = {}
    @Environment(MiraSession.self) private var session
    var body: some View {
        ConfirmSheet(title: "Delete \(note.title.isEmpty ? "this note" : "“\(note.title)”")?", message: DeleteWords.goesToTrash, confirmLabel: "Delete") {
            session.perform { $0.delete(note) }
            deleted()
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

/// A note's page: the title, "Ideas · Dec 15" (the topic is the menu that moves it), pinned and
/// delete; the note as text to edit; links and the page it came from.
struct NotePage: View {
    let note: Entry
    let openPage: (UUID) -> Void
    let openProject: (Project) -> Void
    var openPerson: (Person) -> Void = { _ in }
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
                TitleField("Title", text: $title, submit: save)
                    .font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                    // An emptied title goes back to what it was.
                    .onChange(of: title) { _, t in if t.isEmpty && !note.title.isEmpty { title = note.title } }
                topicLine
                // "New topic…" names one right under the menu it came from.
                newTopicRow.padding(.top, 8)
            }
            // One layout whose axis changes, so turning the iPad or resizing a window keeps the
            // editor (and its keyboard and cursor) instead of building a new one.
            let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            layout {
                VStack(alignment: .leading, spacing: 14) { toolbar; paper }.frame(maxWidth: .infinity)
                VStack(spacing: 14) { links; fromPage }.frame(width: wide ? 250 : nil).frame(maxWidth: wide ? nil : .infinity)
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
        .sheet(isPresented: $confirmDelete) { DeleteNoteSheet(note: note) }
    }

    /// The words under the title: the topic is itself the menu that moves the note, then the
    /// day it was made. The button row no longer repeats it, cut to "Thi…" (build 14 review, S).
    private var topicLine: some View {
        let day = note.createdAt.formatted(.dateTime.month(.abbreviated).day())
        return HStack(spacing: 6) {
            topicMenu
            Text("·").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.faint).accessibilityHidden(true)
            Text(day).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).fixedSize()
        }
    }

    /// Same choices the old Topic button had: her topics (with the ones she made that no note
    /// has yet, build 13, 3.14), "No topic", and "New topic…", which opens the name row.
    private var topicMenu: some View {
        let topics = NoteTopics.keys(noteTopics: session.queries.notes().compactMap(\.topic), made: session.preferences.madeTopics ?? []).filter { !$0.isEmpty }
        return MiraMenu {
            topicChoice("No topic", nil)
            ForEach(topics, id: \.self) { topicChoice($0, $0) }
            Divider()
            Button("New topic…") { newTopic = "" }
        } label: {
            HStack(spacing: 4) {
                // With no topic the line still offers one, quietly.
                Text(note.topic ?? "Add a topic")
                    .font(MiraTheme.Fonts.inter(13).weight(.medium))
                    .foregroundStyle(note.topic == nil ? MiraTheme.faint : MiraTheme.sub)
                    .lineLimit(1)
                LineIcon(.chev, size: 10).foregroundStyle(MiraTheme.faint)
            }
            .contentShape(Rectangle())
            .hitArea(minWidth: 0)
        }
        .accessibilityLabel(note.topic.map { "Topic: \($0)" } ?? "Topic: none")
        .accessibilityHint("Moves the note to another topic")
    }

    /// One line of the topic menu, ticked when it's the note's.
    private func topicChoice(_ label: String, _ topic: String?) -> some View {
        Button { moveTo(topic) } label: {
            if (note.topic ?? "") == (topic ?? "") { Label(label, systemImage: "checkmark") } else { Text(label) }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            // Notes are typed; to write by hand, use the Notebook.
            Text(wordCount)
                .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
            Spacer()
            copyButton
            Button(note.isPinned ? "Pinned" : "Pin") { session.perform { $0.setPinned(note, !note.isPinned) } }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 11).frame(height: MiraTheme.Metrics.pillHeight)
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
            // Opened by "New topic…" in the topic menu under the title.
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
            Clipboard.copy(text)
            session.toasts.show(message: "Text copied")
        } label: { HStack(spacing: 5) { LineIcon(.copy, size: 11); Text("Copy text") } }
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
            // A lit sheet in dark mode too, with ink on it (prototype library.css:800).
            MiraTheme.Library.sheet
            Rule(MiraTheme.margin.opacity(0.7), weight: MiraTheme.Metrics.marginRule, axis: .vertical).padding(.leading, 34).allowsHitTesting(false)
            if text.isEmpty {
                Text("Start typing…")
                    .font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.Library.sheetInk.opacity(0.4))
                    .padding(.leading, 53).padding(.top, 26)
                    .allowsHitTesting(false)
            }
            // Serif 17 with a 1.7 line height, as the prototype's text mode (library.css:270).
            TextEditor(text: $text)
                .font(MiraTheme.Fonts.serif(17))
                .foregroundStyle(MiraTheme.Library.sheetInk)
                .lineSpacing(12)
                .scrollContentBackground(.hidden)
                .focused($writing)
                .padding(.leading, 48).padding(.trailing, 22).padding(.top, 18).padding(.bottom, 18)
                .accessibilityLabel("Note")
                // Read line by line while she isn't typing in it (QA Q16).
                .accessibilityValue(writing ? text : SpokenLines.read(text))
        }
        // Fills the screen below the title, like a notepad page.
        .containerRelativeFrame(.vertical, alignment: .top) { h, _ in max(h - 230, width >= 600 ? 620 : 440) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.line.opacity(0.5)))
        .miraCardShadow()
        .environment(\.colorScheme, .light)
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
        let people = note.livePeople
        if note.project != nil || !people.isEmpty {
            Card {
                Text("LINKS").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                if let p = note.project { Button { openProject(p) } label: { linkRow("Project", p.title, icon: .book) }.buttonStyle(PressScale()) }
                ForEach(people) { person in Button { openPerson(person) } label: { linkRow("Person", person.name, icon: .person) }.buttonStyle(PressScale()) }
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
            LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        // Shown inside a Button, which gives it the trait and the press.
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var fromPage: some View {
        if let line = note.sourceLine, !line.isErased, let page = line.page, page.deletedAt == nil, let d = LocalDay(iso: page.dayISO) {
            Button { openPage(page.id) } label: {
                Card {
                    HStack(spacing: 14) {
                        PageThumbnail(page: page).frame(width: MiraTheme.Metrics.Cover.pageThumbLarge.width, height: MiraTheme.Metrics.Cover.pageThumbLarge.height)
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
