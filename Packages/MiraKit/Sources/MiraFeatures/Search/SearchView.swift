import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Search (prototype `/search`): one field across everything, with "Ask Mira" inside it.
/// Empty, it shows your recent searches, places to jump to, the latest things you added and
/// a line from your pages. Typing shows matches, with handwritten lines that match.
/// Date words ("tomorrow", "this week", "friday") narrow the results to those days.
public struct SearchView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var text = ""
    @State private var kinds: Set<SearchKind> = []
    @State private var editing: EditorTarget?
    @State private var recent: [String] = SearchView.loadRecent()
    @State private var width: CGFloat = 1000
    @FocusState private var focused: Bool

    public init() {}

    static let recentKey = "mira.recentSearches"
    static func loadRecent() -> [String] {
        if let saved = UserDefaults.standard.stringArray(forKey: recentKey) { return saved }
        return UserDefaults.standard.bool(forKey: "MiraPreviewWorld") ? ["venue", "ch 7", "zoya", "pricing", "jan"] : []
    }

    public var body: some View {
        let _ = session.revision
        // Two columns on the Mac and iPad landscape; one on iPad portrait and iPhone, as the prototype.
        let wide = width >= 900
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Search").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                field
                if text.trimmingCharacters(in: .whitespaces).isEmpty {
                    if wide {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) { recentCard; jumpCard }.frame(maxWidth: .infinity)
                            VStack(spacing: 16) { latestCard; pagesCard }.frame(maxWidth: .infinity)
                        }
                    } else {
                        recentCard; jumpCard; latestCard; pagesCard
                    }
                } else {
                    results
                }
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
            .padding(.bottom, 60)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .task {
            // A beat after the page appears, so focus lands on the Mac too (⌘K).
            try? await Task.sleep(for: .milliseconds(200))
            focused = true
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
    }

    private var field: some View {
        HStack(spacing: 10) {
            LineIcon(.search, size: 17).foregroundStyle(MiraTheme.sub)
            TextField("Search everything", text: $text)
                .font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .focused($focused).submitLabel(.search)
                .onSubmit { remember(text) }
            if !text.isEmpty {
                Button { text = ""; kinds = []; focused = true } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint) }
                    .buttonStyle(.plain).accessibilityLabel("Clear")
            }
            Button {
                session.pendingQuestion = text.isEmpty ? nil : text
                openPlace(.ask)
            } label: {
                HStack(spacing: 6) { Orb(size: 14, breathes: false); Text("Ask Mira") }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 11).frame(height: 32)
                    .background(MiraTheme.accent2.opacity(0.3), in: Capsule())
            }
            .buttonStyle(PressScale())
        }
        .padding(.leading, 16).padding(.trailing, 6).frame(height: 52)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.07), radius: 10, y: 5)
    }

    @ViewBuilder
    private var recentCard: some View {
        if !recent.isEmpty {
            Card {
                Text("Recent").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                FlowLayout(spacing: 6) {
                    ForEach(recent, id: \.self) { r in
                        Button { text = r; kinds = [] } label: {
                            HStack(spacing: 5) { LineIcon(.search, size: 10); Text(r) }
                                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.ink)
                                .padding(.horizontal, 10).frame(height: 26).background(MiraTheme.chip, in: Capsule())
                        }
                        .buttonStyle(PressScale())
                    }
                }
            }
        }
    }

    private var jumpCard: some View {
        let today = session.today
        let week = today.startOfWeek(session.weekStart)
        let end = week.adding(days: 6)
        let people = session.queries.people(today: today).count
        let collections = session.queries.collections().count
        return Card {
            Text("Jump to").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
            jumpRow(.sun, "Today", "\(today.weekdayName), \(Labels.shortMonthName(today.month)) \(today.day)") { openPlace(.today) }
            jumpRow(.chevR, "This week", week.month == end.month
                    ? "\(Labels.shortMonthName(week.month)) \(week.day) to \(end.day)"
                    : "\(Labels.shortMonthName(week.month)) \(week.day) to \(Labels.shortMonthName(end.month)) \(end.day)") { openPlace(.calendar) }
            jumpRow(.dots, "People", people == 1 ? "1 person · birthdays" : "\(people) people · birthdays") { session.opening = .people; openPlace(.library) }
            jumpRow(.book, "Collections", collections == 1 ? "1 collection" : "\(collections) collections") { session.opening = .collections; openPlace(.library) }
        }
    }

    private func jumpRow(_ icon: MiraIcon, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                LineIcon(icon, size: 13).foregroundStyle(MiraTheme.sub).frame(width: 18)
                Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Text(sub).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
            }
            .frame(minHeight: 38)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var latestCard: some View {
        let latest = session.queries.latest(5)
        return Card {
            Text("Latest").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
            if latest.isEmpty {
                Text("Things you add show here.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(latest) { e in
                Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                    HStack(spacing: 10) {
                        kindMark(e.kind).frame(width: 16)
                        if let written = e.sourceLine?.shownText {
                            Text(written).font(MiraTheme.Fonts.hand(19)).foregroundStyle(Color.miraNavy).lineLimit(1)
                        } else {
                            Text(e.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        }
                        Spacer()
                        Text(sub(e)).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                        LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
                    }
                    .frame(minHeight: 36)
                    .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var pagesCard: some View {
        let q = text.isEmpty ? (recent.first ?? "") : text
        let lines = session.queries.pageLines(matching: q, limit: 3)
        if !lines.isEmpty {
            Card {
                Text("From your pages").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    Text(highlight(l.text, q))
                        .font(MiraTheme.Fonts.hand(20)).foregroundStyle(Color.miraNavy)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(MiraTheme.line))
                }
            }
        }
    }

    @ViewBuilder
    private var results: some View {
        let hits = session.queries.search(text, kinds: kinds.isEmpty ? Set(SearchKind.allCases) : kinds,
                                          today: session.today, weekStart: session.weekStart)
        FlowLayout(spacing: 6) {
            ForEach(SearchKind.allCases, id: \.self) { k in
                ChipButton(k.label, isOn: kinds.contains(k)) {
                    if kinds.contains(k) { kinds.remove(k) } else { kinds.insert(k) }
                }
            }
        }
        if hits.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Nothing for “\(text)”").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
                Button {
                    session.pendingQuestion = text
                    openPlace(.ask)
                } label: { HStack(spacing: 6) { Orb(size: 14, breathes: false); Text("Ask Mira instead") } }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
        } else {
            Card {
                ForEach(hits.prefix(60)) { hit in
                    Button { remember(text); open(hit.doc) } label: {
                        HStack(spacing: 10) {
                            docMark(hit.doc.kind).frame(width: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(hit.doc.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                                Text(what(hit.doc)).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                            }
                            Spacer()
                            if let d = hit.doc.day {
                                Text(Labels.day(d, today: session.today)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                            }
                        }
                        .frame(minHeight: 42)
                        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        pagesCard
    }

    private func sub(_ e: Entry) -> String {
        let today = session.today
        if e.kind == .note { return "note · \(Labels.shortMonthName(LocalDay(e.createdAt).month)) \(LocalDay(e.createdAt).day)" }
        if let p = e.sourceLine?.page, let d = LocalDay(iso: p.dayISO) {
            return "\(d.weekdayName.prefix(3)), \(Labels.shortMonthName(d.month)) \(d.day) · your page"
        }
        if let d = e.day { return Labels.day(d, today: today).lowercased() }
        return "anytime"
    }

    @ViewBuilder
    private func kindMark(_ kind: EntryKind) -> some View {
        switch kind {
        case .event: Circle().fill(MiraTheme.ink).frame(width: 6, height: 6)
        case .note: VStack(spacing: 2) { ForEach(0..<3) { _ in Rectangle().fill(MiraTheme.ink).frame(width: 9, height: 1.3) } }
        default: RoundedRectangle(cornerRadius: 2.5).strokeBorder(MiraTheme.ink, lineWidth: 1.3).frame(width: 10, height: 10)
        }
    }

    @ViewBuilder
    private func docMark(_ kind: SearchKind) -> some View {
        switch kind {
        case .item: kindMark(.task)
        case .note: kindMark(.note)
        case .person: LineIcon(.person, size: 12).foregroundStyle(MiraTheme.ink)
        case .collection: LineIcon(.book, size: 12).foregroundStyle(MiraTheme.ink)
        case .project: Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.3).frame(width: 10, height: 10)
        }
    }

    private func highlight(_ s: String, _ q: String) -> AttributedString {
        var a = AttributedString(s)
        if !q.isEmpty, let r = a.range(of: q, options: .caseInsensitive) {
            a[r].backgroundColor = MiraTheme.accent2.opacity(0.35)
        }
        return a
    }

    private func remember(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespaces).lowercased()
        guard !t.isEmpty else { return }
        recent = Array(([t] + recent.filter { $0 != t }).prefix(6))
        UserDefaults.standard.set(recent, forKey: Self.recentKey)
    }

    /// What a result is, in one word or two: "Task", "Event", "Note", "Person", "in Books"
    /// (it showed the filter's plural, "Tasks and events", QA Dec 19).
    private func what(_ doc: SearchDoc) -> String {
        switch session.queries.target(of: doc) {
        case .entry(let e)?: return e.kind == .event ? "Event" : e.kind == .note ? "Note" : "Task"
        case .person?: return "Person"
        case .collection?: return "Collection"
        case .item(let i)?: return i.collection.map { "in \($0.title)" } ?? "In your Library"
        case .project?: return "Project"
        case nil: return doc.kind.label
        }
    }

    private func open(_ doc: SearchDoc) {
        switch session.queries.target(of: doc) {
        case .entry(let e)?: editing = EditorTarget(mode: .edit(e, day: e.day))
        case .project(let p)?: session.opening = .project(p.id); openPlace(.vision)
        case .person(let p)?: session.opening = .person(p.id); openPlace(.library)
        case .collection(let c)?: session.opening = .collection(c.id); openPlace(.library)
        case .item(let i)?:
            if let c = i.collection { session.opening = .collection(c.id) }
            openPlace(.library)
        case nil: break
        }
    }
}

extension SearchKind {
    var label: String {
        switch self {
        case .item: return "Tasks and events"
        case .note: return "Notes"
        case .person: return "People"
        case .collection: return "Collections"
        case .project: return "Projects"
        }
    }
}
