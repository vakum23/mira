import SwiftUI
import PhotosUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Tags

/// A collection's tags (Dec 18, in place of "Statuses, in order, separated by commas"): chips
/// added one at a time by typing and pressing return or Add, tap one to rename it (on every
/// item), × to take it out, hold one to move it left or right. (Drag and drop on the chips
/// stopped this sheet from opening at all on iPad, Dec 18, so moving is in the hold menu.) Suggestions for the collection's
/// type sit underneath and add with a tap.
struct TagsEditor: View {
    @Binding var tags: [String]
    let suggestions: [String]
    var renamed: (String, String) -> Void = { _, _ in }
    @State private var draft = ""
    @State private var editing: String?
    @State private var rename = ""
    @FocusState private var renaming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Tags")
            Text("What would you tag these with? Like To be read, Reading, Completed, Want to buy, Gave away.")
                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                .fixedSize(horizontal: false, vertical: true)
            if !tags.isEmpty {
                FlowLayout(spacing: 6, rowSpacing: 8) {
                    ForEach(tags, id: \.self) { tag in chip(tag) }
                }
            }
            HStack(spacing: 8) {
                PlainField(placeholder: "Add a tag", text: $draft, submit: add)
                Button { add() } label: { HStack(spacing: 4) { LineIcon(.plus, size: 11); Text("Add") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            let more = suggestions.filter { s in !tags.contains { $0.caseInsensitiveCompare(s) == .orderedSame } }
            if !more.isEmpty {
                FlowLayout(spacing: 6, rowSpacing: 8) {
                    ForEach(more, id: \.self) { s in
                        Button { withAnimation(MiraTheme.Motion.ease) { tags.append(s) } } label: {
                            HStack(spacing: 3) { LineIcon(.plus, size: 9); Text(s) }
                                .font(MiraTheme.Fonts.inter(11).weight(.medium)).foregroundStyle(MiraTheme.sub)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .overlay(Capsule().strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel("Add \(s)")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func chip(_ tag: String) -> some View {
        if editing == tag {
            TextField("Tag", text: $rename)
                .font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .textFieldStyle(.plain).focused($renaming).submitLabel(.done)
                .frame(minWidth: 60).fixedSize()
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(MiraTheme.card, in: Capsule())
                .overlay(Capsule().strokeBorder(MiraTheme.accent, lineWidth: 1.2))
                .onSubmit(commit)
                .onChange(of: renaming) { _, now in if !now { commit() } }
        } else {
            HStack(spacing: 6) {
                Button { begin(tag) } label: { Text(tag) }.buttonStyle(.plain).accessibilityHint("Rename")
                Button { remove(tag) } label: { LineIcon(.close, size: 8) }
                    .buttonStyle(.plain).foregroundStyle(MiraTheme.faint)
                    .accessibilityLabel("Remove \(tag)")
            }
            .font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(MiraTheme.chip, in: Capsule())
            .contextMenu {
                if let i = tags.firstIndex(of: tag) {
                    if i > 0 { Button("Move left") { move(i, -1) } }
                    if i < tags.count - 1 { Button("Move right") { move(i, 1) } }
                }
                Button("Rename") { begin(tag) }
                Button("Remove", role: .destructive) { remove(tag) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: "Move left") { if let i = tags.firstIndex(of: tag), i > 0 { move(i, -1) } }
            .accessibilityAction(named: "Move right") { if let i = tags.firstIndex(of: tag), i < tags.count - 1 { move(i, 1) } }
        }
    }

    private func add() {
        let t = draft.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        if !tags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
            withAnimation(MiraTheme.Motion.ease) { tags.append(t) }
        }
        draft = ""
    }

    private func begin(_ tag: String) {
        commit()
        rename = tag; editing = tag; renaming = true
    }

    private func commit() {
        guard let old = editing else { return }
        editing = nil
        let t = rename.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t != old, !tags.contains(t), let i = tags.firstIndex(of: old) else { return }
        tags[i] = t
        renamed(old, t)
    }

    private func remove(_ tag: String) {
        if editing == tag { editing = nil }
        withAnimation(MiraTheme.Motion.ease) { tags.removeAll { $0 == tag } }
    }

    private func move(_ i: Int, _ d: Int) {
        let j = i + d
        guard tags.indices.contains(j) else { return }
        withAnimation(MiraTheme.Motion.ease) { tags.swapAt(i, j) }
    }
}

/// "When you start tracking one, tag it [Reading]": pick one of her tags, or tap it again for
/// none (then Mira adds nothing).
struct SmartTagRow: View {
    let label: String
    let tags: [String]
    @Binding var pick: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(MiraTheme.Fonts.inter(12.5).weight(.medium)).foregroundStyle(MiraTheme.ink)
            FlowLayout(spacing: 6, rowSpacing: 8) {
                ForEach(tags, id: \.self) { t in
                    ChipButton(t, isOn: pick == t) { pick = pick == t ? nil : t }
                }
            }
        }
    }
}

/// An item's tags: the collection's tags to tap on and off, and a field for a new one.
struct ItemTagPicker: View {
    @Binding var tags: [String]
    let offered: [String]
    @State private var draft = ""

    var body: some View {
        let all = offered + tags.filter { !offered.contains($0) }
        VStack(alignment: .leading, spacing: 8) {
            if !all.isEmpty {
                FlowLayout(spacing: 6, rowSpacing: 8) {
                    ForEach(all, id: \.self) { t in
                        ChipButton(t, isOn: tags.contains(t)) {
                            withAnimation(MiraTheme.Motion.ease) {
                                if tags.contains(t) { tags.removeAll { $0 == t } } else { tags.append(t) }
                            }
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                PlainField(placeholder: "Add a tag", text: $draft, submit: add)
                Button { add() } label: { HStack(spacing: 4) { LineIcon(.plus, size: 11); Text("Add") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func add() {
        let t = draft.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        if !tags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) { tags.append(t) }
        draft = ""
    }
}

// MARK: - New and edit collection

/// "New collection" (prototype `collection-new`): her name for it, and Mira says where it will
/// look things up: only the one catalogue that fits ("Books" → Open Library, never anime), or a
/// photo list when there's none ("Rocks"). Then the look and her own tags (Dec 18: tags, not
/// statuses), with the two Mira adds on its own.
struct CollectionEditSheet: View {
    let collection: LibraryCollection?
    var created: (LibraryCollection) -> Void = { _ in }
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var style: CollectionStyle = .card
    @State private var styleTouched = false
    @State private var tags: [String] = []
    /// Each tag's name when the sheet opened, so a rename reaches every item.
    @State private var origin: [String: String] = [:]
    @State private var startTag: String?
    @State private var finishTag: String?
    @State private var tagsTouched = false
    @State private var smartTouched = false
    @State private var failed = false
    private let catalogues = Catalogues()

    private var match: SourceMatch {
        if let collection, title == collection.title { return SourceMatch(collection.source, collection.itemType) }
        return SourceMatcher.source(for: title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(collection == nil ? "New collection" : "Edit collection").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            PlainField(placeholder: "Books, films, plants, rocks…", text: $title, failed: failed, submit: save)
                .onChange(of: title) { _, _ in
                    if !styleTouched { style = match.source.style }
                    if collection == nil, !tagsTouched { tags = CollectionTags.starter(for: match.type) }
                    guessSmart()
                }
            if failed { Text("Give it a name").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            if !title.trimmingCharacters(in: .whitespaces).isEmpty { sourceLine }
            FieldLabel("Look")
            FlowLayout(spacing: 6) {
                ForEach(CollectionStyle.allCases, id: \.self) { s in
                    ChipButton(s.label, isOn: style == s) { style = s; styleTouched = true }
                }
            }
            TagsEditor(tags: Binding(get: { tags }, set: { tags = $0; tagsTouched = true; guessSmart() }),
                       suggestions: CollectionTags.suggestions(for: match.type),
                       renamed: { old, new in
                           if let o = origin.removeValue(forKey: old) { origin[new] = o }
                           if startTag == old { startTag = new }
                           if finishTag == old { finishTag = new }
                       })
            if !tags.isEmpty {
                SmartTagRow(label: "When you start tracking one, tag it", tags: tags,
                            pick: Binding(get: { startTag }, set: { startTag = $0; smartTouched = true }))
                SmartTagRow(label: "When you finish one, tag it", tags: tags,
                            pick: Binding(get: { finishTag }, set: { finishTag = $0; smartTouched = true }))
            }
            HStack(spacing: 10) {
                Button(collection == nil ? "Create" : "Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark))
                    .keyboardShortcut(.defaultAction)
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
            }
            .padding(.top, 4)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear {
            guard let collection else { return }
            title = collection.title
            style = collection.style
            styleTouched = true
            tags = collection.tags
            origin = Dictionary(uniqueKeysWithValues: collection.tags.map { ($0, $0) })
            startTag = collection.startTag
            finishTag = collection.finishTag
            tagsTouched = true
            smartTouched = true
        }
        .task { if collection == nil, tags.isEmpty { tags = CollectionTags.starter(for: .other) } }
    }

    /// Where it will look, in one quiet line: the catalogue and what it finds, or a photo list.
    private var sourceLine: some View {
        let m = match
        let noKey = m.source == .tmdb && !catalogues.canSearch(.tmdb)
        return HStack(alignment: .top, spacing: 10) {
            LineIcon(m.source == .photoList ? .camera : .search, size: 15).foregroundStyle(MiraTheme.accentInk).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.source == .photoList ? "A photo list" : "Looks things up on \(m.source.label)")
                    .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                Text(noKey ? "Searching shows and films needs a TMDB key, so for now you add each one with a photo or a link."
                     : m.source.finds)
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.accentSoft.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
        .animation(MiraTheme.Motion.ease, value: m.source)
    }

    /// Until she picks them, Mira guesses the two smart tags from the names (Reading, Completed).
    private func guessSmart() {
        if !tags.contains(startTag ?? "") { startTag = nil }
        if !tags.contains(finishTag ?? "") { finishTag = nil }
        guard !smartTouched else { return }
        startTag = CollectionTags.guessStart(tags)
        finishTag = CollectionTags.guessFinish(tags)
    }

    private func save() {
        let renamed = Dictionary(origin.compactMap { now, was in was == now ? nil : (was, now) }, uniquingKeysWith: { a, _ in a })
        let m = match
        do {
            if let collection {
                // Where it looks things up changes with the title or the picked source, inside the
                // command so Undo takes it back too (audit, Dec 18).
                let lookupChanged = collection.sourceRaw != m.source.rawValue || collection.title != title
                try session.perform { c in
                    try c.update(collection, title: title, style: style, tags: tags,
                                 startTag: startTag, finishTag: finishTag, renamed: renamed,
                                 lookup: lookupChanged ? (m.source, m.type) : nil)
                }
            } else {
                var made: LibraryCollection?
                try session.perform { c in
                    let (col, u) = try c.addCollection(title: title, source: m.source, type: m.type, tags: tags,
                                                       smart: (startTag, finishTag))
                    col.style = style
                    made = col
                    return u
                }
                if let made { created(made) }
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

// MARK: - Add to a collection

/// "Add to Books" (prototype `collection-add`): type a name and pick from the collection's own
/// catalogue, with covers; a recipe from its link; or, for anything, her own photo and a name.
struct AddItemSheet: View {
    let collection: LibraryCollection
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var matches: [CatalogueMatch] = []
    @State private var searching = false
    @State private var searched = false
    @State private var adding: String?
    private let catalogues = Catalogues()

    private var source: CollectionSource { collection.source }
    private var searches: Bool { catalogues.canSearch(source) }
    private var byLink: Bool { source == .recipes || (source == .tmdb && !searches) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add to \(collection.title)").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            if searches {
                searchField
                results
            } else {
                photoForm
            }
            if searches {
                HStack(spacing: 10) {
                    Button { searchesOff = true } label: { HStack(spacing: 6) { LineIcon(.camera, size: 14); Text("Add your own") } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                    Spacer()
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link)).keyboardShortcut(.cancelAction)
                }
            }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .sheet(isPresented: $searchesOff) { OwnItemSheet(collection: collection) { dismiss() } }
    }

    @State private var searchesOff = false

    private var searchField: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 16).foregroundStyle(MiraTheme.faint)
            TextField(collection.itemType == .book ? "Title or author" : "Title", text: $query)
                .font(MiraTheme.Fonts.body).textFieldStyle(.plain)
                .autocorrectionDisabled()
                .onSubmit { Task { await search() } }
            if searching { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 12).frame(height: 40)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(MiraTheme.line))
        .task(id: query) {
            // Searches as she types, after a short pause.
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            await search()
        }
    }

    @ViewBuilder
    private var results: some View {
        if !matches.isEmpty {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(matches) { m in resultRow(m) }
                }
            }
            .frame(maxHeight: 420)
        } else if searched && !searching && query.count >= 2 {
            Text("Nothing found on \(source.label). Add it as your own instead.")
                .font(MiraTheme.Fonts.hand(19)).foregroundStyle(MiraTheme.pencil)
        }
    }

    private func resultRow(_ m: CatalogueMatch) -> some View {
        HStack(spacing: 12) {
            RemoteCover(ref: m.coverRef, title: m.title, width: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                let extra = [m.byline, m.type != collection.itemType ? m.type.rawValue.capitalizedFirst : ""].filter { !$0.isEmpty }.joined(separator: " · ")
                if !extra.isEmpty { Text(extra).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
            }
            Spacer(minLength: 8)
            Button(adding == m.id ? "Adding…" : "Add") { Task { await add(m) } }
                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                .disabled(adding != nil)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }

    @ViewBuilder
    private var photoForm: some View {
        OwnItemForm(collection: collection, byLink: byLink) { dismiss() }
    }

    private func search() async {
        let q = query
        // Too short to look up: stop any search still running for longer words, or its
        // spinner never stops (sweep 7).
        guard q.trimmingCharacters(in: .whitespaces).count >= 2 else { matches = []; searched = false; searching = false; return }
        searching = true
        let r = await catalogues.lookUp(q, in: source, type: collection.itemType)
        guard q == query else { return }
        if r.failed { session.toasts.show(message: Catalogues.unreachable(source)) }
        matches = r.matches
        searching = false
        searched = true
    }

    private func add(_ m: CatalogueMatch) async {
        adding = m.id
        let full = await catalogues.details(m)
        do {
            try session.perform { c in
                let (item, u) = try c.addItem(full.title, creator: full.creator, to: collection, coverRef: full.coverRef)
                item.sourceID = full.sourceID
                item.itemType = full.type
                item.total = full.total
                item.runtime = full.runtime
                item.year = full.year
                item.link = full.link
                return u
            }
        } catch {
            adding = nil
            session.toasts.show(message: "Couldn't add “\(full.title)”. Try again.")
            return
        }
        dismiss()
    }
}

/// Her own thing: a photo (taken or chosen) and its name, or a link Mira fills in.
struct OwnItemSheet: View {
    let collection: LibraryCollection
    var done: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add to \(collection.title)").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            OwnItemForm(collection: collection, byLink: collection.source == .recipes) { dismiss(); done() }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
    }
}

struct OwnItemForm: View {
    let collection: LibraryCollection
    let byLink: Bool
    let done: () -> Void
    @Environment(MiraSession.self) private var session
    @State private var name = ""
    @State private var link = ""
    @State private var photo: Data?
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    @State private var reading = false
    @Environment(\.dismiss) private var cancel
    @State private var failed = false
    private let catalogues = Catalogues()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if byLink {
                FieldLabel("Paste a link")
                HStack(spacing: 8) {
                    PlainField(placeholder: "https://…", text: $link, submit: { Task { await readLink() } })
                    Button(reading ? "Reading…" : "Fill in") { Task { await readLink() } }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true)).disabled(reading || link.isEmpty)
                }
            }
            HStack(alignment: .top, spacing: 14) {
                PhotoWell(photo: photo)
                VStack(alignment: .leading, spacing: 8) {
                    PlainField(placeholder: "Its name", text: $name, failed: failed, submit: save)
                    HStack(spacing: 8) {
                        #if os(iOS)
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { camera = true } label: { HStack(spacing: 5) { LineIcon(.camera, size: 13); Text("Take a photo") } }
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        }
                        #endif
                        PhotosPicker(selection: $pick, matching: .images) {
                            Text(photo == nil ? "Choose a photo" : "Change photo")
                        }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
            }
            HStack(spacing: 10) {
                Button("Add", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                Button("Cancel") { cancel() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
            }
        }
        .onChange(of: pick) { _, new in
            Task { if let d = try? await new?.loadTransferable(type: Data.self) { photo = PhotoData.shrink(d) } }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $camera) { CameraPicker { photo = PhotoData.shrink($0) }.ignoresSafeArea() }
        #endif
    }

    private func readLink() async {
        reading = true
        defer { reading = false }
        // Says what went wrong instead of turning the name red with no word (sweep 13).
        guard let r = await catalogues.preview(link) else {
            session.toasts.show(message: "Couldn’t read that link. Type the name yourself.")
            return
        }
        if name.isEmpty { name = r.match.title }
        if let img = r.image { photo = PhotoData.shrink(img) }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { failed = true; return }
        let l = link.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try session.perform { c in
                let (item, u) = try c.addPhotoItem(n, photo: photo, to: collection)
                if !l.isEmpty { item.link = l }
                return u
            }
        } catch {
            session.toasts.show(message: "Couldn't add “\(n)”. Try again.")
            return
        }
        done()
    }
}

/// The photo she chose, or an empty frame waiting for one.
struct PhotoWell: View {
    let photo: Data?
    var size: CGFloat = 92
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(MiraTheme.paper2)
            if let img = PhotoData.image(photo) {
                img.resizable().scaledToFill()
            } else {
                LineIcon(.camera, size: 22).foregroundStyle(MiraTheme.faint)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
    }
}

/// A cover from a catalogue's URL (or Open Library's id), with the title until it loads.
struct RemoteCover: View {
    let ref: String?
    let title: String
    var width: CGFloat = 40
    @State private var image: Image?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(MiraTheme.paper2)
            if let image { image.resizable().scaledToFill() }
            else { Text(title).font(MiraTheme.Fonts.inter(7)).foregroundStyle(MiraTheme.faint).lineLimit(3).padding(3) }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .task(id: ref) {
            guard let ref, let data = await OpenLibrary.shared.cover(ref) else { return }
            image = PhotoData.image(data)
        }
        .accessibilityHidden(true)
    }
}

/// Photos are kept small: at most 1200 points on the long side, as JPEG.
enum PhotoData {
    static func image(_ data: Data?) -> Image? {
        guard let data else { return nil }
        #if canImport(UIKit)
        return UIImage(data: data).map { Image(uiImage: $0) }
        #elseif canImport(AppKit)
        return NSImage(data: data).map { Image(nsImage: $0) }
        #else
        return nil
        #endif
    }

    static func shrink(_ data: Data, longSide: CGFloat = 1200) -> Data {
        #if canImport(UIKit)
        guard let img = UIImage(data: data) else { return data }
        let s = min(1, longSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * s, height: img.size.height * s)
        let out = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        return out.jpegData(compressionQuality: 0.8) ?? data
        #elseif canImport(AppKit)
        guard let img = NSImage(data: data), let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return data }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) ?? data
        #else
        return data
        #endif
    }
}
