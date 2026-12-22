import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// "Archived · 2", closed until she taps it, at the end of Habits and of the areas: each with
/// Unarchive (prototype "Paused and archived"). Nothing shows when nothing is archived.
struct ArchivedFold: View {
    struct Row: Identifiable {
        let id: UUID
        let title: String
        var detail: String? = nil
        let unarchive: () -> Void
    }

    let rows: [Row]
    @State private var open = false

    var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Button { withAnimation(MiraTheme.Motion.spring) { open.toggle() } } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("Archived · \(rows.count)").font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.sub)
                        Spacer(minLength: 0)
                        LineIcon(.chev, size: 15).foregroundStyle(MiraTheme.faint).rotationEffect(.degrees(open ? 180 : 0))
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Archived, \(rows.count)")
                .accessibilityValue(open ? "open" : "closed")
                if open {
                    ForEach(rows) { r in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                EmojiTitle(r.title).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.sub)
                                if let d = r.detail { Text(d).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Unarchive", action: r.unarchive)
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                                .fixedSize()
                                .accessibilityLabel("Unarchive \(r.title)")
                        }
                        .padding(.vertical, 8)
                        .transition(.opacity)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 18))
            .padding(.top, 8)
        }
    }
}

enum AreaAction { case rename, archive, delete }

/// An area's ⋯ menu: rename, archive, delete. The last two ask first, then go back to the areas.
struct AreaMenu: View {
    let group: AreaGroup
    let gone: () -> Void
    @State private var acting: (group: AreaGroup, action: AreaAction)?

    var body: some View {
        Menu {
            Button("Rename…") { acting = (group, .rename) }
            Button("Archive…") { acting = (group, .archive) }
            Button("Delete…", role: .destructive) { acting = (group, .delete) }
        } label: {
            HeaderMore()
        }
        .accessibilityLabel("More for \(group.name)")
        .areaActions(Binding(get: { acting }, set: { acting = $0 }), gone: gone)
    }
}

extension View {
    /// The sheets behind an area's Rename, Archive and Delete, wherever they're asked for: its ⋯
    /// on its page, or holding its card.
    func areaActions(_ acting: Binding<(group: AreaGroup, action: AreaAction)?>, gone: @escaping () -> Void = {}) -> some View {
        modifier(AreaSheets(acting: acting, gone: gone))
    }
}

private struct AreaSheets: ViewModifier {
    @Binding var acting: (group: AreaGroup, action: AreaAction)?
    let gone: () -> Void
    @Environment(MiraSession.self) private var session

    private func shows(_ a: AreaAction) -> Binding<Bool> {
        Binding(get: { acting?.action == a }, set: { if !$0 { acting = nil } })
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: shows(.rename)) { if let g = acting?.group { RenameAreaSheet(group: g) } }
            .sheet(isPresented: shows(.archive)) {
                if let group = acting?.group {
                    let n = group.projects.count
                    ConfirmSheet(title: "Archive \(group.name)?",
                                 message: n == 0 ? "You can bring it back from Archived, at the end of your areas."
                                     : "Its \(n == 1 ? "project shows" : "\(n) projects show") under “\(AreaGroup.noAreaName)” until you unarchive it.",
                                 confirmLabel: "Archive", danger: false) {
                        session.perform { $0.archive(group.areas) }
                        gone()
                    }
                }
            }
            .sheet(isPresented: shows(.delete)) {
                if let group = acting?.group {
                    let n = group.projects.count
                    ConfirmSheet(title: "Delete \(group.name)?",
                                 message: n == 0 ? "Anything filed under it stays, with no area."
                                     : "Its \(n == 1 ? "project stays" : "\(n) projects stay"), with everything in \(n == 1 ? "it" : "them"). They just won’t have an area.",
                                 confirmLabel: "Delete") {
                        session.perform { $0.delete(group.areas) }
                        gone()
                    }
                }
            }
    }
}

struct RenameAreaSheet: View {
    let group: AreaGroup
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var emoji = ""
    @State private var name = ""
    @State private var problem: String?
    @FocusState private var naming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Rename area").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            // Its emoji on its own, so a new one doesn't mean retyping the name (UX review P18).
            HStack(spacing: 10) {
                TextField("🙂", text: $emoji)
                    .font(MiraTheme.Fonts.inter(22)).multilineTextAlignment(.center).textFieldStyle(.plain)
                    .frame(width: MiraTheme.Metrics.emojiField, height: MiraTheme.Metrics.controlHeight)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(MiraTheme.line))
                    .accessibilityLabel("Emoji")
                    .onChange(of: emoji) { _, new in
                        // One picture at most; a typed letter isn't one.
                        let picked = new.leadingEmoji.map { String($0.suffix(1)) } ?? ""
                        if picked != new { emoji = picked }
                    }
                PlainField(placeholder: "Name", text: $name, failed: problem != nil, submit: save)
                    .focused($naming)
                    .onChange(of: name) { problem = nil }
            }
            if let problem { Text(problem).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
        }
        .miraSheet(.small)
        .onAppear {
            if name.isEmpty {
                emoji = group.name.leadingEmoji ?? ""
                name = group.name.withoutLeadingEmoji
            }
            naming = true
        }
    }

    private func save() {
        let words = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { problem = "An area needs a name."; return }
        let t = emoji.isEmpty ? words : "\(emoji) \(words)"
        guard t != group.name else { dismiss(); return }
        do {
            try session.perform { try $0.rename(group.areas, to: t) }
            dismiss()
        } catch AreaError.nameTaken {
            problem = "You already have an area called \(t)."
        } catch {
            problem = "An area needs a name."
        }
    }
}

/// New area (the Areas tab's +, build 10): one name field, Cancel and Create. A name she already
/// has says so instead of making a second.
struct NewAreaSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var problem: String?
    @FocusState private var naming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New area").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            PlainField(placeholder: "Name", text: $name, failed: problem != nil, submit: create)
                .focused($naming)
                .onChange(of: name) { problem = nil }
            if let problem { Text(problem).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Create", action: create).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
        }
        .miraSheet(.small)
        .onAppear { naming = true }
    }

    private func create() {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { problem = "An area needs a name."; return }
        if session.queries.areas().contains(where: { $0.name.lowercased() == t.lowercased() }) {
            problem = "You already have an area called \(t)."
            return
        }
        guard let made = session.commands.addArea(t) else { problem = "An area needs a name."; return }
        session.show(made.1)
        dismiss()
    }
}
