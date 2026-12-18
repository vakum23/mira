import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Covers

/// A cover from Open Library, or the title set in type when there is none.
struct CoverView: View {
    let item: CollectionItem
    var width: CGFloat = 72
    @State private var image: Image?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(MiraTheme.paper2)
            if let image {
                image.resizable().scaledToFill()
            } else {
                Text(item.title)
                    .font(MiraTheme.Fonts.caption)
                    .foregroundStyle(MiraTheme.sub)
                    .multilineTextAlignment(.center)
                    // Shrink long titles rather than split a word across lines.
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .padding(6)
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(MiraTheme.line) }
        .task(id: item.coverRef) {
            guard let ref = item.coverRef, let data = await OpenLibrary.shared.cover(ref) else { return }
            #if canImport(UIKit)
            if let ui = UIImage(data: data) { image = Image(uiImage: ui) }
            #elseif canImport(AppKit)
            if let ns = NSImage(data: data) { image = Image(nsImage: ns) }
            #endif
        }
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
    @State private var width: CGFloat = 1000

    var body: some View {
        let collections = session.queries.collections()
        let cols = sizeClass == .compact ? 1 : width < 760 ? 1 : 2
        VStack(alignment: .leading, spacing: 18) {
            if collections.isEmpty {
                Text("No collections yet.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: cols), spacing: 18) {
                ForEach(collections) { c in widget(c) }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $adding) { AddItemSheet(collection: $0) }
        .sheet(item: $openItem) { ItemSheet(item: $0) }
    }

    private func widget(_ c: LibraryCollection) -> some View {
        let items = session.queries.items(in: c)
        let ordered = CollectionStage.ordered(items)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Button { open(c) } label: { Text(c.title).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink) }.buttonStyle(.plain)
                Spacer()
                Button { adding = c } label: { LineIcon(.plus, size: 13) }.buttonStyle(.plain).foregroundStyle(MiraTheme.accentInk)
                    .accessibilityLabel("Add to \(c.title)")
                Button("Open") { open(c) }.font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain).padding(.leading, 12)
            }
            if items.isEmpty {
                Button { adding = c } label: {
                    Text("Add the first one").font(MiraTheme.Fonts.hand(19)).foregroundStyle(MiraTheme.pencil).frame(maxWidth: .infinity, minHeight: 160)
                }
                .buttonStyle(.plain)
            } else {
                CollectionStage(collection: c, items: ordered, max: c.style == .shelf ? (width < 1000 ? 7 : 9) : 3) { openItem = $0 }
            }
            CollectionNowLine(collection: c, items: ordered).padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 12, y: 8)
    }
}

struct CollectionEditSheet: View {
    let collection: LibraryCollection?
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var style: CollectionStyle = .shelf
    @State private var statuses = "want to, in progress, finished"
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(collection == nil ? "New collection" : "Edit collection").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            FieldLabel("Name")
            PlainField(placeholder: "Books, films, recipes", text: $title, failed: failed, submit: save)
            if failed { Text("Give it a name and at least one status.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            FieldLabel("Style")
            FlowLayout(spacing: 6) {
                ForEach(CollectionStyle.allCases, id: \.self) { s in ChipButton(s.label, isOn: style == s) { style = s } }
            }
            FieldLabel("Statuses, in order, separated by commas")
            PlainField(placeholder: "want to, in progress, finished", text: $statuses)
            Spacer()
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .background(MiraTheme.paper)
        .onAppear {
            guard let collection else { return }
            title = collection.title
            style = collection.style
            statuses = collection.statuses.joined(separator: ", ")
        }
    }

    private func save() {
        let list = statuses.split(separator: ",").map { String($0) }
        do {
            if let collection {
                try session.perform { try $0.update(collection, title: title, style: style, statuses: list) }
            } else {
                try session.perform { try $0.addCollection(title: title, style: style, statuses: list).1 }
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// One collection (prototype `.lib-*`): name and count, Edit and Add; what's under way with its
/// tracker; a status filter; covers in a grid with title, maker, status and stars.
struct CollectionPage: View {
    let collection: LibraryCollection
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var status: String?
    @State private var adding = false
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var openItem: CollectionItem?
    @State private var width: CGFloat = 1000

    var body: some View {
        let kind = CollectionKind(collection)
        let all = session.queries.items(in: collection)
        let items = CollectionStage.ordered(session.queries.items(in: collection, status: status))
        let cols = sizeClass == .compact ? 3 : max(4, min(8, Int(width / 125)))
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(collection.title).font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                    Text("\(all.count) \(all.count == 1 ? "item" : "items")").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
                Spacer()
                Button { editing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                Button { adding = true } label: { HStack(spacing: 5) { LineIcon(.plus, size: 12); Text("Add") } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
            if let cur = all.first(where: { $0.status == "in progress" }) { nowStrip(cur, kind) }
            HStack(spacing: 8) {
                Menu {
                    Button("All") { status = nil }
                    ForEach(collection.statuses, id: \.self) { s in Button(kind.label(s)) { status = s } }
                } label: {
                    HStack(spacing: 5) {
                        Text("Status").foregroundStyle(MiraTheme.sub)
                        Text(status.map(kind.label) ?? "All").foregroundStyle(MiraTheme.ink).fontWeight(.semibold)
                        LineIcon(.chev, size: 10).foregroundStyle(MiraTheme.faint)
                    }
                    .font(MiraTheme.Fonts.inter(12.5)).padding(.horizontal, 12).frame(height: 30)
                    .background(MiraTheme.card, in: Capsule()).overlay(Capsule().strokeBorder(MiraTheme.line))
                }
                Spacer()
            }
            if items.isEmpty {
                Text("Nothing here yet.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: cols), alignment: .leading, spacing: 22) {
                ForEach(items) { item in
                    Button { openItem = item } label: { cell(item, kind) }.buttonStyle(PressScale())
                }
            }
            Rectangle().fill(MiraTheme.line).frame(height: 1).padding(.top, 10)
            HStack { Spacer(); Button("Delete collection") { confirmDelete = true }.font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(isPresented: $adding) { AddItemSheet(collection: collection) }
        .sheet(isPresented: $editing) { CollectionEditSheet(collection: collection) }
        .sheet(item: $openItem) { ItemSheet(item: $0) }
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(collection.title)?", message: "Its items go with it.", confirmLabel: "Delete") {
                session.perform { $0.delete(collection) }
            }
        }
    }

    @ViewBuilder
    private func cell(_ item: CollectionItem, _ kind: CollectionKind) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Group {
                switch collection.style {
                case .card: RecipeCardArt(item: item, width: 120).frame(maxWidth: .infinity)
                case .stamp: StampArt(item: item, width: 92).frame(maxWidth: .infinity)
                case .record: CoverFront(title: item.title, creator: item.creator, style: .record).aspectRatio(1, contentMode: .fit)
                default:
                    ZStack {
                        CoverFront(title: item.title, creator: item.creator, style: collection.style)
                        if item.coverRef != nil { CoverView(item: item, width: 120).allowsHitTesting(false) }
                    }
                    .aspectRatio(collection.style == .box ? 0.74 : 0.67, contentMode: .fit)
                }
            }
            .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.22), radius: 8, y: 7)
            .saturation(item.status == "dropped" ? 0.3 : 1)
            Text(item.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2).multilineTextAlignment(.leading).padding(.top, 8)
            if let c = item.creator, !c.isEmpty { Text(c).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
            HStack(spacing: 6) {
                Text(kind.label(item.status)).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                    .padding(.horizontal, 7).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
                if kind.rates, let r = item.rating, r > 0 {
                    HStack(spacing: 1) {
                        ForEach(1...5, id: \.self) { i in Text("★").font(.system(size: 10)).foregroundStyle(i <= r ? MiraTheme.accent : MiraTheme.line) }
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    @ViewBuilder
    private func nowStrip(_ item: CollectionItem, _ kind: CollectionKind) -> some View {
        let tracker = session.queries.trackers().first { $0.itemID == item.id }
        let today = session.today
        HStack(alignment: .top, spacing: 14) {
            CoverFront(title: item.title, creator: item.creator, style: collection.style).frame(width: 46, height: collection.style == .record ? 46 : 66)
            VStack(alignment: .leading, spacing: 3) {
                Text(kind.label("in progress").uppercased()).font(MiraTheme.Fonts.inter(10).weight(.bold)).tracking(1.4).foregroundStyle(Color(miraHex: "#4FA87E"))
                Text(item.title).font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.ink)
                if let t = tracker {
                    let total = session.queries.runningTotal(of: t, through: today)
                    let todayValue = total - session.queries.runningTotal(of: t, through: today.adding(days: -1))
                    let goal = t.goal ?? 300
                    let reading = t.kind == .reading
                    Text(reading ? "p. \(Int(total)) of \(Int(goal))" : "ep. \(Int(total)) of \(Int(goal))").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                    GeometryReader { g in
                        Capsule().fill(MiraTheme.line).overlay(alignment: .leading) { Capsule().fill(Color(miraHex: "#4FA87E")).frame(width: g.size.width * min(1, total / max(1, goal))) }
                    }
                    .frame(height: 3).padding(.vertical, 4)
                    HStack {
                        Button(reading ? "+10 pages" : "Watched one") { session.perform { $0.log(t, on: today, value: reading ? 10 : 1) } }
                            .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 11).padding(.vertical, 5).background(Color(miraHex: "#4FA87E"), in: Capsule()).buttonStyle(PressScale())
                        Spacer()
                        if todayValue > 0 { Text("\(Int(todayValue)) \(reading ? "pages" : "episodes") today").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint) }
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

/// Add to a collection: search Open Library for books, or type a title.
struct AddItemSheet: View {
    let collection: LibraryCollection
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var matches: [BookMatch] = []
    @State private var searching = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add to \(collection.title)").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            HStack(spacing: 8) {
                PlainField(placeholder: "Title or author", text: $query, failed: failed, submit: search)
                Button("Find", action: search).buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
            if searching { Text("Looking on Open Library…").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil) }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(matches) { m in
                        Button { add(m.title, creator: m.author, cover: m.coverRef) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.title).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                                    Text([m.author, m.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                                        .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                                }
                                Spacer()
                                Image(systemName: "plus.circle").foregroundStyle(MiraTheme.accent)
                            }
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Add as typed") { add(query, creator: nil, cover: nil) }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
            }
        }
        .padding(24)
        .background(MiraTheme.paper)
    }

    private func search() {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { failed = true; return }
        searching = true
        Task {
            matches = (try? await OpenLibrary.shared.search(query)) ?? []
            searching = false
        }
    }

    private func add(_ title: String, creator: String?, cover: String?) {
        do {
            try session.perform { try $0.addItem(title, creator: creator, to: collection, coverRef: cover).1 }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// One item: status, rating, tags, note, and edit, move or remove.
struct ItemSheet: View {
    let item: CollectionItem
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var change: MiraDomain.Commands.ItemChange?
    @State private var tags = ""
    @State private var confirmRemove = false
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    CoverView(item: item, width: 90)
                    VStack(alignment: .leading, spacing: 6) {
                        PlainField(placeholder: "Title", text: binding(\.title), failed: failed)
                        PlainField(placeholder: "By", text: Binding(get: { change?.creator ?? "" }, set: { change?.creator = $0.isEmpty ? nil : $0 }))
                        if let f = item.finishedAt {
                            Text("Finished \(Labels.day(LocalDay(f), today: session.today))")
                                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        }
                    }
                }
                FieldLabel("Status")
                FlowLayout(spacing: 6) {
                    ForEach(item.collection?.statuses ?? [], id: \.self) { s in
                        ChipButton(s.capitalizedFirst, isOn: item.status == s) { session.perform { $0.setStatus(item, s) } }
                    }
                }
                FieldLabel("Rating")
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { n in
                        Button { change?.rating = change?.rating == n ? nil : n } label: {
                            Image(systemName: (change?.rating ?? 0) >= n ? "star.fill" : "star")
                                .foregroundStyle(MiraTheme.accent)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(n) stars")
                    }
                }
                FieldLabel("Tags, separated by commas")
                PlainField(placeholder: "cosy, re-read", text: $tags)
                FieldLabel("Note")
                TextEditor(text: binding(\.note))
                    .font(MiraTheme.Fonts.body)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 90)
                    .padding(8)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                let others = session.queries.collections().filter { $0.id != item.collection?.id }
                if !others.isEmpty {
                    FieldLabel("Move to")
                    FlowLayout(spacing: 6) {
                        ForEach(others) { c in ChipButton(c.title, isOn: change?.collection?.id == c.id) { change?.collection = c } }
                    }
                }
                HStack {
                    Button("Remove") { confirmRemove = true }.buttonStyle(MiraButtonStyle(kind: .ghost))
                    Spacer()
                    Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .onAppear {
            change = MiraDomain.Commands.ItemChange(item)
            tags = item.tags.joined(separator: ", ")
        }
        .sheet(isPresented: $confirmRemove) {
            ConfirmSheet(title: "Remove \(item.title)?", confirmLabel: "Remove") {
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
        c.tags = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        do {
            try session.perform { try $0.update(item, c) }
            dismiss()
        } catch {
            failed = true
        }
    }
}

// MARK: - People

/// People (prototype `.ppl-*`): birthdays coming up as cards, then everyone with a tear-off date.
struct PeopleList: View {
    let open: (Person) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var width: CGFloat = 1000

    var body: some View {
        let today = session.today
        let people = session.queries.people(today: today)
        let soon = people.filter { $0.birthday != nil }.prefix(sizeClass == .compact ? 2 : 4)
        let compact = sizeClass == .compact || width < 700
        VStack(alignment: .leading, spacing: 16) {
            Text("\(people.count) \(people.count == 1 ? "person" : "people")").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.top, -8)
            if people.isEmpty {
                Text("No people yet.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            if !soon.isEmpty {
                Text("BIRTHDAYS COMING UP").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: compact ? 2 : 4), spacing: 14) {
                    ForEach(Array(soon.enumerated()), id: \.element.id) { i, p in birthdayCard(p, first: i == 0, today: today) }
                }
            }
            if !people.isEmpty {
                Card {
                    CalCardHead("Everyone", meta: "\(people.count)")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 28, alignment: .top), count: compact ? 1 : 2), spacing: 0) {
                        ForEach(people) { p in row(p, today: today) }
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func birthdayCard(_ p: Person, first: Bool, today: LocalDay) -> some View {
        let next = p.birthday!.next(onOrAfter: today)
        let gift = session.queries.anytime().first { $0.title.lowercased().contains(p.name.lowercased()) }
        return Button { open(p) } label: {
            VStack(spacing: 6) {
                PersonAvatar(name: p.name, size: 48, ring: first)
                Text(p.name).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink).padding(.top, 4)
                HStack(spacing: 3) {
                    Text("\(Labels.shortMonthName(next.month)) \(next.day) ·").foregroundStyle(MiraTheme.sub)
                    Text(relativeDays(today.days(until: next))).fontWeight(.semibold).foregroundStyle(first ? MiraTheme.accentInk : MiraTheme.ink)
                }
                .font(MiraTheme.Fonts.inter(12))
                if first, let gift {
                    Text("\(gift.title) is in Anytime").font(MiraTheme.Fonts.hand(15)).foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                }
            }
            .padding(.vertical, 18).padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(first ? AnyShapeStyle(LinearGradient(colors: [Color(miraHex: "#FFF6E6"), MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(MiraTheme.card),
                        in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 10, y: 6)
        }
        .buttonStyle(PressScale())
    }

    private func row(_ p: Person, today: LocalDay) -> some View {
        let mentions = session.queries.entries(about: p).count
        return Button { open(p) } label: {
            HStack(spacing: 14) {
                PersonAvatar(name: p.name, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.name).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    if !p.about.isEmpty { Text(p.about).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
                }
                Spacer(minLength: 6)
                if mentions > 0 { Text("\(mentions) \(mentions == 1 ? "mention" : "mentions")").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint) }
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

func relativeDays(_ n: Int) -> String { n == 0 ? "today" : n == 1 ? "tomorrow" : "in \(n) days" }

/// A round avatar with the person's initial in italic serif.
struct PersonAvatar: View {
    let name: String
    var size: CGFloat = 36
    var ring = false
    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(MiraTheme.Fonts.serifItalic(size * 0.42)).foregroundStyle(MiraTheme.sub)
            .frame(width: size, height: size)
            .background(RadialGradient(colors: [Color(miraHex: "#FBF6EC"), Color(miraHex: "#EDE3D2")], center: .topLeading, startRadius: 0, endRadius: size), in: Circle())
            .overlay(Circle().strokeBorder(ring ? MiraTheme.accent : MiraTheme.line, lineWidth: ring ? 2 : 1))
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.12), radius: 4, y: 2)
    }
}

/// A small tear-off calendar date: the month on a dark band, the day big.
struct DateBadge: View {
    let day: LocalDay
    var hot = false
    var body: some View {
        VStack(spacing: 0) {
            Text(Labels.shortMonthName(day.month).uppercased()).font(MiraTheme.Fonts.inter(8).weight(.bold)).tracking(0.8)
                .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 11)
                .background(hot ? MiraTheme.accent : Color(miraHex: "#4A3F37"))
            Text("\(day.day)").font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink).frame(maxHeight: .infinity)
        }
        .frame(width: 32, height: 34)
        .background(MiraTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(MiraTheme.line))
        .accessibilityLabel(Labels.monthDay(day))
    }
}

struct PersonEditSheet: View {
    let person: Person?
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var about = ""
    @State private var birthday: LocalDay?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(person == nil ? "New person" : "Edit person").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            FieldLabel("Name")
            PlainField(placeholder: "Name", text: $name, failed: failed, submit: save)
            if failed { Text("Give them a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            FieldLabel("About")
            PlainField(placeholder: "How you know them", text: $about)
            FieldLabel("Birthday")
            DayPicker(day: $birthday, today: session.today, noneLabel: "None", weekStart: session.weekStart)
            Spacer()
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .background(MiraTheme.paper)
        .onAppear {
            guard let person else { return }
            name = person.name
            about = person.about
            birthday = person.birthday.map { $0.next(onOrAfter: session.today) }
        }
    }

    private func save() {
        let b = birthday.map { MonthDay(month: $0.month, day: $0.day) }
        do {
            if let person {
                try session.perform { try $0.update(person, name: name, birthday: b, about: about) }
            } else {
                try session.perform { try $0.addPerson(name: name, birthday: b, about: about).1 }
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
    @Environment(MiraSession.self) private var session
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var openEntry: EditorTarget?
    @State private var width: CGFloat = 1000

    var body: some View {
        let _ = session.revision
        let today = session.today
        let tagged = session.queries.entries(about: person)
        let tasks = tagged.filter { $0.kind != .note }
        let notes = tagged.filter { $0.kind == .note }
        let name = person.name.lowercased()
        let lines = session.queries.pages().flatMap { p in
            (p.textLines.map(\.text) + (p.lines ?? []).filter { $0.bounds != nil }.map(\.text))
                .filter { $0.lowercased().contains(name) }.map { (page: p, text: $0) }
        }
        let projects = Array(Set(tagged.compactMap { $0.project?.title })).sorted()
        let wide = width >= 760
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 22) {
                PersonAvatar(name: person.name, size: 76)
                VStack(alignment: .leading, spacing: 6) {
                    Text(person.name).font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                    if !person.about.isEmpty { Text(person.about).font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.sub) }
                    HStack(spacing: 12) {
                        if let b = person.birthday {
                            let next = b.next(onOrAfter: today)
                            DateBadge(day: next, hot: today.days(until: next) <= 30).scaleEffect(1.15)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Birthday \(Labels.shortMonthName(next.month)) \(next.day)").font(MiraTheme.Fonts.inter(13.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                                Text(relativeDays(today.days(until: next))).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                            }
                        }
                        ForEach(projects, id: \.self) { t in
                            Text(t).font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                                .padding(.horizontal, 9).padding(.vertical, 3).background(MiraTheme.chip, in: Capsule())
                        }
                    }
                    .padding(.top, 4)
                }
                Spacer()
                Button { editing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [MiraTheme.card, Color(miraHex: "#FBF3E4")], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.08), radius: 12, y: 8)
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    tasksCard(tasks).frame(maxWidth: .infinity)
                    VStack(spacing: 18) { notesCard(notes); linesCard(lines) }.frame(maxWidth: .infinity)
                }
            } else {
                tasksCard(tasks)
                notesCard(notes)
                linesCard(lines)
            }
            HStack { Spacer(); Button("Delete \(person.name)") { confirmDelete = true }.font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(isPresented: $editing) { PersonEditSheet(person: person) }
        .sheet(item: $openEntry) { EditorSheet(target: $0) }
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(person.name)?", message: "Their items stay.", confirmLabel: "Delete") {
                session.perform { $0.delete(person) }
            }
        }
    }

    private func tasksCard(_ tasks: [Entry]) -> some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                CalCardHead("Tasks", meta: "\(tasks.count)")
                Spacer()
            }
            .overlay(alignment: .topTrailing) {
                Button("+ Task") {
                    var d = EntryDraft(title: "", isAnytime: true)
                    d.people = [person]
                    openEntry = EditorTarget(mode: .new(d))
                }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
            }
            if tasks.isEmpty { Text("Nothing with \(person.name) yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
            ForEach(tasks) { e in
                HStack(alignment: .top, spacing: 10) {
                    Button { session.perform { $0.toggleDone(e) } } label: {
                        ZStack {
                            Circle().strokeBorder(e.isDone ? MiraTheme.ink : MiraTheme.faint, lineWidth: 1.4)
                            if e.isDone { Circle().fill(MiraTheme.ink); TickShape().stroke(.white, lineWidth: 1.8).padding(5) }
                        }
                        .frame(width: 18, height: 18)
                    }
                    .buttonStyle(PressScale()).padding(.top, 2)
                    Button { openEntry = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(e.isDone ? MiraTheme.pencil : MiraTheme.ink).strikethrough(e.isDone, color: MiraTheme.sub)
                            if e.isDone, let at = e.doneAt {
                                Text("done at \(at.formatted(date: .omitted, time: .shortened))").font(MiraTheme.Fonts.hand(15)).foregroundStyle(MiraTheme.pencil)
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
        }
    }

    private func notesCard(_ notes: [Entry]) -> some View {
        Card {
            CalCardHead("Notes", meta: "\(notes.count)")
            if notes.isEmpty { Text("No notes about \(person.name) yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
            ForEach(Array(notes.enumerated()), id: \.element.id) { i, n in
                Button { openNote(n) } label: { NoteRow(note: n) }.buttonStyle(.plain)
                    .overlay(alignment: .top) { if i > 0 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
            }
        }
    }

    @ViewBuilder
    private func linesCard(_ lines: [(page: Page, text: String)]) -> some View {
        if !lines.isEmpty {
            Card {
                CalCardHead("In your notebook", meta: "\(lines.count)")
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    HStack(spacing: 8) {
                        highlighted(l.text).font(MiraTheme.Fonts.hand(20)).foregroundStyle(Color.miraNavy).lineLimit(1)
                        if let d = LocalDay(iso: l.page.dayISO) {
                            Text("\(Labels.shortMonthName(d.month)) \(d.day) →").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private func highlighted(_ text: String) -> Text {
        var a = AttributedString(text)
        if let r = a.range(of: person.name.lowercased(), options: .caseInsensitive) {
            a[r].backgroundColor = MiraTheme.accent2.opacity(0.55)
        }
        return Text(a)
    }
}
