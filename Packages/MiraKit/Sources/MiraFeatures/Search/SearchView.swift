import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Search across items, notes, people, collections and projects. Date words ("tomorrow",
/// "this week", "friday") narrow the results to those days.
public struct SearchView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var text = ""
    @State private var kinds: Set<SearchKind> = []
    @State private var editing: EditorTarget?
    @FocusState private var focused: Bool

    public init() {}

    public var body: some View {
        let _ = session.revision
        let hits = session.queries.search(text, kinds: kinds.isEmpty ? Set(SearchKind.allCases) : kinds,
                                          today: session.today, weekStart: session.weekStart)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Search").font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                PlainField(placeholder: "Search everything", text: $text)
                    .focused($focused)
                FlowLayout(spacing: 6) {
                    ForEach(SearchKind.allCases, id: \.self) { k in
                        ChipButton(k.label, isOn: kinds.contains(k)) {
                            if kinds.contains(k) { kinds.remove(k) } else { kinds.insert(k) }
                        }
                    }
                }
                if !text.isEmpty && hits.isEmpty {
                    Text("Nothing found.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                }
                if !hits.isEmpty {
                    Card {
                        ForEach(hits.prefix(60)) { hit in
                            Button { open(hit.doc) } label: {
                                HStack(alignment: .firstTextBaseline) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hit.doc.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                                        Text(hit.doc.kind.label).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.faint)
                                    }
                                    Spacer()
                                    if let d = hit.doc.day {
                                        Text(Labels.day(d, today: session.today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                                    }
                                }
                                .frame(minHeight: 40)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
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
        .task {
            // A beat after the page appears, so focus lands on the Mac too (⌘K).
            try? await Task.sleep(for: .milliseconds(200))
            focused = true
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
    }

    private func open(_ doc: SearchDoc) {
        switch session.queries.target(of: doc) {
        case .entry(let e)?: editing = EditorTarget(mode: .edit(e, day: e.day))
        case .project?: openPlace(.vision)
        case .person?, .collection?, .item?: openPlace(.library)
        case nil: break
        }
    }
}

extension SearchKind {
    var label: String {
        switch self {
        case .item: return "Tasks and events"
        case .note: return "Notes"
        case .person: return "People"
        case .collection: return "Collections"
        case .project: return "Projects"
        }
    }
}
