import SwiftUI
import SwiftData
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
/// (Mira reads the new words again for the day and time) and set as Task, Event, Note, Habit or
/// Inbox. Add to Mira files the ticked ones; Send all to Inbox leaves them for later.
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

    private func rowView(_ row: Binding<Row>) -> some View {
        let r = row.wrappedValue
        let today = session.today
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
                    ForEach(Choice.allCases, id: \.self) { c in
                        ChipButton(c.rawValue, isOn: r.choice == c) {
                            row.wrappedValue.choice = c
                            row.wrappedValue.choiceSet = true
                        }
                    }
                    if let d = r.line.parsed.day {
                        Chip(Labels.day(d, today: today) + (r.line.parsed.startMinute.map { " · " + Labels.time(minute: $0) } ?? ""), kind: .suggested)
                    }
                    if let p = r.line.parsed.project { Chip(p, kind: .suggested) }
                }
                .padding(.leading, 32)
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .animation(MiraTheme.Motion.ease, value: r.include)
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
            // Her say-so is the confidence: what she set is filed, Inbox waits there.
            l.parsed.confidence = choice == .inbox ? 0 : 1
            if choice != .inbox && l.legibility < Legibility.threshold { l.legibility = 1 }
            return l
        }
        file(lines)
        dismiss()
    }
}

// MARK: - Export as PDF

#if os(iOS)
/// The page as a PDF: its paper, typed lines and ink, at the page's own size.
enum PagePDF {
    @MainActor
    static func make(_ page: Page) -> URL? {
        let day = page.day.map { "\($0.iso)" } ?? "page"
        let url = FileManager.default.temporaryDirectory.appending(path: "Mira page \(day).pdf")
        var ink: UIImage?
        var inkRect = CGRect.zero
        #if canImport(PencilKit)
        if let data = page.drawing, let d = try? PKDrawing(data: data), !d.strokes.isEmpty {
            inkRect = d.bounds.insetBy(dx: -12, dy: -12)
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent { ink = d.image(from: inkRect, scale: 2) }
        }
        #endif
        let width: CGFloat = 612
        let height = max(792, inkRect.maxY + 60)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: width, height: height))
        do {
            try renderer.writePDF(to: url) { ctx in
                ctx.beginPage()
                UIColor(red: 0xFB / 255, green: 0xF8 / 255, blue: 0xF2 / 255, alpha: 1).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
                let title = (page.day.map { "\(Labels.shortMonthName($0.month)) \($0.day), \($0.year)" } ?? "Page") as NSString
                title.draw(at: CGPoint(x: 40, y: 32), withAttributes: [.font: UIFont(name: "Fraunces-Italic", size: 22) ?? UIFont.italicSystemFont(ofSize: 22),
                                                                       .foregroundColor: UIColor(red: 0.16, green: 0.14, blue: 0.12, alpha: 1)])
                var y: CGFloat = 80
                for line in page.typedLines {
                    (line as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont(name: "Caveat", size: 20) ?? UIFont.systemFont(ofSize: 18),
                                                                                    .foregroundColor: UIColor(red: 0x2E / 255, green: 0x3A / 255, blue: 0x5A / 255, alpha: 1)])
                    y += 30
                }
                if let ink {
                    let scale = min(1, (width - 40) / max(inkRect.maxX, 1))
                    ink.draw(in: CGRect(x: inkRect.minX * scale + 20, y: max(y, inkRect.minY * scale), width: inkRect.width * scale, height: inkRect.height * scale))
                }
            }
            return url
        } catch {
            return nil
        }
    }
}
#endif

// MARK: - Lasso

#if canImport(PencilKit) && os(iOS)
/// Mira's lasso (prototype `nb-selmenu`): draw a loop round some ink, then Delete or Done.
/// Delete takes the strokes off the page with an Undo on the toast.
struct LassoLayer: View {
    let canvas: PKCanvasView
    @Environment(MiraSession.self) private var session
    @State private var path: [CGPoint] = []
    @State private var selected: [Int] = []
    @State private var selectionBox: CGRect?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .local)
                    .onChanged { v in
                        if path.isEmpty { selected = []; selectionBox = nil }
                        path.append(v.location)
                    }
                    .onEnded { _ in select() })
            if path.count > 1 {
                Path { p in p.addLines(path) }
                    .stroke(MiraTheme.accent, style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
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
        let n = selected.count
        canvas.drawing = PKDrawing(strokes: keep)
        clear()
        let canvas = self.canvas
        session.toasts.show(Undo(n == 1 ? "Deleted 1 stroke" : "Deleted \(n) strokes") { canvas.drawing = before })
    }

    private func clear() {
        selected = []
        selectionBox = nil
        path = []
    }
}
#endif
