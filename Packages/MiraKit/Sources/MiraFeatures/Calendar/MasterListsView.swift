import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Year › Lists: long-lived lists such as "2027 big things". Lines can be edited, deleted
/// (with Undo) or sent to Anytime.
struct MasterListsView: View {
    @Environment(MiraSession.self) private var session
    @State private var newTitle = ""
    @State private var titleFailed = false

    var body: some View {
        let _ = session.revision
        let lists = session.queries.masterLists()
        VStack(alignment: .leading, spacing: 14) {
            ForEach(lists) { MasterListCard(list: $0) }
            Card {
                CardHeader("New list")
                HStack(spacing: 8) {
                    PlainField(placeholder: "Name it", text: $newTitle, failed: titleFailed, submit: addList)
                    Button("Add", action: addList)
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
            }
        }
    }

    private func addList() {
        do {
            try session.perform { try $0.addList(newTitle).1 }
            newTitle = ""
            titleFailed = false
        } catch {
            titleFailed = true
        }
    }
}

struct MasterListCard: View {
    let list: MasterList
    @Environment(MiraSession.self) private var session
    @State private var line = ""
    @State private var renaming = false
    @State private var title = ""
    @State private var editingIndex: Int?
    @State private var editText = ""
    @State private var lineFailed = false

    var body: some View {
        Card {
            if renaming {
                HStack(spacing: 8) {
                    PlainField(placeholder: "List name", text: $title, failed: title.trimmingCharacters(in: .whitespaces).isEmpty, submit: rename)
                    Button("Save", action: rename).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
            } else {
                CardHeader(list.title, detail: list.lines.isEmpty ? nil : "\(list.lines.count)") {
                    Menu {
                        Button("Rename") { title = list.title; renaming = true }
                        Button("Delete list", role: .destructive) { session.perform { $0.delete(list) } }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(MiraTheme.sub)
                            .frame(width: 30, height: 30)
                    }
                    .accessibilityLabel("List actions")
                }
            }
            ForEach(Array(list.lines.enumerated()), id: \.offset) { index, text in
                if editingIndex == index {
                    HStack(spacing: 8) {
                        PlainField(placeholder: "Line", text: $editText, failed: lineFailed) { saveLine(index) }
                        Button("Save") { saveLine(index) }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    }
                } else {
                    HStack {
                        Text(text).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        Spacer()
                    }
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button("Edit") { editText = text; editingIndex = index }
                        Button("Send to Anytime") { try? session.perform { try $0.sendToAnytime(lineAt: index, of: list) } }
                        Button("Delete", role: .destructive) { try? session.perform { try $0.deleteLine(at: index, of: list) } }
                    }
                }
            }
            PlainField(placeholder: "Add a line", text: $line, failed: false) {
                if (try? session.perform({ try $0.addLine(line, to: list) })) != nil { line = "" }
            }
        }
    }

    private func rename() {
        if (try? session.perform({ try $0.rename(list, to: title) })) != nil { renaming = false }
    }

    private func saveLine(_ index: Int) {
        if (try? session.perform({ try $0.editLine(at: index, of: list, to: editText) })) != nil {
            editingIndex = nil
            lineFailed = false
        } else {
            lineFailed = true
        }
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
