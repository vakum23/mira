import SwiftUI
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers
import MiraCore
import MiraModel
import MiraParse
import MiraDomain
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

// MARK: - Check before adding

/// One page's lines, read and guessed, waiting for her to check them before they are filed.
struct ReviewBatch: Identifiable {
    let id = UUID()
    let page: Page
    let lines: [LineToFile]
    var context: ParseContext? = nil
}

/// Everything Mira read on the page, before anything is added (prototype `parse-review`, with
/// her words: "Here's what I found, edit as you please"). Each item can be untucked, reworded
/// (Mira reads the new words again for the day and time), set as Task, Event, Note or Inbox
/// (Habit too, when Mira read one), and given a day and a project. Add to Mira files the ticked
/// ones; Send all to Inbox leaves them for later.
struct ParseReviewSheet: View {
    let batch: ReviewBatch
    let file: ([LineToFile]) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(MiraSession.self) private var session
    @State private var rows: [Row] = []

    struct Row: Identifiable {
        let id = UUID()
        var line: LineToFile
        var text: String
        var include = true
        var choice: Choice
        var choiceSet = false
        /// She picked a day (nil there is Anytime) or a project here; her pick wins over the words.
        var day: LocalDay??
        var project: String??
    }

    enum Choice: String, CaseIterable {
        case task = "Task", event = "Event", note = "Note", habit = "Habit", inbox = "Inbox"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Here's what I found").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                Text("Edit as you please, then add it to Mira.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach($rows) { $row in rowView($row) }
                }
            }
            .frame(minHeight: 260, maxHeight: 520)
            HStack(spacing: 10) {
                let n = rows.filter { $0.include && !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }.count
                Button("Add to Mira") { finish(allToInbox: false) }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    .disabled(n == 0)
                Button("Send all to Inbox") { finish(allToInbox: true) }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                Spacer()
                if n > 0 && n < rows.count {
                    Text("\(n) of \(rows.count)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint)
                }
            }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear {
            guard rows.isEmpty else { return }
            rows = batch.lines.map { l in Row(line: l, text: l.parsed.source, choice: Self.guess(l)) }
        }
    }

    static func guess(_ l: LineToFile) -> Choice {
        if l.legibility < Legibility.threshold || l.parsed.confidence < 0.7 { return .inbox }
        switch l.parsed.kind {
        case .event: return .event
        case .note: return .note
        case .habit, .mood: return .habit
        case .task: return .task
        }
    }

    /// The choices for a line: the line pop-over's four, and Habit only when Mira read a habit
    /// or a mood (for anything else it would make nothing).
    static func choices(_ l: LineToFile) -> [Choice] {
        l.parsed.kind == .habit || l.parsed.kind == .mood ? Choice.allCases : [.task, .event, .note, .inbox]
    }

    private func rowView(_ row: Binding<Row>) -> some View {
        let r = row.wrappedValue
        let projects = session.queries.projects().filter { $0.status != .done }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                Check(isDone: r.include, size: 22, label: r.text) { row.wrappedValue.include.toggle() }
                TextField("", text: row.text, axis: .vertical)
                    .font(MiraTheme.Fonts.hand(21)).foregroundStyle(Color.miraNavy)
                    .lineLimit(1...4)
                    .submitLabel(.done)
                    .onChange(of: r.text) { _, new in reread(row, new) }
                    .opacity(r.include ? 1 : 0.45)
                    .accessibilityLabel("What Mira read")
            }
            if r.include {
                FlowLayout(spacing: 6) {
                    ForEach(Self.choices(r.line), id: \.self) { c in
                        ChipButton(c.rawValue, isOn: r.choice == c) {
                            row.wrappedValue.choice = c
                            row.wrappedValue.choiceSet = true
                        }
                    }
                }
                .padding(.leading, 32)
                if r.choice == .task || r.choice == .event {
                    // When: the shared day picker, with Anytime as no day (the dates rule).
                    labelled("When") {
                        DayPicker(day: Binding(get: { Self.day(r) }, set: { row.wrappedValue.day = .some($0) }),
                                  today: session.today, noneLabel: "Anytime", weekStart: session.weekStart)
                    }
                }
                if !projects.isEmpty && r.choice != .inbox && r.choice != .habit {
                    labelled("Project") {
                        MiraDropdown("Pick a project", options: projects.map { .init(id: $0.title, label: $0.title) },
                                     selection: Binding(get: { Self.project(r) }, set: { row.wrappedValue.project = .some($0) }),
                                     noneLabel: "No project")
                            .frame(minWidth: 160, alignment: .leading)
                    }
                }
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .animation(MiraTheme.Motion.ease, value: r.include)
    }

    private func labelled<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(label.uppercased())
                .font(MiraTheme.Fonts.inter(10.5).weight(.bold))
                .tracking(1.4).foregroundStyle(MiraTheme.faint)
                .frame(width: 58, alignment: .leading)
            content()
        }
        .padding(.leading, 32)
    }

    /// The row's day: hers if she picked one, else what Mira read (nil is Anytime).
    static func day(_ r: Row) -> LocalDay? {
        if let picked = r.day { return picked }
        return r.line.parsed.isAnytime ? nil : r.line.parsed.day
    }

    static func project(_ r: Row) -> String? {
        if let picked = r.project { return picked }
        return r.line.parsed.project
    }

    /// Her words win: read them again for the day, time and project, and Mira's guess of what
    /// it is, unless she has already picked one.
    private func reread(_ row: Binding<Row>, _ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let context = batch.context, !t.isEmpty, t != row.wrappedValue.line.parsed.source else { return }
        var l = row.wrappedValue.line
        l.parsed = RuleParser.parse(t, context: context)
        // What she typed is legible, whatever the handwriting was.
        l.legibility = 1
        row.wrappedValue.line = l
        if !row.wrappedValue.choiceSet { row.wrappedValue.choice = Self.guess(l) == .inbox ? .task : Self.guess(l) }
    }

    private func finish(allToInbox: Bool) {
        let lines: [LineToFile] = rows.compactMap { r in
            let text = r.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (allToInbox || r.include), !text.isEmpty else { return nil }
            var l = r.line
            if l.parsed.source != text {
                if let context = batch.context { l.parsed = RuleParser.parse(text, context: context) }
                else { l.parsed.source = text; l.parsed.title = text }
                l.legibility = 1
            }
            let choice = allToInbox ? .inbox : r.choice
            switch choice {
            case .task: l.parsed.kind = .task
            case .event: l.parsed.kind = .event
            case .note: l.parsed.kind = .note
            case .habit: if l.parsed.kind != .mood { l.parsed.kind = .habit }
            case .inbox: break
            }
            Self.apply(r, to: &l.parsed)
            // Her say-so is the confidence: what she set is filed, Inbox waits there.
            l.parsed.confidence = choice == .inbox ? 0 : 1
            if choice != .inbox && l.legibility < Legibility.threshold { l.legibility = 1 }
            return l
        }
        file(lines)
        dismiss()
    }

    /// The day and project she picked in the review, over what Mira read.
    static func apply(_ r: Row, to p: inout ParsedLine) {
        if let picked = r.day {
            if let d = picked {
                if p.day != d { p.day = d; p.repeatRule = nil }
                p.isAnytime = false
            } else {
                p.day = nil
                p.startMinute = nil
                p.isAnytime = true
            }
        }
        if let picked = r.project { p.project = picked }
    }
}

// MARK: - Export as PDF

#if os(iOS)
/// The page as a PDF, made when it's shared (not each time the More sheet draws).
struct PagePDFExport: Transferable {
    let pageID: UUID
    let session: MiraSession

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { item in
            let url = await MainActor.run {
                item.session.queries.page(id: item.pageID).flatMap { PagePDF.make($0, typedFont: item.session.preferences.typedFont) }
            }
            guard let url else { throw CocoaError(.fileWriteUnknown) }
            return SentTransferredFile(url)
        }
    }
}

/// The page as a PDF that looks like the page: its paper, the heading in amber, typed lines in
/// the typed font (or her hand), and her ink where she wrote it, on the same rows.
enum PagePDF {
    static func title(_ page: Page) -> String {
        page.day.map { "Mira page, \(Labels.shortMonthName($0.month)) \($0.day), \($0.year)" } ?? "Mira page"
    }

    @MainActor
    static func make(_ page: Page, typedFont: String?) -> URL? {
        let day = page.day.map { "\($0.iso)" } ?? "page"
        let url = FileManager.default.temporaryDirectory.appending(path: "Mira page \(day).pdf")
        let lh: CGFloat = NotebookView.Layout.inkLineHeight
        let gutter: CGFloat = NotebookView.Layout.inkGutter
        let top: CGFloat = NotebookView.Layout.top
        let light = UITraitCollection(userInterfaceStyle: .light)
        func ui(_ c: Color) -> UIColor { UIColor(c).resolvedColor(with: light) }
        var ink: UIImage?
        var inkRect = CGRect.zero
        #if canImport(PencilKit)
        if let data = page.drawing, let d = try? PKDrawing(data: data), !d.strokes.isEmpty {
            inkRect = d.bounds.insetBy(dx: -4, dy: -4)
            light.performAsCurrent { ink = d.image(from: inkRect, scale: 2) }
        }
        #endif
        let lines = page.textLines
        let width = max(820, inkRect.maxX + 40)
        let rowsNeeded = max(CGFloat(lines.count + 2) * lh + top, inkRect.maxY + lh)
        let height = max(1060, rowsNeeded + 34)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: width, height: height))
        do {
            try renderer.writePDF(to: url) { ctx in
                ctx.beginPage()
                ui(MiraTheme.cardWarm).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
                drawPaper(page.paperID, in: ctx.cgContext, size: CGSize(width: width, height: height), lh: lh, top: top, color: ui)
                // Mira's margin rule.
                ui(MiraTheme.margin).setFill()
                ctx.fill(CGRect(x: width - 250, y: 0, width: 1.5, height: height))
                // The heading on the first row, in amber.
                if let head = page.heading {
                    draw(head, font: UIFont(name: "Caveat", size: 36), color: ui(MiraTheme.accentInk), rowBottom: top + lh, x: gutter)
                }
                for (i, line) in lines.enumerated() {
                    let font = line.inHand ? UIFont(name: "Caveat", size: 31) : uiFont(typedFont)
                    draw(line.text, font: font, color: UIColor(Color.miraNavy), rowBottom: top + lh * CGFloat(i + 2), x: gutter)
                }
                ink?.draw(in: inkRect)
            }
            return url
        } catch {
            return nil
        }
    }

    /// The typed font she picked (the Text tool's Sans, Serif or Hand), as on the page.
    private static func uiFont(_ id: String?) -> UIFont? {
        switch id {
        case "serif": return UIFont(name: "Fraunces", size: 17.5)
        case "hand": return UIFont(name: "Caveat", size: 28)
        default: return UIFont(name: "Inter", size: 17.5)
        }
    }

    private static func draw(_ text: String, font: UIFont?, color: UIColor, rowBottom: CGFloat, x: CGFloat) {
        let f = font ?? UIFont.systemFont(ofSize: 17)
        let s = text as NSString
        let size = s.size(withAttributes: [.font: f])
        s.draw(at: CGPoint(x: x + 4, y: rowBottom - 7 - size.height), withAttributes: [.font: f, .foregroundColor: color])
    }

    private static func drawPaper(_ paper: String, in cg: CGContext, size: CGSize, lh: CGFloat, top: CGFloat, color: (Color) -> UIColor) {
        let step = lh / 2
        switch paper {
        case "lined":
            cg.setFillColor(color(MiraTheme.Notebook.rule).cgColor)
            var y = top + lh
            while y < size.height - 34 { cg.fill(CGRect(x: 0, y: y - 1, width: size.width, height: 1)); y += lh }
        case "dotted":
            cg.setFillColor(color(MiraTheme.Notebook.dot).cgColor)
            var y: CGFloat = 10
            while y < size.height {
                var x = step / 2
                while x < size.width { cg.fillEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)); x += step }
                y += step
            }
        case "grid":
            cg.setFillColor(color(MiraTheme.Notebook.grid).cgColor)
            var y: CGFloat = 10
            while y < size.height { cg.fill(CGRect(x: 0, y: y, width: size.width, height: 1)); y += step }
            var x: CGFloat = 0
            while x < size.width { cg.fill(CGRect(x: x, y: 0, width: 1, height: size.height)); x += step }
        default: break
        }
    }
}

#endif

// MARK: - Lasso

#if canImport(PencilKit) && os(iOS)
/// Mira's lasso (prototype `nb-selmenu`): draw a loop round some ink with the Pencil, then Delete
/// or Done. A finger still scrolls the page. Delete takes the strokes off the page: Undo on the
/// bar puts them back, and so does the toast, on that page only.
struct LassoLayer: View {
    let canvas: PageCanvasView
    let page: Page?
    @Environment(MiraSession.self) private var session
    @State private var path: [CGPoint] = []
    @State private var selected: [Int] = []
    @State private var selectionBox: CGRect?

    var body: some View {
        ZStack(alignment: .topLeading) {
            PencilDrag(onChange: { p in
                if path.isEmpty { selected = []; selectionBox = nil }
                path.append(p)
            }, onEnd: select)
            if path.count > 1 {
                Path { p in p.addLines(path) }
                    .stroke(MiraTheme.accent, style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
                    .allowsHitTesting(false)
            }
            if let box = selectionBox {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(MiraTheme.accent, style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
                    .background(MiraTheme.accentSoft.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                    .frame(width: box.width, height: box.height)
                    .offset(x: box.minX, y: box.minY)
                    .allowsHitTesting(false)
                HStack(spacing: 8) {
                    Button(selected.count == 1 ? "Delete 1 stroke" : "Delete \(selected.count) strokes", role: .destructive, action: deleteSelected)
                        .buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                    Button("Done") { clear() }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
                .padding(6)
                .background(MiraTheme.card, in: Capsule())
                .miraCardShadow()
                .offset(x: box.minX, y: max(0, box.minY - 50))
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .animation(MiraTheme.Motion.pop, value: selectionBox)
    }

    private func select() {
        defer { path = [] }
        guard path.count > 2 else { return }
        let loop = Path { p in p.addLines(path); p.closeSubpath() }
        let strokes = canvas.drawing.strokes
        var hits: [Int] = []
        var box = CGRect.null
        for (i, s) in strokes.enumerated() {
            let pts = s.path.interpolatedPoints(by: .distance(8)).map { $0.location.applying(s.transform) }
            let inside = pts.filter { loop.contains($0) }.count
            if !pts.isEmpty && Double(inside) / Double(pts.count) > 0.5 {
                hits.append(i)
                box = box.union(s.renderBounds)
            }
        }
        selected = hits
        selectionBox = hits.isEmpty ? nil : box.insetBy(dx: -6, dy: -6)
    }

    private func deleteSelected() {
        let before = canvas.drawing
        let keep = canvas.drawing.strokes.enumerated().filter { !selected.contains($0.offset) }.map(\.element)
        let after = PKDrawing(strokes: keep)
        let n = selected.count
        let message = n == 1 ? "Deleted 1 stroke" : "Deleted \(n) strokes"
        // On the page's stack, like a pen stroke.
        InkHistory.set(after, on: canvas, name: message)
        clear()
        guard let page else { return }
        // The toast's Undo goes through the store, so it only ever changes this page.
        let canvas = self.canvas
        let commands = session.commands
        session.toasts.show(Undo(message) { [session] in
            canvas.flushPending()
            let data = before.dataRepresentation()
            commands.setDrawing(data, on: page, strokes: PageInk.strokeBounds(data), previous: PageInk.strokeBounds(page))
            session.changed()
        })
    }

    private func clear() {
        selected = []
        selectionBox = nil
        path = []
    }
}

/// A drag that only the Pencil makes (or a finger with -MiraFingerInk), so a finger scrolls the
/// page while the lasso is in hand, as it does with the pen.
private struct PencilDrag: UIViewRepresentable {
    let onChange: (CGPoint) -> Void
    let onEnd: () -> Void

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.panned(_:)))
        pan.allowedTouchTypes = InkCanvas.fingerInk ? [NSNumber(value: UITouch.TouchType.direct.rawValue), NSNumber(value: UITouch.TouchType.pencil.rawValue)]
                                                     : [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
        pan.maximumNumberOfTouches = 1
        v.addGestureRecognizer(pan)
        return v
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.onEnd = onEnd
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange, onEnd: onEnd) }

    final class Coordinator: NSObject {
        var onChange: (CGPoint) -> Void
        var onEnd: () -> Void
        init(onChange: @escaping (CGPoint) -> Void, onEnd: @escaping () -> Void) {
            self.onChange = onChange
            self.onEnd = onEnd
        }

        @objc func panned(_ g: UIPanGestureRecognizer) {
            switch g.state {
            case .began, .changed: onChange(g.location(in: g.view))
            case .ended, .cancelled, .failed: onEnd()
            default: break
            }
        }
    }
}
#endif
