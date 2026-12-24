import SwiftUI

/// The one dropdown for choosing from a list that can grow: areas, projects, collections,
/// people, calendars, topics. A small fixed set of choices stays as chips; anything she adds
/// to herself is a dropdown (astrid, Dec 19: "what if I have like 50 areas?"). It opens a
/// paper list, with search once the list is long, "None" when it may be empty, and "New …"
/// when she can add one right here.
public struct MiraDropdown: View {
    public struct Option: Identifiable, Hashable {
        public var id: String
        public var label: String
        public var detail: String?
        public init(id: String, label: String, detail: String? = nil) {
            self.id = id
            self.label = label
            self.detail = detail
        }
    }

    let placeholder: String
    let options: [Option]
    @Binding var selection: String?
    var noneLabel: String?
    var newLabel: String?
    var add: ((String) -> String?)?
    /// A set list that never grows (alert times): no search field, however many (build 14, 5.88).
    var fixed: Bool

    @State private var open = false
    @State private var query = ""
    @State private var naming = false
    @State private var newName = ""
    @FocusState private var focused: Bool

    /// `noneLabel` adds a choice for nothing; `newLabel` with `add` lets her make one (return
    /// the new option's id, or nil when it couldn't be made).
    /// `fixed` marks a set list that can't grow, such as alert times: it never gets a search field.
    public init(_ placeholder: String, options: [Option], selection: Binding<String?>, noneLabel: String? = nil,
                newLabel: String? = nil, fixed: Bool = false, add: ((String) -> String?)? = nil) {
        self.fixed = fixed
        self.placeholder = placeholder
        self.options = options
        self._selection = selection
        self.noneLabel = noneLabel
        self.newLabel = newLabel
        self.add = add
    }

    /// Search shows once scanning the list by eye gets slow: past 8, on a list that can grow
    /// (build 14, 5.88: eight fixed alert times had a search field over them).
    static let searchFrom = 8
    static func showsSearch(count: Int, fixed: Bool) -> Bool { !fixed && count > searchFrom }

    private var chosen: Option? { options.first { $0.id == selection } }

    private var shown: [Option] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return options }
        return options.filter { $0.label.lowercased().contains(q) }
    }

    public var body: some View {
        Button { open = true } label: {
            HStack(spacing: 8) {
                Text(chosen?.label ?? placeholder)
                    .font(MiraTheme.Fonts.inter(13.5).weight(.medium))
                    .foregroundStyle(chosen == nil ? MiraTheme.faint : MiraTheme.ink)
                    .lineLimit(1)
                Spacer(minLength: 6)
                LineIcon(.chev, size: 14).foregroundStyle(MiraTheme.sub)
            }
            .padding(.horizontal, 13)
            .frame(minHeight: MiraTheme.Metrics.controlHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.paper2, in: Capsule())
            .overlay(Capsule().strokeBorder(MiraTheme.line))
            .contentShape(Rectangle())
            // Drawn 34 tall; a finger gets 44 (component tests, build 10).
            .hitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(placeholder)
        .accessibilityValue(chosen?.label ?? (noneLabel ?? "None"))
        #if os(watchOS)
        .sheet(isPresented: $open) {
            list.onDisappear { query = ""; naming = false; newName = "" }
        }
        #else
        .popover(isPresented: $open, arrowEdge: .bottom) {
            list
                .presentationCompactAdaptation(.popover)
                .onDisappear { query = ""; naming = false; newName = "" }
        }
        #endif
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if Self.showsSearch(count: options.count, fixed: fixed) {
                TextField("Search", text: $query)
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 10).frame(height: 32)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 8))
                    .padding(10)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let noneLabel, query.isEmpty {
                        row(noneLabel, detail: nil, on: selection == nil, faint: true) { selection = nil; open = false }
                    }
                    ForEach(shown) { o in
                        row(o.label, detail: o.detail, on: o.id == selection, faint: false) { selection = o.id; open = false }
                    }
                    if shown.isEmpty && !query.isEmpty {
                        Text("Nothing called “\(query)”").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                    }
                }
            }
            .frame(maxHeight: 320)
            if let newLabel, add != nil {
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                if naming {
                    HStack(spacing: 8) {
                        TextField("Name", text: $newName)
                            .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                            .textFieldStyle(.plain)
                            .focused($focused)
                            .onSubmit(make)
                            // Focus once the field is on screen, so she can type straight away.
                            .task { focused = true }
                        Button("Add", action: make)
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.horizontal, 12).frame(height: 46)
                } else {
                    Button {
                        newName = query
                        naming = true
                    } label: {
                        Text(newLabel).font(MiraTheme.Fonts.body.weight(.semibold)).foregroundStyle(MiraTheme.accent)
                            .padding(.horizontal, 14).frame(height: 44).frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(minWidth: 240, idealWidth: 280)
        .background(MiraTheme.card)
    }

    private func make() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let id = add?(name) else { return }
        selection = id
        open = false
    }

    private func row(_ label: String, detail: String?, on: Bool, faint: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).font(MiraTheme.Fonts.body).foregroundStyle(faint ? MiraTheme.sub : MiraTheme.ink).lineLimit(1)
                    if let detail { Text(detail).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1) }
                }
                Spacer(minLength: 6)
                if on { LineIcon(.check, size: 15).foregroundStyle(MiraTheme.accent) }
            }
            .padding(.horizontal, 14).frame(minHeight: 42)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? MiraTheme.accentSoft.opacity(0.5) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
