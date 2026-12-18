import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Library: the Notebook overview, Notes, Collections and People.
public struct LibraryView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var section: Section = .notebook
    @State private var detail: Detail?

    enum Section: Hashable { case notebook, notes, collections, people }

    enum Detail: Equatable {
        case page(LocalDay)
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

    public init() {}

    public var body: some View {
        let _ = session.revision
        if case .page(let day)? = detail {
            VStack(spacing: 0) {
                backBar("Notebook")
                NotebookView(startDay: day)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch detail {
                    case .note(let n)?:
                        backBar("Notes")
                        NotePage(note: n)
                    case .collection(let c)?:
                        backBar("Collections")
                        CollectionPage(collection: c)
                    case .person(let p)?:
                        backBar("People")
                        PersonPage(person: p)
                    default:
                        PageHeader("Library", sections: [(.notebook, "Notebook"), (.notes, "Notes"),
                                                         (.collections, "Collections"), (.people, "People")],
                                   selection: $section)
                        switch section {
                        case .notebook: NotebookOverview(open: { detail = .page($0) })
                        case .notes: NotesList(open: { detail = .note($0) })
                        case .collections: CollectionsList(open: { detail = .collection($0) })
                        case .people: PeopleList(open: { detail = .person($0) })
                        }
                    }
                }
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, sizeClass == .compact ? 16 : 28)
                .padding(.vertical, 20)
            }
            .background(MiraTheme.paper)
        }
    }

    private func backBar(_ label: String) -> some View {
        HStack {
            Button { detail = nil } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                    Text(label).font(MiraTheme.Fonts.callout)
                }
                .foregroundStyle(MiraTheme.sub)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            Spacer()
        }
        .padding(.horizontal, detail.map { if case .page = $0 { return 16 } else { return 0 } } ?? 0)
        .padding(.vertical, detail.map { if case .page = $0 { return 8 } else { return 0 } } ?? 0)
    }
}

// MARK: - Notebook overview

/// Pages grouped by month, newest first.
struct NotebookOverview: View {
    let open: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let pages = session.queries.pages().compactMap(\.day).sorted(by: >)
        let today = session.today
        Button { open(today) } label: {
            Card(warm: true) {
                HStack {
                    Text("Today's page").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(MiraTheme.sub)
                }
            }
        }
        .buttonStyle(PressScale())
        if pages.filter({ $0 != today }).isEmpty {
            Text("Pages you write show here, by month.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        }
        let months = Dictionary(grouping: pages) { $0.monthsSinceEpoch }.sorted { $0.key > $1.key }
        ForEach(months, id: \.key) { _, days in
            Card {
                CardHeader("\(Labels.monthName(days[0].month)) \(days[0].year)", detail: "\(days.count)")
                FlowLayout(spacing: 8, rowSpacing: 8) {
                    ForEach(days, id: \.self) { d in
                        ChipButton(Labels.day(d, today: today)) { open(d) }
                    }
                }
            }
        }
    }
}

// MARK: - Notes

struct NotesList: View {
    let open: (Entry) -> Void
    @Environment(MiraSession.self) private var session
    @State private var byTopic = true
    @State private var renaming: String?
    @State private var newName = ""

    var body: some View {
        let notes = session.queries.notes()
        HStack(spacing: 6) {
            ChipButton("By topic", isOn: byTopic) { byTopic = true }
            ChipButton("By date", isOn: !byTopic) { byTopic = false }
            Spacer()
            Button("New note") {
                if let made = try? session.commands.addNote(title: "Untitled") {
                    session.show(made.1)
                    open(made.0)
                }
            }
            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if notes.isEmpty {
            Text("No notes yet.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        } else if byTopic {
            let groups = Dictionary(grouping: notes) { $0.topic ?? "" }
            let keys = groups.keys.sorted { a, b in a.isEmpty ? false : b.isEmpty ? true : a.localizedStandardCompare(b) == .orderedAscending }
            ForEach(keys, id: \.self) { key in
                Card {
                    if renaming == key {
                        HStack(spacing: 8) {
                            PlainField(placeholder: "Topic", text: $newName, failed: newName.trimmingCharacters(in: .whitespaces).isEmpty) { rename(key) }
                            Button("Save") { rename(key) }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        }
                    } else {
                        CardHeader(key.isEmpty ? "No topic" : key, detail: "\(groups[key]!.count)") {
                            if !key.isEmpty {
                                Menu {
                                    Button("Rename topic") { newName = key; renaming = key }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(MiraTheme.sub)
                                        .frame(width: 30, height: 30)
                                }
                                .accessibilityLabel("Topic actions")
                            }
                        }
                    }
                    ForEach(groups[key]!) { noteRow($0) }
                }
            }
        } else {
            Card { ForEach(notes) { noteRow($0) } }
        }
    }

    private func rename(_ old: String) {
        if (try? session.perform({ try $0.renameTopic(old, to: newName) })) != nil { renaming = nil }
    }

    private func noteRow(_ n: Entry) -> some View {
        Button { open(n) } label: {
            HStack(alignment: .firstTextBaseline) {
                if n.isPinned { Image(systemName: "pin.fill").font(.system(size: 11)).foregroundStyle(MiraTheme.accent) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(n.title).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                    if !n.body.isEmpty {
                        Text(n.body).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).lineLimit(2)
                    }
                }
                Spacer()
                Text(Labels.day(LocalDay(n.createdAt), today: session.today)).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.faint)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(n.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(n, !n.isPinned) } }
            Button("Delete", role: .destructive) { session.perform { $0.delete(n) } }
        }
    }
}

/// A note's page: title and body edit in place and save when you leave a field.
struct NotePage: View {
    let note: Entry
    @Environment(MiraSession.self) private var session
    @State private var title = ""
    @State private var text = ""
    @State private var topic = ""
    @State private var loaded = false
    @State private var editing: EditorTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Title", text: $title)
                    .font(MiraTheme.Fonts.display)
                    .foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .onSubmit(save)
                Menu {
                    Button(note.isPinned ? "Unpin" : "Pin") { session.perform { $0.setPinned(note, !note.isPinned) } }
                    Button("Edit details") { editing = EditorTarget(mode: .edit(note, day: note.day)) }
                    Button("Delete", role: .destructive) { session.perform { $0.delete(note) } }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 20)).foregroundStyle(MiraTheme.sub)
                }
                .accessibilityLabel("Note actions")
            }
            PlainField(placeholder: "Topic", text: $topic, submit: save)
            TextEditor(text: $text)
                .font(MiraTheme.Fonts.body)
                .foregroundStyle(MiraTheme.ink)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 320)
                .padding(10)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            HStack {
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
        .onAppear {
            guard !loaded else { return }
            title = note.title
            text = note.body
            topic = note.topic ?? ""
            loaded = true
        }
        .onDisappear(perform: save)
        .sheet(item: $editing) { EditorSheet(target: $0) }
    }

    private func save() {
        let t = topic.trimmingCharacters(in: .whitespaces)
        guard title != note.title || text != note.body || (t.isEmpty ? nil : t) != note.topic else { return }
        var d = EntryDraft(note)
        d.title = title
        d.body = text
        d.topic = t.isEmpty ? nil : t
        try? session.perform { try $0.save(note, draft: d) }
    }
}
