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

// MARK: - First-week review

/// One page's lines, read and guessed, waiting for her to check them before they are filed.
struct ReviewBatch: Identifiable {
    let id = UUID()
    let page: Page
    let lines: [LineToFile]
}

/// The first-week review (prototype `parse-review`): every line Mira read, with a tick and her
/// guess as chips (Task, Event, Note, Habit, Inbox). File N files the ticked ones as set;
/// Send all to Inbox leaves every line for later. Nothing is filed until one is pressed.
struct ParseReviewSheet: View {
    let batch: ReviewBatch
    let file: ([LineToFile]) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(MiraSession.self) private var session
    @State private var rows: [Row] = []

    struct Row: Identifiable {
        let id = UUID()
        var line: LineToFile
        var include = true
        var choice: Choice
    }

    enum Choice: String, CaseIterable {
        case task = "Task", event = "Event", note = "Note", habit = "Habit", inbox = "Inbox"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Check what Mira read").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                Text("For your first week, nothing is filed until you say so.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach($rows) { $row in rowView($row) }
                }
            }
            .frame(minHeight: 260, maxHeight: 460)
            HStack(spacing: 10) {
                let n = rows.filter(\.include).count
                Button(n == 1 ? "File 1" : "File \(n)") { finish(allToInbox: false) }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    .disabled(n == 0)
                Button("Send all to Inbox") { finish(allToInbox: true) }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                Spacer()
            }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear {
            guard rows.isEmpty else { return }
            rows = batch.lines.map { l in
                let c: Choice
                if l.legibility < Legibility.threshold || l.parsed.confidence < 0.7 { c = .inbox }
                else {
                    switch l.parsed.kind {
                    case .event: c = .event
                    case .note: c = .note
                    case .habit, .mood: c = .habit
                    case .task: c = .task
                    }
                }
                return Row(line: l, choice: c)
            }
        }
    }

    private func rowView(_ row: Binding<Row>) -> some View {
        let r = row.wrappedValue
        let today = session.today
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Check(isDone: r.include, size: 22, label: r.line.parsed.source) { row.wrappedValue.include.toggle() }
                Text(r.line.parsed.source).font(MiraTheme.Fonts.hand(21)).foregroundStyle(Color.miraNavy)
                    .opacity(r.include ? 1 : 0.45)
                Spacer(minLength: 0)
            }
            if r.include {
                FlowLayout(spacing: 6) {
                    ForEach(Choice.allCases, id: \.self) { c in
                        ChipButton(c.rawValue, isOn: r.choice == c) { row.wrappedValue.choice = c }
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

    private func finish(allToInbox: Bool) {
        let lines: [LineToFile] = rows.compactMap { r in
            guard allToInbox || r.include else { return nil }
            var l = r.line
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
