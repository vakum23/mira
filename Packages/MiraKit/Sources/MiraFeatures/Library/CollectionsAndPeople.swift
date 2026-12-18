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

struct CollectionsList: View {
    let open: (LibraryCollection) -> Void
    @Environment(MiraSession.self) private var session
    @State private var adding = false

    var body: some View {
        let collections = session.queries.collections()
        HStack {
            Spacer()
            Button("New collection") { adding = true }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if collections.isEmpty {
            Text("No collections yet.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        }
        ForEach(collections) { c in
            let items = session.queries.items(in: c)
            Button { open(c) } label: {
                Card {
                    CardHeader(c.title, detail: items.isEmpty ? nil : "\(items.count)")
                    switch c.style {
                    case .shelf, .poster, .record:
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(items.prefix(8)) { CoverView(item: $0, width: c.style == .record ? 64 : 52) }
                            }
                        }
                    default:
                        Text(items.prefix(4).map(\.title).joined(separator: " · "))
                            .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).lineLimit(2)
                    }
                }
            }
            .buttonStyle(PressScale())
        }
        EmptyView().sheet(isPresented: $adding) { CollectionEditSheet(collection: nil) }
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

struct CollectionPage: View {
    let collection: LibraryCollection
    @Environment(MiraSession.self) private var session
    @State private var status: String?
    @State private var adding = false
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var openItem: CollectionItem?

    var body: some View {
        let items = session.queries.items(in: collection, status: status)
        HStack(alignment: .firstTextBaseline) {
            Text(collection.title).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
            Spacer()
            Menu {
                Button("Edit") { editing = true }
                Button("Delete", role: .destructive) { confirmDelete = true }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 20)).foregroundStyle(MiraTheme.sub)
            }
            .accessibilityLabel("Collection actions")
        }
        FlowLayout(spacing: 6) {
            ChipButton("All", isOn: status == nil) { status = nil }
            ForEach(collection.statuses, id: \.self) { s in ChipButton(s.capitalizedFirst, isOn: status == s) { status = s } }
            Button("Add") { adding = true }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if items.isEmpty {
            Text("Nothing here yet.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 14, alignment: .top)], spacing: 16) {
            ForEach(items) { item in
                Button { openItem = item } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        CoverView(item: item, width: 100)
                        Text(item.title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.ink).lineLimit(2)
                        if let c = item.creator { Text(c).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.sub).lineLimit(1) }
                    }
                }
                .buttonStyle(PressScale())
            }
        }
        EmptyView()
            .sheet(isPresented: $adding) { AddItemSheet(collection: collection) }
            .sheet(isPresented: $editing) { CollectionEditSheet(collection: collection) }
            .sheet(item: $openItem) { ItemSheet(item: $0) }
            .sheet(isPresented: $confirmDelete) {
                ConfirmSheet(title: "Delete \(collection.title)?", message: "Its items go with it.", confirmLabel: "Delete") {
                    session.perform { $0.delete(collection) }
                }
            }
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

struct PeopleList: View {
    let open: (Person) -> Void
    @Environment(MiraSession.self) private var session
    @State private var adding = false

    var body: some View {
        let today = session.today
        let people = session.queries.people(today: today)
        HStack {
            Spacer()
            Button("New person") { adding = true }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if people.isEmpty {
            Text("No people yet.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        } else {
            Card {
                ForEach(people) { p in
                    Button { open(p) } label: {
                        HStack {
                            Text(p.name).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                            Spacer()
                            if let b = p.birthday {
                                let next = b.next(onOrAfter: today)
                                Chip(today.days(until: next) <= 14 ? "Birthday \(Labels.day(next, today: today).lowercasedFirstIfRelative)" : Labels.monthDay(next),
                                     kind: today.days(until: next) <= 14 ? .due : .neutral)
                            }
                        }
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        EmptyView().sheet(isPresented: $adding) { PersonEditSheet(person: nil) }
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

/// A person: everything tagged with or mentioning them.
struct PersonPage: View {
    let person: Person
    @Environment(MiraSession.self) private var session
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var openEntry: EditorTarget?

    var body: some View {
        let today = session.today
        let tagged = session.queries.entries(about: person)
        let mentions = session.queries.search(person.name, kinds: [.item, .note], today: today)
            .compactMap { hit -> Entry? in if case .entry(let e)? = session.queries.target(of: hit.doc) { return e } else { return nil } }
            .filter { e in !tagged.contains { $0.id == e.id } }
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(person.name).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                if !person.about.isEmpty { Text(person.about).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub) }
                if let b = person.birthday {
                    Text("Birthday \(Labels.monthDay(b.next(onOrAfter: today)))").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                }
            }
            Spacer()
            Menu {
                Button("Edit") { editing = true }
                Button("Delete", role: .destructive) { confirmDelete = true }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 20)).foregroundStyle(MiraTheme.sub)
            }
            .accessibilityLabel("Person actions")
        }
        Card {
            CardHeader("With \(person.name)")
            if tagged.isEmpty && mentions.isEmpty {
                Text("Nothing yet.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            ForEach(tagged + mentions) { e in
                Button { openEntry = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                    HStack {
                        Text(e.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        Spacer()
                        if let d = e.day { Text(Labels.day(d, today: today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub) }
                    }
                    .frame(minHeight: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        EmptyView()
            .sheet(isPresented: $editing) { PersonEditSheet(person: person) }
            .sheet(item: $openEntry) { EditorSheet(target: $0) }
            .sheet(isPresented: $confirmDelete) {
                ConfirmSheet(title: "Delete \(person.name)?", message: "Their items stay.", confirmLabel: "Delete") {
                    session.perform { $0.delete(person) }
                }
            }
    }
}
