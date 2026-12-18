import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// The notebook. On iPad you write with Pencil; everywhere you can type a line.
/// Parse reads the page and files each line, with Mira's pencil marks beside them.
public struct NotebookView: View {
    @Environment(MiraSession.self) private var session
    @State private var day: LocalDay?
    @State private var typed = ""
    @State private var parsing = false
    @State private var chip: String?
    @State private var tool: InkTool = .pen
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @State private var confirmDelete = false
    @State private var pageWidth: CGFloat = 0
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PKCanvasView()
    #endif

    public init(startDay: LocalDay? = nil) {
        _day = State(initialValue: startDay)
    }

    public var body: some View {
        let _ = session.revision
        let today = session.today
        let current = day ?? today
        let page = session.queries.page(on: current)

        VStack(spacing: 0) {
            toolbar(day: current, today: today, page: page)
            Divider().overlay(MiraTheme.line)
            ScrollView {
                ZStack(alignment: .topLeading) {
                    PaperBackground(marginWidth: marginWidth)
                    #if canImport(PencilKit) && os(iOS)
                    InkCanvas(canvas: canvas, tool: tool, drawing: page?.drawing) { data in
                        let p = page ?? session.commands.page(for: current)
                        session.commands.setDrawing(data, on: p)
                    }
                    .frame(minHeight: 1400)
                    #endif
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array((page?.typedLines ?? []).enumerated()), id: \.offset) { _, line in
                            TypedLine(text: line, mark: mark(for: line, on: page), marginWidth: marginWidth)
                        }
                        if !Device.isPad {
                            TextField("Write a line", text: $typed)
                                .font(MiraTheme.Fonts.body)
                                .foregroundStyle(MiraTheme.ink)
                                .textFieldStyle(.plain)
                                .frame(height: 32)
                                .padding(.trailing, marginWidth)
                                .onSubmit { addLine(on: current) }
                        }
                    }
                    // On iPad the whole page takes ink, so typed lines never catch the Pencil.
                    .allowsHitTesting(!Device.isPad)
                    .padding(.leading, 64)
                    .padding(.top, 26)
                    // Mira's marks for handwritten lines sit in the margin, level with the line,
                    // never on top of the writing.
                    if session.showMarks && marginWidth > 0 {
                        ForEach(marginMarks(page), id: \.id) { m in
                            PencilMark(text: m.text, wraps: true)
                                .frame(width: marginWidth - 34, alignment: .leading)
                                .offset(x: pageWidth - marginWidth + 18, y: m.y)
                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
            }
            .background(MiraTheme.cardWarm)
        }
        .overlay(alignment: .top) {
            if let chip {
                Chip(chip, kind: .due)
                    .padding(.top, 64)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sheet(isPresented: $confirmDelete) {
            if let page {
                ConfirmSheet(title: "Delete this page?", message: "Its tasks and notes stay where they were filed.",
                             confirmLabel: "Delete page") {
                    session.perform { $0.delete(page, deleteItems: false) }
                }
            }
        }
    }

    // MARK: Toolbar

    private func toolbar(day: LocalDay, today: LocalDay, page: Page?) -> some View {
        HStack(spacing: 14) {
            Button { self.day = day.adding(days: -1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Previous page")
            Text(Labels.day(day, today: today)).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                .lineLimit(1)
                .fixedSize()
            Button { self.day = day.adding(days: 1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("Next page")

            Spacer()

            #if canImport(PencilKit) && os(iOS)
            if sizeClass == .compact {
                // A phone is too narrow for four tool buttons and Parse: pick the tool from one button.
                Menu {
                    Picker("Tool", selection: $tool) {
                        ForEach(InkTool.allCases, id: \.self) { t in
                            Label(t.label, systemImage: t.symbol).tag(t)
                        }
                    }
                } label: {
                    Image(systemName: tool.symbol)
                        .foregroundStyle(MiraTheme.ink)
                        .frame(width: 30, height: 30)
                        .background(MiraTheme.paper2, in: Circle())
                }
                .accessibilityLabel("Tool: \(tool.label)")
            } else {
            ForEach(InkTool.allCases, id: \.self) { t in
                Button { tool = t } label: {
                    Image(systemName: t.symbol)
                        .foregroundStyle(tool == t ? MiraTheme.ink : MiraTheme.faint)
                        .frame(width: 30, height: 30)
                        .background(tool == t ? MiraTheme.paper2 : .clear, in: Circle())
                }
                .accessibilityLabel(t.label)
            }
            }
            Button { canvas.undoManager?.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .accessibilityLabel("Undo ink")
            #endif

            Menu {
                Button(session.showMarks ? "Hide Mira's marks" : "Show Mira's marks") { session.showMarks.toggle() }
                if page != nil { Button("Delete page…", role: .destructive) { confirmDelete = true } }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("Page options")

            Button {
                Task { await parse(day: day, page: page) }
            } label: {
                HStack(spacing: 6) {
                    if page?.hasUnparsedChanges == true {
                        Circle().fill(MiraTheme.accent).frame(width: 7, height: 7)
                    }
                    Text(parsing ? "Parsing…" : "Parse")
                        .lineLimit(1)
                }
                .fixedSize()
            }
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .disabled(parsing || page == nil)
        }
        .buttonStyle(.plain)
        .foregroundStyle(MiraTheme.sub)
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(MiraTheme.paper)
    }

    // MARK: Actions

    private func addLine(on day: LocalDay) {
        let text = typed.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        let page = session.commands.page(for: day)
        _ = session.commands.appendLine(text, to: page)
        session.changed()
        typed = ""
    }

    private func parse(day: LocalDay, page: Page?) async {
        guard let page else { return }
        parsing = true
        defer { parsing = false }
        let (summary, undo) = await PageParser.parse(page, day: day, session: session)
        session.show(undo)
        withAnimation(MiraTheme.Motion.spring) { chip = summary.label }
        try? await Task.sleep(for: .seconds(2.5))
        withAnimation(MiraTheme.Motion.ease) { chip = nil }
    }

    private func mark(for line: String, on page: Page?) -> String? {
        guard session.showMarks else { return nil }
        return (page?.lines ?? []).first { $0.text == line && $0.bounds == nil }?.mark
    }

    /// The right margin where Mira writes, as in the prototype: none on a phone, narrower on a
    /// portrait iPad.
    private var marginWidth: CGFloat {
        #if os(iOS)
        if sizeClass == .compact || pageWidth < 600 { return 0 }
        #endif
        return pageWidth < 900 ? 180 : 250
    }

    struct MarginMark: Identifiable {
        let id: UUID
        let text: String
        let y: CGFloat
    }

    /// One mark per handwritten line, level with its line, nudged down so two never touch.
    private func marginMarks(_ page: Page?) -> [MarginMark] {
        var out: [MarginMark] = []
        var nextFree: CGFloat = 0
        let lines = (page?.lines ?? []).compactMap { l -> (CaptureLine, LineBounds)? in
            guard let b = l.bounds, !l.mark.isEmpty else { return nil }
            return (l, b)
        }
        for (line, b) in lines.sorted(by: { $0.1.y < $1.1.y }) {
            // Sit on the line's baseline, like pencil on ruled paper.
            let y = max(b.y + b.height - 24, nextFree)
            out.append(MarginMark(id: line.id, text: PencilMark.label(line.mark), y: y))
            nextFree = y + 26
        }
        return out
    }
}

// MARK: - Parse

/// Reads a page (typed lines and ink) and files each line, with one Undo for the lot.
@MainActor
enum PageParser {
    static func parse(_ page: Page, day: LocalDay, session: MiraSession) async -> (FileSummary, Undo) {
        var lines: [(text: String, bounds: LineBounds?, legibility: Double)] = page.typedLines.map { ($0, nil, 1) }
        #if canImport(PencilKit) && os(iOS)
        if let data = page.drawing, let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty {
            let rect = drawing.bounds.insetBy(dx: -20, dy: -20)
            // Read dark ink on white, whatever the theme, so dark mode reads as well as light.
            var image = UIImage()
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                image = drawing.image(from: rect, scale: 2)
            }
            if let cg = image.cgImage, let read = try? await TextRecognizer.lines(in: cg) {
                lines += read.map { r in
                    // Back into page points.
                    let b = LineBounds(x: rect.minX + r.bounds.x / 2, y: rect.minY + r.bounds.y / 2,
                                       width: r.bounds.width / 2, height: r.bounds.height / 2)
                    return (r.text, b, r.confidence)
                }
            }
        }
        #endif

        let context = parseContext(day: day, session: session)
        let pipeline = ParsePipeline()
        var toFile: [LineToFile] = []
        for line in lines {
            var parsed = RuleParser.parse(line.text, context: context)
            if parsed.needsModel && pipeline.refiner.isAvailable {
                parsed = await pipeline.refiner.refine(parsed, context: context)
            }
            toFile.append(LineToFile(parsed: parsed, bounds: line.bounds, legibility: line.legibility))
        }
        return session.commands.file(toFile, on: page, gate: pipeline.gate)
    }

    private static func parseContext(day: LocalDay, session: MiraSession) -> ParseContext {
        let q = session.queries
        let people = (try? session.commands.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil })))?.map(\.name) ?? []
        return ParseContext(pageDay: day, people: people, projects: q.projects().map(\.title), habits: q.habits().map(\.title))
    }
}

// MARK: - Pieces

enum InkTool: CaseIterable {
    case pen, marker, eraser, lasso

    var symbol: String {
        switch self {
        case .pen: return "pencil.tip"
        case .marker: return "highlighter"
        case .eraser: return "eraser"
        case .lasso: return "lasso"
        }
    }

    var label: String {
        switch self {
        case .pen: return "Pen"
        case .marker: return "Marker"
        case .eraser: return "Eraser"
        case .lasso: return "Lasso"
        }
    }
}

/// Paper with faint lines and, on iPad and Mac, a pink rule before Mira's right margin.
struct PaperBackground: View {
    var marginWidth: CGFloat = 0
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 58
            while y < size.height {
                ctx.stroke(Path { p in p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: size.width, y: y)) },
                           with: .color(MiraTheme.rule), lineWidth: 0.6)
                y += 32
            }
            if marginWidth > 0 {
                let x = size.width - marginWidth
                ctx.stroke(Path { p in p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x, y: size.height)) },
                           with: .color(MiraTheme.margin), lineWidth: 1.5)
            }
        }
        .frame(minHeight: 1400)
        .allowsHitTesting(false)
    }
}

/// A typed line on the page. Its mark sits in the margin, or after the line on a phone.
struct TypedLine: View {
    let text: String
    let mark: String?
    var marginWidth: CGFloat = 0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(text).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
            if marginWidth == 0, let mark, !mark.isEmpty { PencilMark(text: PencilMark.label(mark)) }
            Spacer(minLength: 0)
            if marginWidth > 0 {
                Group {
                    if let mark, !mark.isEmpty { PencilMark(text: PencilMark.label(mark), wraps: true) }
                }
                .padding(.leading, 18)
                .padding(.trailing, 16)
                .frame(width: marginWidth, alignment: .leading)
            }
        }
        .frame(minHeight: 32)
    }
}

/// Mira's pencil mark: a short note in Caveat, in amber ink.
struct PencilMark: View {
    let text: String
    var wraps = false

    /// "→ 8:00 PM" for a filed line, "? Inbox" for one waiting to be sorted.
    static func label(_ mark: String) -> String {
        mark == "in Inbox" ? "? Inbox" : "→ " + mark
    }

    var body: some View {
        Text(text).font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.accentInk)
            .lineLimit(wraps ? 2 : 1)
            .fixedSize(horizontal: false, vertical: wraps)
    }
}

#if canImport(PencilKit) && os(iOS)
/// PencilKit's canvas: ink, palm rejection, Pencil only when a Pencil is paired.
struct InkCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    let tool: InkTool
    let drawing: Data?
    /// The notebook follows the system: with a Pencil paired, only the Pencil writes.
    var drawingPolicy: PKCanvasViewDrawingPolicy = .default
    let onChange: (Data) -> Void

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = drawingPolicy
        // The page scrolls, not the canvas, so a finger drag moves the page.
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        if let drawing, let d = try? PKDrawing(data: drawing) { canvas.drawing = d }
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        context.coordinator.onChange = onChange
        let ink = UIColor(MiraTheme.ink)
        switch tool {
        case .pen: view.tool = PKInkingTool(.pen, color: ink, width: 2.4)
        case .marker: view.tool = PKInkingTool(.marker, color: UIColor(MiraTheme.accent2).withAlphaComponent(0.35), width: 14)
        case .eraser: view.tool = PKEraserTool(.vector)
        case .lasso: view.tool = PKLassoTool()
        }
        // A new page: load its ink without echoing a change back.
        let incoming = drawing ?? Data()
        if context.coordinator.lastLoaded != incoming && incoming != view.drawing.dataRepresentation() {
            context.coordinator.lastLoaded = incoming
            context.coordinator.loading = true
            view.drawing = (try? PKDrawing(data: incoming)) ?? PKDrawing()
            context.coordinator.loading = false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var onChange: (Data) -> Void
        var lastLoaded = Data()
        var loading = false
        private var pending: Task<Void, Never>?

        init(onChange: @escaping (Data) -> Void) { self.onChange = onChange }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !loading else { return }
            let data = canvasView.drawing.dataRepresentation()
            lastLoaded = data
            // Save a moment after the pen lifts, not on every point.
            pending?.cancel()
            pending = Task { @MainActor [onChange] in
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                onChange(data)
            }
        }
    }
}
#endif
