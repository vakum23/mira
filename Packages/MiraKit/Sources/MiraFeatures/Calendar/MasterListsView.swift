import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Year › Lists (prototype `masterLists`): long-lived lists such as "2027 big things", in her
/// hand on ruled lines. The name and every line edit in place; each line can go to Anytime or be
/// deleted (with Undo); "New list" is a dashed card you name (designer 12).
struct MasterListsView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var layout
    @State private var naming = false
    @State private var newTitle = ""
    @State private var titleFailed = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        let _ = session.revision
        let lists = session.queries.masterLists()
        LazyVGrid(columns: [GridItem(.adaptive(minimum: layout.isPhone ? 280 : 300), spacing: 16, alignment: .top)], spacing: 16) {
            // Naming one, its card comes first, where the page's + can be seen to open it.
            if naming { newCard }
            ForEach(lists) { MasterListCard(list: $0, all: lists) }
            if !naming { newCard }
        }
        // The page's +: the same as the dashed card, a new list to name (build 10).
        .offersAdd(.lists) { _ in naming = true }
    }

    @ViewBuilder
    private var newCard: some View {
        let shape = RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius)
        if naming {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Name this list", text: $newTitle)
                    .font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit(addList)
                    .shake(when: titleFailed)
                HStack {
                    Button("Cancel") { naming = false; newTitle = ""; titleFailed = false }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    Spacer()
                    Button("Add", action: addList).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 180, alignment: .topLeading)
            .overlay(shape.strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .onAppear { nameFocused = true }
        } else {
            Button { naming = true } label: {
                VStack(spacing: 4) {
                    LineIcon(.plus, size: 24).foregroundStyle(MiraTheme.accent)
                    Text("New list").font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink)
                    Text("you name it").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                }
                .frame(maxWidth: .infinity, minHeight: 180)
                .overlay(shape.strokeBorder(MiraTheme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                .contentShape(shape)
            }
            .buttonStyle(PressScale())
            .miraHover(.lift, radius: MiraTheme.Metrics.cardRadius)
        }
    }

    private func addList() {
        do {
            try session.perform { try $0.addList(newTitle).1 }
            newTitle = ""
            titleFailed = false
            naming = false
        } catch {
            titleFailed = true
        }
    }
}

/// One master list: the name, the lines in her hand, and a line to write the next one.
struct MasterListCard: View {
    let list: MasterList
    /// Every list in her order, for Move up / Move down and drops.
    var all: [MasterList] = []
    @Environment(MiraSession.self) private var session
    @State private var title = ""
    @State private var line = ""
    @State private var edits: [Int: String] = [:]
    @FocusState private var focus: Field?

    private enum Field: Hashable { case title, line(Int), add }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                TextField("Name this list", text: $title)
                    .font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .title)
                    .submitLabel(.done)
                    .onSubmit(rename)
                Menu {
                    // Her order, as everything she makes (Dec 21); drag the card too.
                    ReorderMenuItems(listMoves(session, all, list) { $0.moveList($1, in: $2, before: $3) })
                    Button("Delete list", role: .destructive) { session.perform { $0.delete(list) } }
                } label: {
                    LineIcon(.dots, size: 16).foregroundStyle(MiraTheme.sub).frame(width: 30, height: 30)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("List actions")
            }
            .padding(.bottom, 6)
            ForEach(Array(list.lines.enumerated()), id: \.offset) { index, text in
                lineRow(index, text)
            }
            HStack(spacing: 6) {
                TextField("write a line…", text: $line)
                    .font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .add)
                    .submitLabel(.next)
                    .onSubmit(addLine)
            }
            .frame(height: 34, alignment: .bottom)
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.Today.pageRule).frame(height: 1) }
            .reorderEnd(linePrefix) { moveLine(from: $0, before: nil) }
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .calShadow(0.12, radius: 14, y: 8)
        .reorderable("mira.list:", id: list.id.uuidString,
                     moves: listMoves(session, all, list) { $0.moveList($1, in: $2, before: $3) }, menu: false) { id in
            listDrop(session, all, id: id, idOf: { $0.id }, before: list) { $0.moveList($1, in: $2, before: $3) }
        }
        .onAppear { title = list.title }
        .onChange(of: list.title) { _, t in if focus != .title { title = t } }
        .onChange(of: focus) { old, _ in
            // Leaving a field saves it, as the prototype's forms do on blur.
            if old == .title { rename() }
            if case .line(let i)? = old { saveLine(i) }
        }
    }

    /// A line's actions show on the line being edited, and on a long press or to VoiceOver on
    /// every line; not as a column of the same amber words down each list (UI review 20).
    private func lineRow(_ index: Int, _ text: String) -> some View {
        let active = focus == .line(index)
        let send = { _ = try? session.perform { try $0.sendToAnytime(lineAt: index, of: list) } }
        let delete = {
            edits[index] = nil
            _ = try? session.perform { try $0.deleteLine(at: index, of: list) }
        }
        return HStack(spacing: 6) {
            TextField("", text: Binding(get: { edits[index] ?? text }, set: { edits[index] = $0 }))
                .font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk)
                .textFieldStyle(.plain)
                .lineLimit(1)
                .focused($focus, equals: .line(index))
                .submitLabel(.done)
                .onSubmit { saveLine(index) }
                .accessibilityLabel("Edit line")
            if active {
                Button("→ Anytime", action: send)
                    .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accent)
                    .buttonStyle(.plain)
                    .fixedSize()
                    .accessibilityLabel("Send \(text) to Anytime")
                Button(action: delete) {
                    LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint).frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(text)")
            }
        }
        .frame(height: 34, alignment: .bottom)
        .padding(.bottom, 2)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.Today.pageRule).frame(height: 1) }
        .reorderable(linePrefix, id: String(index), moves: lineMoves(index), menu: false) { moveLine(from: $0, before: index) }
        .contextMenu {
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
        guard list.lines.indices.contains(index), t.trimmingCharacters(in: .whitespaces) != list.lines[index] else { return }
        _ = try? session.perform { try $0.editLine(at: index, of: list, to: t) }
    }

    private func addLine() {
        if (try? session.perform({ try $0.addLine(line, to: list) })) != nil { line = "" }
        // Keep writing: the cursor stays on the next line (UI 12).
        focus = .add
    }
}

/// A plain text field on paper, flagged red when its value is refused.
struct PlainField: View {
    let placeholder: String
    @Binding var text: String
    var failed: Bool = false
    var submit: () -> Void = {}

    var body: some View {
        TextField(placeholder, text: $text)
            .font(MiraTheme.Fonts.body)
            .foregroundStyle(MiraTheme.ink)
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay {
                RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius)
                    .stroke(failed ? MiraTheme.danger : MiraTheme.line)
            }
            .shake(when: failed)
            .onSubmit(submit)
    }
}
