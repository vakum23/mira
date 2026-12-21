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
                                Text(r.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.sub)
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

/// An area's ⋯ menu: rename, archive, delete. The last two ask first, then go back to the areas.
struct AreaMenu: View {
    let group: AreaGroup
    let gone: () -> Void
    @Environment(MiraSession.self) private var session
    @State private var renaming = false
    @State private var confirmArchive = false
    @State private var confirmDelete = false

    var body: some View {
        let n = group.projects.count
        Menu {
            Button("Rename…") { renaming = true }
            Button("Archive…") { confirmArchive = true }
            Button("Delete…", role: .destructive) { confirmDelete = true }
        } label: {
            LineIcon(.dots, size: 15).foregroundStyle(MiraTheme.sub).frame(minWidth: 36, minHeight: 30)
                .overlay(Capsule().strokeBorder(MiraTheme.line))
                .contentShape(Capsule())
        }
        .accessibilityLabel("More for \(group.name)")
        .sheet(isPresented: $renaming) { RenameAreaSheet(group: group) }
        .sheet(isPresented: $confirmArchive) {
            ConfirmSheet(title: "Archive \(group.name)?",
                         message: n == 0 ? "You can bring it back from Archived, at the end of your areas."
                             : "Its \(n == 1 ? "project shows" : "\(n) projects show") under “\(AreaGroup.noAreaName)” until you unarchive it.",
                         confirmLabel: "Archive", danger: false) {
                session.perform { $0.archive(group.areas) }
                gone()
            }
        }
        .sheet(isPresented: $confirmDelete) {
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

struct RenameAreaSheet: View {
    let group: AreaGroup
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Rename area").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            PlainField(placeholder: "Name", text: $name, failed: problem != nil, submit: save)
                .onChange(of: name) { problem = nil }
            if let problem { Text(problem).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
            }
        }
        .miraSheet(.small)
        .onAppear { if name.isEmpty { name = group.name } }
    }

    private func save() {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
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
