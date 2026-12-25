import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Search (prototype `/search`): one field across everything, with "Ask Mira" inside it.
/// Empty, it shows your recent searches and places to jump to (and on iPad and Mac the latest
/// things you added and a line from your pages). Typing shows matches grouped by what they are,
/// with a filter and counts. Date words ("tomorrow", "this week", "friday") narrow to those days.
public struct SearchView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.openPlace) private var openPlace
    /// Kept across visits: back from a result, Search still holds the query and its results.
    @State private var text = SearchView.lastQuery
    @MainActor static var lastQuery = ""
    /// Set as a result opens in another place, so that place offers "‹ Search" back to these
    /// results (QA Q8: back from a project went to Projects and the search was gone).
    @MainActor static var leavingForResult = false
    /// Set as a result opens in another place and still set when "‹ Search" brings her back:
    /// coming back to the results doesn't put the cursor in the field (build 14 review, U).
    /// Only a fresh open of Search focuses it.
    @MainActor static var returningFromResult = false
    @State private var filter: Group?
    @State private var editing: EditorTarget?
    @Environment(\.editFromQuickSearch) private var editFromQuickSearch
    @State private var recent: [String] = SearchView.loadRecent()
    @State private var opened: [String] = UserDefaults.standard.stringArray(forKey: SearchOpened.key) ?? []
    /// The index, built once per change to her data, not on every keystroke.
    @State private var cache = DocCache()
    @State private var hits: [SearchHit] = []
    @State private var searched = ""
    @FocusState private var focused: Bool

    public init() {}

    /// The result groups and the filter's choices (prototype `group()`).
    /// People first, then her plans (UX review: a person came after the tasks).
    enum Group: String, CaseIterable, Hashable {
        case people, items, notes, collections, lists, handwriting, dates

        var label: String {
            switch self {
            case .items: return "Plans"
            case .handwriting: return "Handwriting"
            case .notes: return "Notes"
            case .people: return "People"
            case .collections: return "Collections"
            case .lists: return "Lists"
            case .dates: return "Dates"
            }
        }

        init(_ kind: SearchKind) {
            switch kind {
            case .item, .habit, .project, .routine, .tracker: self = .items
            case .handwriting: self = .handwriting
            case .note: self = .notes
            case .person: self = .people
            case .collection: self = .collections
            // Lists have their own section, called what they are (5.52).
            case .list: self = .lists
            case .date: self = .dates
            }
        }
    }

    static let recentKey = "mira.recentSearches"
    static func loadRecent() -> [String] {
        if let saved = UserDefaults.standard.stringArray(forKey: recentKey) { return saved }
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "MiraPreviewWorld") ? ["venue", "ch 7", "zoya", "pricing", "jan"] : []
        #else
        return []
        #endif
    }

    private var phone: Bool { miraLayout.isPhone }

    public var body: some View {
        // Two columns on the Mac and iPad landscape; one on iPad portrait and iPhone, as the
        // prototype. By orientation, not width, so a 13-inch iPad in portrait stays one column.
        let wide = miraLayout.isWide
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Search").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                field
                if text.trimmingCharacters(in: .whitespaces).isEmpty {
                    if wide {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) { openedCard; recentCard; jumpCard }.frame(maxWidth: .infinity)
                            VStack(spacing: 16) { latestCard; pagesCard }.frame(maxWidth: .infinity)
                        }
                    } else if phone {
                        // iPhone: Recent and Jump to only.
                        openedCard; recentCard; jumpCard
                    } else {
                        openedCard; recentCard; jumpCard; latestCard; pagesCard
                    }
                } else {
                    results
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .miraPagePadding(miraLayout, top: 20, bottom: 80)
        }
        .background(MiraTheme.paper)
        .task {
            if let pending = session.pendingSearch { session.pendingSearch = nil; text = pending }
            // Back from a result: the results as she left them, with no keyboard over them (U).
            if SearchView.returningFromResult {
                SearchView.returningFromResult = false
                return
            }
            // Ready to type the moment it opens (UX review: typing went nowhere).
            try? await Task.sleep(for: .milliseconds(200))
            focused = true
        }
        .onChange(of: text) { SearchView.lastQuery = text }
        .onChange(of: session.pendingSearch) {
            if let pending = session.pendingSearch { session.pendingSearch = nil; text = pending }
        }
        // A short pause after typing (as the prototype's 160 ms), then the match runs off the
        // main thread on the index built for this revision.
        .task(id: "\(text)|\(session.revision)") {
            let q = text
            guard !q.trimmingCharacters(in: .whitespaces).isEmpty else { hits = []; searched = ""; return }
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { return }
            let today = session.today, weekStart = session.weekStart
            // A date on its own ("friday") also offers that day.
            let all = [session.queries.dayDoc(for: q, today: today)].compactMap { $0 } + index()
            // Open tasks before done ones, each in the order the match gave (build 14 review, Y).
            let found = await Task.detached { Search.openFirst(Search.run(q, in: all, today: today, weekStart: weekStart)) }.value
            guard !Task.isCancelled else { return }
            hits = found
            searched = q
            if let f = filter, !found.contains(where: { Group($0.doc.kind) == f }) { filter = nil }
        }
        // A result opened over Search hands the field back unfocused when it closes (U).
        .sheet(item: $editing, onDismiss: { focused = false }) { EditorSheet(target: $0) }
    }

    /// The index for the current revision.
    private func index() -> [SearchDoc] {
        if cache.revision != session.revision {
            cache.docs = session.queries.searchDocs(today: session.today) + session.queries.dateDocs(today: session.today)
            cache.revision = session.revision
        }
        return cache.docs
    }

    /// Held by reference, so filling it while drawing doesn't count as a state change.
    final class DocCache {
        var docs: [SearchDoc] = []
        var revision = -1
    }

    private var field: some View {
        HStack(spacing: 10) {
            LineIcon(.search, size: 17).foregroundStyle(MiraTheme.sub)
            TextField("Search everything", text: $text)
                .font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .focused($focused)
                // The plain grey return, as in Quick Add: the system's Search key is always its own
                // blue, off Mira's colours (final recheck F6). Results show as she types anyway.
                .submitLabel(.return)
                // A name is searched as typed: no capitals, no "zoya" turned into "Soya".
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .onSubmit { remember(text) }
            if !text.isEmpty {
                Button { text = ""; SearchView.lastQuery = ""; filter = nil; focused = true } label: {
                    LineIcon(.close, size: 11).foregroundStyle(MiraTheme.sub)
                        .frame(width: 28, height: 28).background(MiraTheme.paper2, in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Clear")
            }
            Button {
                session.pendingQuestion = text.isEmpty ? nil : text
                openPlace(.ask)
            } label: {
                HStack(spacing: 6) {
                    Orb(size: 14, breathes: false)
                    // iPhone: the orb only, so the field keeps its room.
                    if !phone { Text("Ask Mira") }
                }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                .padding(.horizontal, phone ? 9 : 11).frame(height: 32)
                .background(MiraTheme.accent2.opacity(0.3), in: Capsule())
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Ask Mira")
        }
        .padding(.leading, 16).padding(.trailing, 6).frame(minHeight: 52)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
        .miraCardShadow()
    }

    /// What was opened last, before anything is typed (5.52).
    @ViewBuilder
    private var openedCard: some View {
        let docs = opened.compactMap(SearchOpened.doc).filter { session.queries.target(of: $0) != nil }
        if !docs.isEmpty {
            Card {
                Text("Opened lately").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                ForEach(docs) { d in
                    Button { open(d) } label: {
                        Text(d.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: HitSize.full, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var recentCard: some View {
        if !recent.isEmpty {
            Card {
                Text("Recent").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                FlowLayout(spacing: 6) {
                    ForEach(recent, id: \.self) { r in
                        Button { text = r; filter = nil } label: {
                            HStack(spacing: 5) { LineIcon(.search, size: 10); Text(r).lineLimit(1) }
                                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.ink)
                                .padding(.horizontal, 10).frame(height: 26).background(MiraTheme.chip, in: Capsule())
                                .hitArea(minHeight: HitSize.chip)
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
            jumpRow(.calendar, "This week", week.month == end.month
                    ? "\(Labels.shortMonthName(week.month)) \(week.day) to \(end.day)"
                    : "\(Labels.shortMonthName(week.month)) \(week.day) to \(Labels.shortMonthName(end.month)) \(end.day)") {
                session.opening = .week(today); openPlace(.calendar)
            }
            // Nothing there, no row: no "0 people" (5.52).
            if people > 0 {
                jumpRow(.person, "People", people == 1 ? "1 person · birthdays" : "\(people) people · birthdays") { session.opening = .people; openPlace(.library) }
            }
            if collections > 0 {
                jumpRow(.book, "Collections", collections == 1 ? "1 collection" : "\(collections) collections") { session.opening = .collections; openPlace(.library) }
            }
        }
    }

    private func jumpRow(_ icon: MiraIcon, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                LineIcon(icon, size: 13).foregroundStyle(MiraTheme.sub).frame(width: 18)
                // The words go under the title when both don't fit whole; the chevron stays.
                TitleRow {
                    Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                } trailing: {
                    Text(sub).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(2)
                }
                LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
            }
            .frame(minHeight: 38)
            .miraHover(.wash, radius: 8)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var latestCard: some View {
        let _ = session.revision
        let latest = session.queries.latest(5)
        return Card {
            Text("Latest").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
            if latest.isEmpty {
                Text("Things you add show here.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(latest) { e in
                let doc = SearchDoc(id: "e:\(e.id.uuidString)", kind: e.kind == .note ? .note : .item, title: e.title,
                                    day: e.day, sub: SearchWords.sub(entry: e), isEvent: e.kind == .event)
                Button { open(doc) } label: {
                    HStack(spacing: 10) {
                        ItemMark(doc: doc, size: 22)
                        // The title across the row, with what it is under it.
                        VStack(alignment: .leading, spacing: 1) {
                        // The title it was filed with, not the words on the page ("Call mom", not
                        // "Call mom friday at 6pm"), still in her hand when it came from a page.
                        if e.sourceLine != nil {
                            Text(e.title).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(Color.miraNavy).ownWords()
                        } else {
                            EmojiTitle(e.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).ownWords()
                        }
                        if !doc.sub.isEmpty { Text(doc.sub).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).quietWords() }
                        }
                        Spacer(minLength: 6)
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

    /// A line from her pages for the last thing she searched, by the same matcher as everything else.
    @ViewBuilder
    private var pagesCard: some View {
        let q = recent.first ?? ""
        let lines = q.isEmpty ? [] : Array(Search.run(q, in: index(), kinds: [.handwriting], today: session.today, weekStart: session.weekStart).prefix(3))
        if !lines.isEmpty {
            Card {
                Text("From your pages").font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                ForEach(lines) { l in inkRow(l.doc, query: q) }
            }
        }
    }

    // MARK: Results

    @ViewBuilder
    private var results: some View {
        let byGroup = Dictionary(grouping: hits, by: { Group($0.doc.kind) })
        let shownGroups = Group.allCases.filter { byGroup[$0]?.isEmpty == false && (filter == nil || filter == $0) }
        // One choice at a time: All, then each group with its count; empty groups are hidden.
        // Only when there's more than one kind to choose between.
        let groups = Group.allCases.filter { byGroup[$0]?.isEmpty == false }
        if groups.count > 1 {
            FlowLayout(spacing: 6) {
                ChipButton("All \(hits.count)", isOn: filter == nil) { filter = nil }
                ForEach(groups, id: \.self) { g in
                    ChipButton("\(g.label) \(byGroup[g]?.count ?? 0)", isOn: filter == g) { filter = filter == g ? nil : g }
                }
            }
        }
        if !phone, !hits.isEmpty {
            Text("\(hits.count) \(hits.count == 1 ? "result" : "results") for “\(searched)”")
                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
        }
        if hits.isEmpty, searched == text {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nothing for “\(text)”").font(MiraTheme.Fonts.serifItalic(26)).foregroundStyle(MiraTheme.ink)
                Button {
                    session.pendingQuestion = text
                    openPlace(.ask)
                } label: { HStack(spacing: 6) { Orb(size: 14, breathes: false); Text("Ask Mira instead") } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                trashOffer
            }
            .padding(.vertical, 12)
        } else {
            ForEach(shownGroups, id: \.self) { g in
                let found = byGroup[g] ?? []
                // The day that was typed comes first among Dates.
                let all = g == .dates ? found.filter { $0.id.hasPrefix("d:") } + found.filter { !$0.id.hasPrefix("d:") } : found
                // 3 a group on iPhone, 4 elsewhere; filtered to one group, all of them.
                let cap = filter == g ? all.count : (phone ? 3 : 4)
                Card {
                    TitleRow {
                        Text(g.label).font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                    } meta: {
                        Text("\(all.count)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                    }
                    ForEach(all.prefix(cap)) { hit in
                        switch g {
                        case .handwriting: inkRow(hit.doc, query: searched)
                        case .dates: dateRow(hit.doc)
                        default: resultRow(hit.doc)
                        }
                    }
                    if all.count > cap {
                        Button("+\(all.count - cap) more") { filter = g }
                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                }
            }
        }
    }

    /// Nothing found: Trash may have it (spec 3.2). Said only when Trash has anything in it, with
    /// how many there match. Trash lives in Settings › Data.
    @ViewBuilder
    private var trashOffer: some View {
        if let n = session.queries.trashMatches(text, today: session.today) {
            VStack(alignment: .leading, spacing: 4) {
                if n > 0 {
                    Text(n == 1 ? "1 thing in Trash matches." : "\(n) things in Trash match.")
                        .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                }
                Button("Look in Trash") {
                    remember(text)
                    session.settingsPage = SearchView.trashPage
                    openPlace(.settings)
                }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                .frame(minHeight: 44)
            }
        }
    }

    /// The Settings page Trash is on: its own page since build 13 (3.2). It opened Data, where
    /// Trash no longer is.
    static let trashPage = SettingsView.SettingsPage.trash.rawValue

    /// A task's result ticks, with Undo, and its name opens it (5.97): the square in front
    /// was drawn like a tick box but did nothing.
    private func tickable(_ doc: SearchDoc) -> Entry? {
        guard doc.kind == .item, !doc.isEvent, case .entry(let e)? = session.queries.target(of: doc),
              e.kind == .task else { return nil }
        return e
    }

    @ViewBuilder
    private func resultRow(_ doc: SearchDoc) -> some View {
        if let task = tickable(doc) {
            HStack(spacing: 10) {
                // A repeating task ticks for the day the result names, else today.
                let day = task.isRepeating ? (doc.day ?? session.today) : nil
                let done = day.map { session.queries.isDone(task, on: $0) } ?? task.isDone
                Check(isDone: done, size: 20, label: task.title) { session.tick(task, on: day) }
                openRow(doc, mark: false)
            }
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: MiraTheme.Metrics.hairline) }
        } else {
            openRow(doc, mark: true)
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: MiraTheme.Metrics.hairline) }
        }
    }

    private func openRow(_ doc: SearchDoc, mark: Bool) -> some View {
        Button { remember(text); open(doc) } label: {
            HStack(spacing: 10) {
                if mark { ItemMark(doc: doc, size: doc.kind == .collection ? 30 : 24) }
                VStack(alignment: .leading, spacing: 1) {
                    // A person's emoji is their avatar beside the name, so it isn't said twice.
                    Text(highlight(doc.kind == .person ? doc.title.withoutLeadingEmoji : doc.title.emojiSpaced, searched))
                        .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    if doc.kind == .note, let snippet = snippet(doc.body, searched) {
                        Text(highlight(snippet, searched)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                    }
                    let sub = subWithoutDay(doc)
                    if !sub.isEmpty {
                        // A person's line (who they are, their birthday) gets room to be read.
                        Text(sub).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                            .lineLimit(doc.kind == .person ? 3 : 1).multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 6)
                if let d = doc.day, doc.kind != .note {
                    Text(Labels.day(d, today: session.today)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        .lineLimit(1).fixedSize()
                }
            }
            .frame(minHeight: 42)
            .miraHover(.wash, radius: 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([doc.title, doc.sub].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Opens \(doc.title)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { remember(text); open(doc) }
    }

    /// The sub line without the date the row already shows on its right ("task · Dec 21" and
    /// "Today" said the same thing twice).
    private func subWithoutDay(_ doc: SearchDoc) -> String {
        guard let d = doc.day, doc.kind != .note else { return doc.sub }
        let date = "\(Labels.shortMonthName(d.month)) \(d.day)"
        for tail in [" · " + date] where doc.sub.hasSuffix(tail) { return String(doc.sub.dropLast(tail.count)) }
        return doc.sub
    }

    /// A birthday, a deadline or a day: the date on a small stamp, then what it is (`.sy-sr-date`).
    private func dateRow(_ doc: SearchDoc) -> some View {
        Button { remember(text); open(doc) } label: {
            HStack(spacing: 12) {
                if let d = doc.day {
                    VStack(spacing: 0) {
                        Text(Labels.shortMonthName(d.month).uppercased()).font(MiraTheme.Fonts.inter(9).weight(.bold)).tracking(0.9)
                            .foregroundStyle(MiraTheme.accent)
                        Text("\(d.day)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                    }
                    .lineLimit(1).fixedSize()
                    .frame(minWidth: 44, minHeight: 46)
                    .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(MiraTheme.line))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(highlight(doc.title.emojiSpaced, searched)).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Text(doc.sub).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).quietWords()
                }
                Spacer(minLength: 6)
                LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
            }
            .padding(.vertical, 5)
            .miraHover(.wash, radius: 8)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([doc.title, doc.day.map { Labels.day($0, today: session.today) } ?? "", doc.sub]
            .filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Opens \(doc.title)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { remember(text); open(doc) }
    }

    /// A handwritten line: in her hand, with the page it's on and what it became; tapping it
    /// opens that page.
    private func inkRow(_ doc: SearchDoc, query: String) -> some View {
        Button { remember(text); open(doc) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(highlight(doc.title, query)).font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(Color.miraNavy)
                Text(inkLabel(doc)).font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            .padding(.horizontal, 14).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(MiraTheme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the page")
    }

    /// "Tue, Dec 15 · your page · task".
    private func inkLabel(_ doc: SearchDoc) -> String {
        var parts: [String] = []
        if let d = doc.day { parts.append("\(d.weekdayName.prefix(3)), \(Labels.shortMonthName(d.month)) \(d.day)") }
        parts.append("your page")
        if !doc.sub.isEmpty { parts.append(doc.sub) }
        return parts.joined(separator: " · ")
    }

    /// The part of a note's body around the first match.
    private func snippet(_ body: String, _ q: String) -> String? {
        let b = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !b.isEmpty else { return nil }
        let word = q.split(separator: " ").first.map(String.init) ?? q
        guard let r = b.range(of: word, options: .caseInsensitive) else { return String(b.prefix(90)) }
        let start = b.index(r.lowerBound, offsetBy: -30, limitedBy: b.startIndex) ?? b.startIndex
        return (start > b.startIndex ? "…" : "") + String(b[start...].prefix(110))
    }

    /// Marks each searched word where it starts a word, with the highlighter.
    private func highlight(_ s: String, _ q: String) -> AttributedString {
        var a = AttributedString(s)
        for w in q.split(whereSeparator: { $0.isWhitespace }).map(String.init) where !w.isEmpty {
            if let r = a.range(of: w, options: .caseInsensitive) {
                a[r].backgroundColor = MiraTheme.accent2.opacity(0.35)
            }
        }
        return a
    }

    private func remember(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespaces).lowercased()
        guard !t.isEmpty else { return }
        recent = Array(([t] + recent.filter { $0 != t }).prefix(6))
        UserDefaults.standard.set(recent, forKey: Self.recentKey)
    }

    private func open(_ doc: SearchDoc) {
        guard let target = session.queries.target(of: doc) else {
            session.toasts.show(message: "That's gone now")
            return
        }
        opened = SearchOpened.adding(doc, to: opened)
        UserDefaults.standard.set(opened, forKey: SearchOpened.key)
        // In ⌘K's sheet a task or note closes Search and opens over the page (5.92).
        if case .entry(let e) = target, let editFromQuickSearch {
            editFromQuickSearch(e)
            return
        }
        // A note opens over Search, so closing it is back at the results (QA: "‹ Notes" led to
        // the Notes list, and the search was gone).
        if case .entry(let e) = target, e.kind == .note {
            focused = false
            editing = EditorTarget(mode: .edit(e, day: nil))
            return
        }
        focused = false
        SearchView.leavingForResult = true
        AskView.open(target, session: session, openPlace: openPlace, edit: { editing = EditorTarget(mode: .edit($0, day: $0.day)) })
        // An item opened over Search leaves nothing to come back to.
        if case .entry = target { SearchView.leavingForResult = false } else { SearchView.returningFromResult = true }
    }
}
