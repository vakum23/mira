import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Covers

/// A cover at a set width: the thing's own, or one drawn with its title and author when it has none.
struct CoverView: View {
    let item: CollectionItem
    var width: CGFloat = 72

    var body: some View {
        ThingCover(item: item, style: item.collection?.style ?? .shelf)
            .frame(width: width, height: width * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(MiraTheme.line) }
            .accessibilityHidden(true)
    }
}

// MARK: - Collections

extension CollectionStyle {
    var label: String { rawValue.capitalizedFirst }
}

/// Every collection drawn as itself (prototype `.cl-w`): a shelf of spines, posters on the wall,
/// boxes, records, recipe cards, stamps; each with "+", Open and what's under way.
struct CollectionsList: View {
    let open: (LibraryCollection) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var adding: LibraryCollection?
    @State private var openItem: CollectionItem?
    @State private var justAdded: CollectionItem?
    @State private var width: CGFloat = 1000
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 140

    var body: some View {
        let collections = session.queries.collections()
        let cols = sizeClass == .compact ? 1 : width < 760 ? 1 : 2
        VStack(alignment: .leading, spacing: 18) {
            if collections.isEmpty {
                Text("No collections yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            if sizeClass == .compact {
                // iPhone: two-up mini tiles that open the collection (prototype `.cl-tiles`).
                LazyVGrid(columns: [GridItem(.adaptive(minimum: min(tileWidth, 300)), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(collections) { c in tile(c).modifier(reorder(c, collections)) }
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: cols), spacing: 18) {
                    ForEach(collections) { c in widget(c).modifier(reorder(c, collections)) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $adding, onDismiss: { if let i = justAdded { justAdded = nil; openItem = i } }) {
            AddItemSheet(collection: $0) { justAdded = $0 }
        }
        .sheet(item: $openItem) { ItemSheet(item: $0) }
    }

    /// Drag a collection onto another, or Move up / Move down, in her order (Dec 21).
    private func reorder(_ c: LibraryCollection, _ all: [LibraryCollection]) -> CollectionReorder {
        CollectionReorder(id: c.id.uuidString,
                          moves: listMoves(session, all, c) { $0.moveCollection($1, in: $2, before: $3) },
                          drop: { id in listDrop(session, all, id: id, idOf: { $0.id }, before: c) { $0.moveCollection($1, in: $2, before: $3) } })
    }

    /// A small tile: a mini stage (up to 6 spines, 2 covers, 1 record), the name in italic
    /// serif and what's under way. The whole tile opens the collection.
    private func tile(_ c: LibraryCollection) -> some View {
        let ordered = CollectionStage.ordered(session.queries.items(in: c))
        let max = c.style == .shelf ? 6 : c.style == .record ? 1 : 2
        return Button { open(c) } label: {
            VStack(alignment: .leading, spacing: 8) {
                if ordered.isEmpty {
                    Text("No items yet").font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                        .frame(maxWidth: .infinity, minHeight: 124)
                } else {
                    // Only the shelf needs scaling here; the others scale themselves, and scaled
                    // twice they shrank to specks (Dec 20).
                    Group {
                        if c.style == .shelf && c.source != .photoList && !ordered.prefix(max).contains(where: { $0.photo != nil }) {
                            ScaledToFit { CollectionStage(collection: c, items: ordered, max: max) }
                        } else {
                            CollectionStage(collection: c, items: ordered, max: max, small: true)
                        }
                    }
                        .frame(height: 124).clipped()
                        .allowsHitTesting(false)
                }
                EmojiTitle(c.title).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if !ordered.isEmpty { CollectionNowLine(collection: c, items: ordered) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .miraCardShadow()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.title)
        .accessibilityValue(ordered.isEmpty ? "" : CollectionNowLine.spoken(c, ordered))
        .accessibilityHint("Opens the collection")
    }

    private func widget(_ c: LibraryCollection) -> some View {
        let items = session.queries.items(in: c)
        let ordered = CollectionStage.ordered(items)
        return VStack(alignment: .leading, spacing: 10) {
            // The name keeps the row; + and Open go under it when both don't fit whole.
            TitleRow {
                Button { open(c) } label: { EmojiTitle(c.title).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading) }.buttonStyle(.plain)
            } trailing: {
                Button { adding = c } label: { LineIcon(.plus, size: 13).hitArea() }.buttonStyle(.plain).foregroundStyle(MiraTheme.accentInk)
                    .accessibilityLabel("Add to \(c.title)")
                Button { open(c) } label: { Text("Open").hitArea() }.font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain).padding(.leading, 12)
            }
            if items.isEmpty {
                Button { adding = c } label: {
                    Text("No items yet").font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.pencil).frame(maxWidth: .infinity, minHeight: 160)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Adds the first one")
            } else {
                CollectionStage(collection: c, items: ordered, max: c.style == .shelf ? (width < 1000 ? 7 : 9) : 3) { openItem = $0 }
            }
            if !items.isEmpty { CollectionNowLine(collection: c, items: ordered).padding(.top, 4) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }
}

/// One collection (prototype `.lib-*`): name and count, Edit (Add is the page's +); what's under way with its
/// tracker; a status filter; covers in a grid with title, maker, status and stars.
struct CollectionPage: View {
    let collection: LibraryCollection
    /// A thing to open over the page as it shows (Ask and Search open the thing, not the shelf).
    var showing: CollectionItem? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tag: String?
    @State private var query = ""
    @State private var adding = false
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var openItem: CollectionItem?
    @State private var justAdded: CollectionItem?
    /// Three covers across on iPhone, two at large text, more on iPad and the Mac.
    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 98

    var body: some View {
        let kind = CollectionKind(collection)
        let all = session.queries.items(in: collection)
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let found = searching ? session.queries.searchItems(in: collection, matching: query, tag: tag) : nil
        let items = found?.items ?? session.queries.shelf(in: collection, tag: tag)
        // The whole shelf, for moving: a tag's view moves among its own, the rest keep their places.
        let shelf = searching ? nil : session.queries.shelf(in: collection)
        let counts = session.queries.tagCounts(in: collection)
        let usual = session.queries.usualTag(in: collection)
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                EmojiTitle(collection.title).font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                    .lineLimit(3).minimumScaleFactor(0.6)
                // The name has the whole width; the count and buttons wrap under it.
                FlowRow(spacing: 10) {
                    if !all.isEmpty {
                        Text("\(all.count) \(all.count == 1 ? "item" : "items")").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                            .frame(minHeight: 34)
                    }
                    // Header actions at one height, as on every page (UI review 38).
                    Button { editing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                    Menu {
                        Button("Delete collection…", role: .destructive) { confirmDelete = true }
                    } label: {
                        HeaderMore()
                    }
                    .accessibilityLabel("More for \(collection.title.withoutLeadingEmoji)")
                }
            }
            if let cur = all.first(where: \.isStarted) { nowStrip(cur, kind) }
            // Tap a tag to see only those; tap it again, or All, to see everything.
            let shownTags = collection.tags.filter { (counts[$0] ?? 0) > 0 }
            // Her tags can be any number, so the filter is a dropdown (Dec 19).
            if !shownTags.isEmpty {
                MiraDropdown("All \(all.count)", options: shownTags.map { .init(id: $0, label: "\($0) \(counts[$0] ?? 0)") },
                             selection: $tag, noneLabel: "All \(all.count)")
                    .frame(maxWidth: 280, alignment: .leading)
            }
            if all.count > 8 { searchField }
            if let found, found.total > found.items.count {
                Text("The newest \(found.items.count) of \(found.total). Add a word to narrow it.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
            if items.isEmpty, searching {
                Text("Nothing in \(collection.title) for “\(query.trimmingCharacters(in: .whitespaces))”")
                    .font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            } else if items.isEmpty {
                Text("No items yet").font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cellWidth, maximum: 180), spacing: 16, alignment: .top)], alignment: .leading, spacing: 22) {
                ForEach(items) { item in
                    movable(Button { openItem = item } label: { cell(item, kind, usual: usual) }.buttonStyle(PressScale()),
                            item, shown: items, shelf: shelf)
                }
            }
        }
        // The covers this device has are there as the page opens; the rest follow, top first.
        .onAppear { CoverShelf.shared.warm(items.compactMap(\.coverRef)) }
        .task(id: collection.id) { await CoverShelf.shared.prepare(CollectionStage.ordered(all), in: session) }
        // Add is the page's + (build 10). After it, the new thing's sheet opens so she can tag it
        // (prototype library.js:1088).
        .offersAdd(.collection) { _ in adding = true }
        .sheet(isPresented: $adding, onDismiss: { if let i = justAdded { justAdded = nil; openItem = i } }) {
            AddItemSheet(collection: collection) { justAdded = $0 }
        }
        .sheet(isPresented: $editing) { CollectionEditSheet(collection: collection) }
        .sheet(item: $openItem) { ItemSheet(item: $0) }
        .task(id: showing?.id) { if let showing { openItem = showing } }
        .sheet(isPresented: $confirmDelete) { DeleteCollectionSheet(collection: collection) }
    }

    /// Drag a thing onto another, or Move up / Move down from its long press, among the things in
    /// the same part of the shelf (under way, finished, waiting, set aside), through `moveItem`
    /// with its Undo. Not while searching: results come newest first, not in her order.
    @ViewBuilder
    private func movable(_ cell: some View, _ item: CollectionItem, shown: [CollectionItem], shelf: [CollectionItem]?) -> some View {
        if let shelf {
            let part = shown.filter { $0.shelfPart == item.shelfPart }
            let wholePart = shelf.filter { $0.shelfPart == item.shelfPart }
            cell.reorderable("mira.item:", id: item.id.uuidString,
                             moves: listMoves(session, part, item, within: wholePart) { c, i, _, t in c.moveItem(i, in: shelf, before: t) }) { id in
                guard let moved = shelf.first(where: { $0.id.uuidString == id }), moved.shelfPart == item.shelfPart else { return }
                listDrop(session, shelf, id: id, idOf: { $0.id }, before: item) { $0.moveItem($1, in: $2, before: $3) }
            }
        } else {
            cell
        }
    }

    /// Room for one cover. Photos, recipe cards and stamps are drawn wider than a book. Never more
    /// than a phone has, whatever the text size.
    private var cellWidth: CGFloat {
        let wider = collection.source == .photoList || collection.style == .card || collection.style == .stamp
        return min(170, coverWidth * (wider ? 1.28 : sizeClass == .compact ? 1 : 1.2))
    }

    /// Finds things by title, who made them, or her note. Works with a tag chip on.
    private var searchField: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 14).foregroundStyle(MiraTheme.sub)
            TextField("Search \(collection.title)", text: $query)
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: { LineIcon(.close, size: 11).foregroundStyle(MiraTheme.faint) }
                    .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12).frame(height: 38).frame(maxWidth: 420)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(MiraTheme.line))
    }

    @ViewBuilder
    private func cell(_ item: CollectionItem, _ kind: CollectionKind, usual: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Group {
                if item.photo != nil || collection.source == .photoList {
                    PhotoTile(item: item, width: 104).frame(maxWidth: .infinity)
                } else {
                switch collection.style {
                case .card: RecipeCardArt(item: item, width: 120).frame(maxWidth: .infinity)
                case .stamp: StampArt(item: item, width: 92).frame(maxWidth: .infinity)
                case .record: CoverFront(title: item.title, creator: item.creator, style: .record).aspectRatio(1, contentMode: .fit)
                default:
                    ThingCover(item: item, style: collection.style)
                    .aspectRatio(collection.style == .box ? 0.74 : 0.67, contentMode: .fit)
                }
                }
            }
            .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.22), radius: 8, y: 7)
            .saturation(item.isSetAside ? 0.3 : 1)
            // The cover's own words (a stamp's price, "BEEN", a city) are decoration; the
            // title below says what it is.
            .accessibilityHidden(true)
            if item.photo == nil && collection.source != .photoList {
                EmojiTitle(item.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2).multilineTextAlignment(.leading).padding(.top, 8)
            }
            if let c = item.creator, !c.isEmpty { Text(c).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
            // Tags on their own line, so a long one never squeezes the stars. The one most of the
            // collection has says nothing on every cover, so it's left out.
            let tags = item.tags.filter { $0 != usual }.prefix(2)
            if !tags.isEmpty {
            FlowLayout(spacing: 4, rowSpacing: 4) {
                ForEach(tags, id: \.self) { t in
                    Text(t).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk).lineLimit(1)
                        .padding(.horizontal, 7).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
                }
            }
            .padding(.top, 2)
            }
            if kind.rates, let r = item.rating, r > 0 {
                Stars(rating: r, size: 10)
            }
        }
    }

    /// The strip's one button: a step that fits the thing. A film is finished from Today, where
    /// Mira asks how it was, so it has none here.
    private func nowStep(_ type: ItemType) -> (String, Double)? {
        switch type {
        case .book: return ("+10 pages", 10)
        case .manga: return ("+1 chapter", 1)
        case .show, .anime: return ("Watched one", 1)
        case .game: return ("Played today", 1)
        default: return nil
        }
    }

    @ViewBuilder
    private func nowStrip(_ item: CollectionItem, _ kind: CollectionKind) -> some View {
        let tracker = session.queries.trackers().first { $0.itemID == item.id }
        let today = session.today
        // The same colour as this thing's tile on Today: green for books, blue for games, pink
        // for shows and films.
        let thingType = tracker.flatMap { session.queries.thing(of: $0)?.type ?? $0.config.itemType } ?? item.itemType
        let color = MiraTheme.Tracker.of(thingType)
        HStack(alignment: .top, spacing: 14) {
            ThingCover(item: item, style: collection.style).frame(width: 46, height: collection.style == .record ? 46 : 66)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text((collection.startTag ?? "Now").uppercased()).font(MiraTheme.Fonts.inter(10).weight(.bold)).tracking(1.4).foregroundStyle(color)
                    Spacer(minLength: 8)
                    if let t = tracker {
                        let done = session.queries.todayLine(t, type: thingType, on: today)
                        if !done.isEmpty { Text(done).font(MiraTheme.Fonts.inter(11.5).weight(.semibold)).foregroundStyle(color) }
                    }
                }
                EmojiTitle(item.title).font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.ink)
                if let t = tracker {
                    // The same numbers and words as the tile on Today: what this item reached (not
                    // the tracker's total across swaps), its real length, and words for its type
                    // (sweep 6: it said "ep." for games and films and made up 300 pages).
                    let type = thingType
                    let reached = session.queries.reached(t, through: today)
                    let total = session.queries.thing(of: t)?.total
                    let line = thingProgress(t, reached: reached, total: total, type: type, today: today, session: session)
                    if !line.isEmpty { Text(line).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub) }
                    if let total, total > 0, !ThingUnit.of(type).isYes {
                        GeometryReader { g in
                            Capsule().fill(MiraTheme.line).overlay(alignment: .leading) { Capsule().fill(color).frame(width: g.size.width * min(1, reached / total)) }
                        }
                        .frame(height: 3).padding(.vertical, 4)
                    }
                    // The same command as the tile on Today, so the item's tags move and, at
                    // the end, "Mark as finished?" is asked here too.
                    if session.queries.asksToFinish(t, through: today) {
                        FinishAsk(tracker: t, color: color)
                    } else if let (label, step) = nowStep(type), session.queries.item(of: t)?.isDone != true {
                        if ThingUnit.of(type).isYes && session.queries.loggedThing(t, on: today) {
                            Text("\(type == .game ? "Played" : "Done") today ✓").font(MiraTheme.Fonts.inter(12).weight(.semibold))
                                .foregroundStyle(color)
                        } else {
                            TileButton(label, color: color) { session.perform { $0.logThing(t, amount: step, on: today).undo } }
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 400, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MiraTheme.line))
    }
}

/// One item: its tags, rating, note, and edit, move or remove.
struct ItemSheet: View {
    let item: CollectionItem
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var change: MiraDomain.Commands.ItemChange?
    @State private var tags: [String] = []
    @State private var confirmRemove = false
    @State private var removingTracked: Tracker?
    @State private var failed = false
    /// Set once it's saved or removed here, so closing the sheet doesn't save it again.
    @State private var settled = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    CoverView(item: item, width: 90)
                        .overlay(alignment: .bottomTrailing) { FinishStamp(item: item).offset(x: 10, y: -12) }
                        .zIndex(1)
                    VStack(alignment: .leading, spacing: 6) {
                        PlainField(placeholder: "Title", text: binding(\.title), failed: failed)
                        PlainField(placeholder: "By", text: Binding(get: { change?.creator ?? "" }, set: { change?.creator = $0.isEmpty ? nil : $0 }))
                        if let f = item.finishedAt {
                            Text("Finished \(Labels.day(LocalDay(f), today: session.today))")
                                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        }
                        FinishItemButton(item: item)
                    }
                }
                // Only where the collection rates, as its grid does.
                if item.collection.map({ CollectionKind($0).rates }) ?? true {
                    FieldLabel("Rating")
                    Stars(rating: change?.rating ?? 0, size: 24) { n in
                        // Stars act at once, with Undo (call-out 18).
                        let r = change?.rating == n ? nil : n
                        change?.rating = r
                        session.perform { $0.setRating(item, r) }
                    }
                }
                FieldLabel("Tags")
                ItemTagPicker(tags: $tags, offered: (change?.collection ?? item.collection)?.tags ?? [])
                    // Tags (and the status they carry, like reading or finished) act at once, with Undo.
                    .onChange(of: tags) { _, t in
                        guard t != item.tags else { return }
                        session.perform { $0.setTags(item, t) }
                    }
                    // Finished here, or an Undo: the picker follows, so Done never writes old tags back.
                    .onChange(of: item.tags) { _, t in if t != tags { tags = t } }
                FieldLabel("Note")
                // Saves as she types, as Notes do (prototype library.js:964).
                TextEditor(text: binding(\.note))
                    .font(MiraTheme.Fonts.body)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 90)
                    .padding(8)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    .task(id: change?.note) {
                        guard let note = change?.note, note != item.note else { return }
                        try? await Task.sleep(for: .seconds(1))
                        guard !Task.isCancelled else { return }
                        _ = session.commands.setNote(item, note)
                        session.changed()
                    }
                let others = session.queries.collections().filter { $0.id != item.collection?.id }
                if !others.isEmpty {
                    FieldLabel("Move to")
                    // Collections are hers to add, so a dropdown, not chips (Dec 19).
                    MiraDropdown("Keep it in \(item.collection?.title ?? "this collection")",
                                 options: others.map { .init(id: $0.id.uuidString, label: $0.title) },
                                 selection: Binding(get: { change?.collection.flatMap { c in c.id == item.collection?.id ? nil : c.id.uuidString } },
                                                    set: { id in change?.collection = others.first { $0.id.uuidString == id } ?? item.collection }),
                                 noneLabel: "Keep it in \(item.collection?.title ?? "this collection")")
                }
                // The prototype's order: the main action first, the danger one at the far end.
                HStack {
                    Button("Done", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                    Spacer()
                    Button("Remove") {
                        if let t = session.queries.trackers(following: item).first { removingTracked = t } else { confirmRemove = true }
                    }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
                }
            }
            .padding(.trailing, 36)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear {
            change = MiraDomain.Commands.ItemChange(item)
            tags = item.tags
        }
        // Closed with ✕ or a swipe: what she typed is kept, not lost.
        .onDisappear { if !settled { saveQuietly() } }
        .sheet(item: $removingTracked) { t in
            RemoveTrackedSheet(item: item, tracker: t) { dismiss() }
        }
        .sheet(isPresented: $confirmRemove) {
            ConfirmSheet(title: "Remove \(item.title)?",
                         message: "It leaves \(item.collection?.title ?? "the collection"), with its rating, tags and note.",
                         confirmLabel: "Remove") {
                settled = true
                session.perform { $0.remove(item) }
                dismiss()
            }
        }
    }

    private func binding(_ key: WritableKeyPath<MiraDomain.Commands.ItemChange, String>) -> Binding<String> {
        Binding(get: { change?[keyPath: key] ?? "" }, set: { change?[keyPath: key] = $0 })
    }

    private func save() {
        guard var c = change else { return }
        c.tags = tags
        do {
            try session.perform { try $0.update(item, c) }
            settled = true
            dismiss()
        } catch {
            failed = true
        }
    }

    /// Keeps a title, by-line or move typed before the sheet was swiped away; an emptied
    /// title keeps the old one.
    private func saveQuietly() {
        guard var c = change, item.deletedAt == nil else { return }
        c.tags = item.tags
        c.rating = item.rating
        if c.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { c.title = item.title }
        let unchanged = c.title == item.title && c.creator == item.creator && c.note == item.note && c.collection?.id == item.collection?.id
        guard !unchanged, let u = try? session.commands.update(item, c) else { return }
        session.show(Undo("Saved \(c.title)", revert: u.revert))
    }
}

// MARK: - People

/// People (prototype `.ppl-*`): birthdays coming up as cards, then everyone with a tear-off date.
struct PeopleList: View {
    let open: (Person) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 1000
    @State private var query = ""

    var body: some View {
        let today = session.today
        let people = session.queries.people(today: today)
        let compact = sizeClass == .compact || width < 700
        // Three in a row on iPhone, five elsewhere (prototype library.js:1121).
        let soon = people.filter { $0.birthday != nil }.prefix(compact ? 3 : 5)
        // Everyone in her order (A to Z until she moves someone; build 12).
        let ordered = session.queries.everyone()
        let found = query.trimmingCharacters(in: .whitespaces).isEmpty ? ordered
            : ordered.filter { $0.name.localizedStandardContains(query.trimmingCharacters(in: .whitespaces)) || $0.about.localizedStandardContains(query.trimmingCharacters(in: .whitespaces)) }
        let everyone = found
        VStack(alignment: .leading, spacing: 16) {
            if people.isEmpty {
                Text("No people yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            if !soon.isEmpty && query.isEmpty {
                Text("BIRTHDAYS COMING UP").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: compact ? 10 : 14, alignment: .top), count: compact ? (typeSize > .xLarge ? 2 : 3) : 5), spacing: 14) {
                    ForEach(soon) { p in birthdayCard(p, today: today, compact: compact) }
                }
            }
            if people.count > 8 { findField }
            if !people.isEmpty {
                Card {
                    // The count once, here (UX review P15).
                    CalCardHead("Everyone", meta: "\(found.count)")
                    if everyone.isEmpty {
                        Text("No one matches “\(query.trimmingCharacters(in: .whitespaces))”.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    } else if let groups = PeopleGroups.byRole(everyone, role: { PersonAbout($0.about).role }), query.isEmpty {
                        ForEach(groups, id: \.role) { g in
                            FoldSection(g.role, id: "people.\(g.role.lowercased())", count: g.people.count, startsOpen: groups.count <= 3) {
                                columns(g.people, whole: ordered, compact: compact, today: today).padding(.bottom, 8)
                            }
                        }
                    } else {
                        // Moving needs everyone in view: not while a search narrows the list.
                        columns(everyone, whole: query.isEmpty ? ordered : nil, compact: compact, today: today)
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var findField: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 14).foregroundStyle(MiraTheme.sub)
            TextField("Find someone", text: $query)
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { LineIcon(.close, size: 11).foregroundStyle(MiraTheme.faint).frame(width: 32, height: 32).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12).frame(minHeight: 40).frame(maxWidth: 420)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(MiraTheme.line))
    }

    /// Two columns read down, a to m then n to z, not across. With `whole` (everyone, in her
    /// order) each row can be dragged onto another or moved up and down from its long press.
    private func columns(_ people: [Person], whole: [Person]?, compact: Bool, today: LocalDay) -> some View {
        let half = compact ? people.count : (people.count + 1) / 2
        return HStack(alignment: .top, spacing: 28) {
            LazyVStack(alignment: .leading, spacing: 0) { ForEach(people.prefix(half)) { movable($0, people, whole, today: today) } }
            if !compact {
                LazyVStack(alignment: .leading, spacing: 0) { ForEach(people.dropFirst(half)) { movable($0, people, whole, today: today) } }
            }
        }
    }

    /// A row that moves among `shown` (its role's people, or everyone), written into everyone's
    /// order through `movePerson` with its Undo.
    @ViewBuilder
    private func movable(_ p: Person, _ shown: [Person], _ whole: [Person]?, today: LocalDay) -> some View {
        if let whole {
            row(p, today: today)
                .reorderable("mira.person:", id: p.id.uuidString,
                             moves: listMoves(session, shown, p, within: whole) { c, p, _, t in c.movePerson(p, in: whole, before: t) }) { id in
                    listDrop(session, whole, id: id, idOf: { $0.id }, before: p) { $0.movePerson($1, in: $2, before: $3) }
                }
        } else {
            row(p, today: today)
        }
    }

    /// A birthday within 30 days glows amber, as its date badge does; every avatar has an arc
    /// that fills as the day comes closer.
    private func birthdayCard(_ p: Person, today: LocalDay, compact: Bool) -> some View {
        let next = p.birthday!.next(onOrAfter: today)
        let days = today.days(until: next)
        let soon = days <= 30
        let gift = soon ? session.queries.giftIdea(for: p) : nil
        return Button { open(p) } label: {
            VStack(spacing: 6) {
                PersonAvatar(name: p.name, size: compact ? 42 : 48, arc: max(0.04, 1 - Double(days) / 120))
                Text(p.name.withoutLeadingEmoji).font(MiraTheme.Fonts.serifItalic(compact ? 16 : 18)).foregroundStyle(MiraTheme.ink).padding(.top, 4)
                    .lineLimit(2).multilineTextAlignment(.center)
                ViewThatFits {
                    HStack(spacing: 3) {
                        Text("\(Labels.shortMonthName(next.month)) \(next.day) ·").foregroundStyle(MiraTheme.sub)
                        Text(relativeDays(days)).fontWeight(.semibold).foregroundStyle(soon ? MiraTheme.accentInk : MiraTheme.ink)
                    }
                    VStack(spacing: 1) {
                        Text("\(Labels.shortMonthName(next.month)) \(next.day)").foregroundStyle(MiraTheme.sub)
                        Text(relativeDays(days)).fontWeight(.semibold).foregroundStyle(soon ? MiraTheme.accentInk : MiraTheme.ink)
                    }
                }
                .font(MiraTheme.Fonts.inter(12))
                if let gift {
                    // Whole, over two lines if it needs them, not cut off (UI recheck).
                    Text("\(gift.title) is in Anytime").font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                        .lineLimit(3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 18).padding(.horizontal, compact ? 6 : 10)
            .frame(maxWidth: .infinity, minHeight: compact ? 130 : 150)
            .background(soon ? AnyShapeStyle(LinearGradient(colors: [MiraTheme.Library.glow, MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(MiraTheme.card),
                        in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .miraCardShadow()
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("\(p.name.withoutLeadingEmoji), birthday \(Labels.shortMonthName(next.month)) \(next.day), \(relativeDays(days))")
    }

    private func row(_ p: Person, today: LocalDay) -> some View {
        let mentions = session.queries.entries(about: p).count
        let about = PersonAbout(p.about)
        return Button { open(p) } label: {
            HStack(spacing: 14) {
                PersonAvatar(name: p.name, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    // Her emoji is in the avatar, so the name here goes without it.
                    Text(p.name.withoutLeadingEmoji).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        .multilineTextAlignment(.leading)
                    if let role = about.role {
                        Text(role).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(2).multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if mentions > 0 {
                    Text("\(mentions) \(mentions == 1 ? "mention" : "mentions")").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                        .lineLimit(1).fixedSize()
                }
                if let b = p.birthday {
                    let next = b.next(onOrAfter: today)
                    DateBadge(day: next, hot: today.days(until: next) <= 30)
                }
            }
            .padding(.vertical, 10)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

func relativeDays(_ n: Int) -> String { RelativeDay.words(days: n) }

/// A round avatar with the emoji the person's name starts with, else their initial in italic serif. `arc` (0…1) draws how close her
/// birthday is as an amber arc around it.
struct PersonAvatar: View {
    let name: String
    var size: CGFloat = 36
    var arc: Double? = nil
    var body: some View {
        Text(name.leadingEmoji.map { String($0.prefix(1)) } ?? String(name.prefix(1)).uppercased())
            .font(MiraTheme.Fonts.serifItalic(size * 0.42)).foregroundStyle(MiraTheme.Library.avatarInk)
            .frame(width: size, height: size)
            .background(RadialGradient(colors: [MiraTheme.Library.avatarA, MiraTheme.Library.avatarB], center: .topLeading, startRadius: 0, endRadius: size), in: Circle())
            .overlay(Circle().strokeBorder(MiraTheme.line, lineWidth: 1))
            .overlay {
                if let arc {
                    Circle().trim(from: 0, to: min(1, arc)).stroke(MiraTheme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(-3)
                }
            }
            .shadow(color: MiraTheme.ink.opacity(0.10), radius: 4, y: 2)
            .accessibilityHidden(true)
    }
}

/// A small tear-off calendar date: the month on a dark band, the day big.
struct DateBadge: View {
    let day: LocalDay
    var hot = false
    /// Grows with larger text, so the day never clips.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    var body: some View {
        VStack(spacing: 0) {
            Text(Labels.shortMonthName(day.month).uppercased()).font(MiraTheme.Fonts.inter(8).weight(.bold)).tracking(0.8)
                .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 11 * scale)
                .background(hot ? MiraTheme.accent : MiraTheme.Library.badge)
            Text("\(day.day)").font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink).frame(maxHeight: .infinity)
        }
        .frame(minWidth: 32 * scale, minHeight: 34 * scale)
        .fixedSize()
        .background(MiraTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(MiraTheme.line))
        .accessibilityLabel(Labels.monthDay(day))
    }
}

struct PersonEditSheet: View {
    let person: Person?
    var created: (Person) -> Void = { _ in }
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var about = ""
    @State private var birthday: MonthDay?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(person.map { "Edit \($0.name.withoutLeadingEmoji)" } ?? "Add a person").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            FieldLabel("Name")
            PlainField(placeholder: "Name", text: $name, failed: failed, submit: save)
            if failed { Text("Add a name").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            FieldLabel("About")
            PlainField(placeholder: "How you know them", text: $about)
            FieldLabel("Birthday")
            BirthdayPicker(birthday: $birthday, today: session.today)
            HStack(spacing: 10) {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
            .padding(.top, 6)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
        .onAppear {
            guard let person else { return }
            name = person.name
            about = person.about
            birthday = person.birthday
        }
    }

    private func save() {
        let b = birthday
        do {
            if let person {
                try session.perform { try $0.update(person, name: name, birthday: b, about: about) }
            } else {
                let (p, u) = try session.commands.addPerson(name: name, birthday: b, about: about)
                session.show(u)
                created(p)
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// A person (prototype `.pp-person`): a warm header card with the avatar, name, about, birthday
/// badge and project chips; then Tasks with "+ Task", Notes, and the lines in your notebook.
struct PersonPage: View {
    let person: Person
    var openNote: (Entry) -> Void = { _ in }
    var openPage: (UUID) -> Void = { _ in }
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var tab: PersonTab = .tasks

    enum PersonTab: Hashable { case tasks, notes, pages }
    @State private var openEntry: EditorTarget?
    @State private var width: CGFloat = 1000

    var body: some View {
        let _ = session.revision
        let today = session.today
        let tagged = session.queries.entries(about: person)
        // Every task about them, the ones that only name them too (UX review B3).
        let tasks = session.queries.tasks(about: person)
        let notes = tagged.filter { $0.kind == .note }
        // Her name as a whole word: "Al" finds "call Al", not "also" (sweep 11).
        let lines = session.queries.pages().flatMap { p in
            (p.textLines.map(\.text) + p.shownLines.filter { $0.bounds != nil }.map(\.text))
                .filter { NameMatch.mentions($0, name: person.name) }.map { (page: p, text: $0) }
        }
        let projects = Dictionary(tagged.compactMap(\.project).filter { $0.deletedAt == nil }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            .values.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let wide = width >= 760
        let about = PersonAbout(person.about)
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 14) {
                // The name keeps the whole width: beside the avatar while it fits on one line,
                // else under it, with the buttons beside the avatar (title rule, Dec 21).
                let nameBlock = VStack(alignment: .leading, spacing: 3) {
                    Text(name).font(MiraTheme.Fonts.serifItalic(wide ? 34 : 28)).foregroundStyle(MiraTheme.ink)
                    if let role = about.role { Text(role).font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.sub) }
                }
                Fits {
                    HStack(alignment: .center, spacing: 16) {
                        PersonAvatar(name: person.name, size: wide ? 76 : 60)
                        nameBlock
                        Spacer(minLength: 8)
                        if wide { moreMenu }
                    }
                } narrow: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center, spacing: 16) {
                            PersonAvatar(name: person.name, size: wide ? 76 : 60)
                            Spacer(minLength: 0)
                            if wide { moreMenu }
                        }
                        nameBlock.fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let notes = about.notes { Text(notes).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
                if let checkIn = about.checkIn { checkInLine(checkIn, today: today) }
                FlowRow(spacing: 12) {
                    if let b = person.birthday {
                        let next = b.next(onOrAfter: today)
                        HStack(spacing: 12) {
                            DateBadge(day: next, hot: today.days(until: next) <= 30).scaleEffect(1.15)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Birthday \(Labels.shortMonthName(next.month)) \(next.day)").font(MiraTheme.Fonts.inter(13.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                                Text(relativeDays(today.days(until: next))).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                            }
                        }
                    }
                    // Each project opens in Vision (prototype library.js:1127).
                    ForEach(projects) { p in
                        Button { session.opening = .project(p.id); openPlace(.vision) } label: {
                            EmojiTitle(p.title).font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                                .lineLimit(1)
                                .padding(.horizontal, 9).padding(.vertical, 3).background(MiraTheme.chip, in: Capsule())
                        }
                        .buttonStyle(PressScale())
                        .accessibilityHint("Opens the project")
                    }
                    if !wide { editButton; moreMenu }
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [MiraTheme.card, MiraTheme.Library.headerGlow], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .miraCardShadow()
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    tasksCard(tasks).frame(maxWidth: .infinity)
                    VStack(spacing: 18) { notesCard(notes); linesCard(lines) }.frame(maxWidth: .infinity)
                }
            } else {
                // On a phone: one card at a time under Tasks · Notes · Pages (prototype phone shot).
                SectionTabs([(PersonTab.tasks, "Tasks"), (.notes, "Notes"), (.pages, "Pages")], selection: $tab, size: 19)
                switch tab {
                // The tab names the card, so the card doesn't say it again (UI review 35).
                case .tasks: tasksCard(tasks, titled: false)
                case .notes: notesCard(notes, titled: false)
                case .pages:
                    if lines.isEmpty {
                        Text("Nothing on your pages names \(name) yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    } else {
                        linesCard(lines)
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // The page's + (build 10): a task about them; on their Notes, a note. "+ Task" and
        // "+ Note" in the cards stay.
        .offersAdd(tab == .notes ? .personNotes : .person) { t in
            if t == .personNote { newNote() } else { newTask() }
        }
        .sheet(isPresented: $editing) { PersonEditSheet(person: person) }
        .sheet(item: $openEntry) { EditorSheet(target: $0) }
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(name)?", message: "Their items stay.", confirmLabel: "Delete") {
                session.perform { $0.delete(person) }
            }
        }
    }

    /// Their name without its emoji, which the avatar shows.
    private var name: String { person.name.withoutLeadingEmoji }

    /// "Check in every 3 days", then when she last did and when it's next, and "I checked in".
    private func checkInLine(_ checkIn: String, today: LocalDay) -> some View {
        let pace = session.queries.checkInPace(with: person, today: today)
        var said: [String] = []
        if let last = pace.last { said.append("last \(last == today ? "today" : Labels.day(last, today: today))") }
        if let next = pace.next {
            let n = today.days(until: next)
            said.append(n <= 0 ? (pace.last == nil ? "due now" : n == 0 ? "due today" : "due \(-n) \(n == -1 ? "day" : "days") ago") : "next \(Labels.day(next, today: today))")
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text(checkIn).font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
            if !said.isEmpty { Text(said.joined(separator: " · ").capitalizedFirst).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
            Button { try? session.perform { try $0.checkedIn(with: person, on: today) } } label: {
                HStack(spacing: 6) { LineIcon(.check, size: 12); Text("I checked in") }
            }
            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
        }
    }

    /// Edit's quieter neighbour: Delete lives here, not floating under the cards (UX review P16).
    private var moreMenu: some View {
        HStack(spacing: 8) {
            if width >= 760 { editButton }
            Menu {
                Button("Delete \(name)…", role: .destructive) { confirmDelete = true }
            } label: {
                HeaderMore()
            }
            .accessibilityLabel("More for \(name)")
        }
    }

    private var editButton: some View {
        Button { editing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
            .buttonStyle(MiraButtonStyle(kind: .ghost))
    }

    /// A card's heading with its count (none at zero) and its add button on one baseline. With no
    /// title (under the phone's tabs) there's no heading at all: the add button is the card's last
    /// row instead, so the list starts at the top (UI recheck R6).
    @ViewBuilder
    private func cardHead(_ title: String?, count: Int, add: String, action: @escaping () -> Void) -> some View {
        if let title {
            CalCardHead(title, meta: count > 0 ? "\(count)" : "") {
                Spacer(minLength: 0)
                Button(add, action: action)
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
                    .frame(minHeight: 32).contentShape(Rectangle())
            }
        }
    }

    /// "+ Task" as the last row of an untitled card.
    @ViewBuilder
    private func addRow(_ titled: Bool, _ add: String, action: @escaping () -> Void) -> some View {
        if !titled {
            Button(action: action) {
                HStack(spacing: 6) { LineIcon(.plus, size: 12); Text(String(add.dropFirst(2))) }
                    .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func newTask() {
        var d = EntryDraft(title: "", isAnytime: true)
        d.people = [person]
        openEntry = EditorTarget(mode: .new(d))
    }

    private func newNote() {
        openEntry = EditorTarget(mode: .new(EntryDraft(kind: .note, title: "", people: [person])))
    }

    /// `titled: false` under the phone's tabs, which already say "Tasks". A count only when there
    /// is one, and "+ Task" on the heading's baseline (UI review 35).
    private func tasksCard(_ tasks: [Entry], titled: Bool = true) -> some View {
        Card {
            cardHead(titled ? "Tasks" : nil, count: tasks.count, add: "+ Task", action: newTask)
            if tasks.isEmpty { Text("Nothing with \(name) yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
            ForEach(tasks) { e in
                // The same box as every task (a repeating one ticks today's occurrence), never a
                // round mark or a ↻ in its place.
                let done = session.queries.isDone(e, on: session.today)
                HStack(alignment: .top, spacing: 10) {
                    Check(isDone: done, size: 18, label: e.title) { session.tick(e, on: e.isRepeating ? session.today : nil) }
                        .padding(.top, 2)
                    Button { openEntry = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                EmojiTitle(e.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(done ? MiraTheme.pencil : MiraTheme.ink).strikethrough(done, color: MiraTheme.sub)
                                if e.isRepeating { RepeatMark() }
                            }
                            if !e.isRepeating, e.isDone, let at = e.doneAt {
                                Text("done at \(at.formatted(date: .omitted, time: .shortened))").font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                            } else if let d = e.day {
                                Text(Labels.day(d, today: session.today)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
            addRow(titled, "+ Task", action: newTask)
        }
    }

    private func notesCard(_ notes: [Entry], titled: Bool = true) -> some View {
        Card {
            cardHead(titled ? "Notes" : nil, count: notes.count, add: "+ Note", action: newNote)
            if notes.isEmpty { Text("No notes about \(name) yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
            ForEach(Array(notes.enumerated()), id: \.element.id) { i, n in
                Button { openNote(n) } label: { NoteRow(note: n) }.buttonStyle(.plain)
                    .overlay(alignment: .top) { if i > 0 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
            }
            addRow(titled, "+ Note", action: newNote)
        }
    }

    @ViewBuilder
    private func linesCard(_ lines: [(page: Page, text: String)]) -> some View {
        if !lines.isEmpty {
            Card {
                CalCardHead("In your notebook", meta: "\(lines.count)")
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    // Each line opens its page, as its arrow says (sweep 11).
                    Button { openPage(l.page.id) } label: {
                    HStack(spacing: 8) {
                        highlighted(l.text).font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(Color.miraNavy).lineLimit(1)
                        if let d = LocalDay(iso: l.page.dayISO) {
                            Text("\(Labels.shortMonthName(d.month)) \(d.day) →").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScale())
                }
            }
        }
    }

    private func highlighted(_ text: String) -> Text {
        var a = AttributedString(text)
        if let r = NameMatch.range(of: person.name, in: text), let r = Range(r, in: a) {
            a[r].backgroundColor = MiraTheme.accent2.opacity(0.55)
        }
        return Text(a)
    }
}

/// "Delete Books?": when a tracker follows something in it, asks what happens to the trackers,
/// as removing one thing does. Keeping them is safe: each keeps its own copy.
struct DeleteCollectionSheet: View {
    let collection: LibraryCollection
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let trackers = session.queries.trackers(following: collection)
        if trackers.isEmpty {
            ConfirmSheet(title: "Delete \(collection.title)?", message: "Its items go with it. It stays in Trash until you empty it.",
                         confirmLabel: "Delete") {
                session.perform { $0.delete(collection) }
            }
        } else {
            let names = ListFormatter.localizedString(byJoining: trackers.map { "\($0.name.capitalizedFirst)" })
            VStack(alignment: .leading, spacing: 14) {
                Text("Delete \(collection.title)?").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                Text("Its items go with it. Your \(names) \(trackers.count == 1 ? "tracker follows" : "trackers follow") something in it.")
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 10) {
                    Button(trackers.count == 1 ? "Keep the tracker (it keeps its own copy)" : "Keep the trackers (they keep their own copy)") {
                        session.perform { $0.delete(collection, alsoTrackers: false, today: session.today) }
                        dismiss()
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                    Button(trackers.count == 1 ? "Delete it too" : "Delete them too") {
                        session.perform { $0.delete(collection, alsoTrackers: true, today: session.today) }
                        dismiss()
                    }
                    .buttonStyle(MiraButtonStyle(kind: .danger))
                }
            }
            .miraSheet(.small)
        }
    }
}

/// A rating as five ★ in Mira's type: small in the grid, tappable in the item sheet.
struct Stars: View {
    let rating: Int
    var size: CGFloat = 10
    var set: ((Int) -> Void)? = nil

    var body: some View {
        if let set {
            HStack(spacing: 2) {
                ForEach(1...5, id: \.self) { n in
                    Button { set(n) } label: { star(n).frame(width: 34, height: 34) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(n == 1 ? "1 star" : "\(n) stars")
                        .accessibilityAddTraits(n == rating ? .isSelected : [])
                }
            }
        } else {
            HStack(spacing: 1) { ForEach(1...5, id: \.self) { star($0) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(rating == 1 ? "1 star" : "\(rating) stars")
        }
    }

    private func star(_ n: Int) -> some View {
        Text("★").font(MiraTheme.Fonts.inter(size)).foregroundStyle(n <= rating ? MiraTheme.Library.star : MiraTheme.Library.starOff)
    }
}

/// A collection tile or widget, reorderable.
private struct CollectionReorder: ViewModifier {
    let id: String
    let moves: ReorderMoves
    let drop: (String) -> Void
    func body(content: Content) -> some View {
        content.reorderable("mira.collection:", id: id, moves: moves, dropBefore: drop)
    }
}
