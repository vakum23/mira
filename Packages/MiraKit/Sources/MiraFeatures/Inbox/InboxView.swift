import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Inbox: lines Mira wasn't sure about. Each shows Mira's guess as a chip.
/// Accept files it as guessed, Change opens the editor, and lines Mira couldn't read
/// get a field to type them out. Every action has an Undo.
public struct InboxView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var editing: EditorTarget?
    @State private var moving: Entry?

    public init() {}

    public var body: some View {
        let _ = session.revision
        let items = session.queries.inbox()

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Inbox")
                            .font(MiraTheme.Fonts.display)
                            .foregroundStyle(MiraTheme.ink)
                        if !items.isEmpty {
                            Text(items.count == 1 ? "1 line to sort" : "\(items.count) lines to sort")
                                .font(MiraTheme.Fonts.callout)
                                .foregroundStyle(MiraTheme.sub)
                        }
                    }
                    Spacer()
                    let readable = items.filter { $0.suggestion != "illegible" }
                    if readable.count > 1 {
                        Button("File all") {
                            session.perform { $0.fileAll(readable) }
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                    }
                }
                .miraEntrance()

                if items.isEmpty {
                    Text("All sorted.")
                        .font(MiraTheme.Fonts.hand)
                        .foregroundStyle(MiraTheme.pencil)
                        .padding(.top, 24)
                        .frame(maxWidth: .infinity)
                } else {
                    Card {
                        VStack(spacing: 0) {
                            ForEach(items) { entry in
                                InboxRow(entry: entry,
                                         change: { editing = EditorTarget(mode: .edit(entry, day: entry.day)) },
                                         move: { moving = entry })
                                if entry.id != items.last?.id {
                                    Divider().overlay(MiraTheme.line)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
        }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(item: $moving) { entry in
            MoveToSheet(title: entry.title, today: session.today, current: entry.day,
                        startMinute: entry.startMinute, durationMinutes: entry.durationMinutes) { target in
                session.perform { c in
                    Undo.combined("Moved", [c.move(entry, to: target), c.file(entry)])
                }
            }
        }
    }
}

/// One Inbox line: what was written, Mira's guess, and the actions.
struct InboxRow: View {
    let entry: Entry
    let change: () -> Void
    let move: () -> Void
    @Environment(MiraSession.self) private var session
    @State private var typed = ""
    @State private var failed = false

    private var illegible: Bool { entry.suggestion == "illegible" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(entry.sourceLine?.text ?? entry.title)
                .font(illegible ? MiraTheme.Fonts.hand : MiraTheme.Fonts.body)
                .foregroundStyle(illegible ? MiraTheme.pencil : MiraTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

            if illegible {
                HStack(spacing: 8) {
                    TextField("Type it out", text: $typed)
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
                        .onSubmit(retype)
                    Button("File", action: retype)
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                }
            } else {
                if let guess = entry.suggestion, !guess.isEmpty {
                    Chip(guess, kind: .suggested)
                }
                HStack(spacing: 8) {
                    Button("Accept") { session.perform { $0.file(entry) } }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    Button("Change", action: change)
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    Button("Move", action: move)
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
        }
        .padding(.vertical, 12)
        .contextMenu {
            Button("Delete", role: .destructive) { session.perform { $0.delete(entry) } }
        }
        .accessibilityElement(children: .contain)
    }

    private func retype() {
        do {
            try session.perform { try $0.retype(entry, as: typed) }
            typed = ""
            failed = false
        } catch {
            failed = true
        }
    }
}
