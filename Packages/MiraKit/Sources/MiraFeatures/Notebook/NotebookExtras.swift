import SwiftUI
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers
import MiraCore
import MiraModel
import MiraParse
import MiraDomain
import MiraDesign
#if canImport(PencilKit)
import PencilKit
#endif
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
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
    @State private var rows: [ReviewLine] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Here's what I found").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                // How many, so a line below the fold is never a surprise (recheck N4).
                Text(rows.count > 3 ? "\(rows.count) lines. Edit as you please, then add them to Mira." : "Edit as you please, then add it to Mira.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            SheetRows(besides: 270, most: 520) {
                ReviewRows(rows: $rows) { text in batch.context.map { session.queries.asLearned(RuleParser.parse(text, context: $0)) } }
            }
            FlowRow(spacing: 10) {
                let n = rows.filter(\.isGoing).count
                Button("Add to Mira") { Typing.commit { finish(allToInbox: false) } }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    .disabled(n == 0)
                Button("Send all to Inbox") { Typing.commit { finish(allToInbox: true) } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                if n > 0 && n < rows.count {
                    Text("\(n) of \(rows.count)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint)
                        .lineLimit(1).frame(minHeight: 34)
                }
            }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .onAppear {
            guard rows.isEmpty else { return }
            rows = ReviewLine.markingRepeats(batch.lines.map { line in
                var line = line
                line.parsed = session.queries.asLearned(line.parsed)
                // An event with no day starts on the page's day (build 14, 5.33).
                return ReviewLine(line, pageDay: batch.page.day ?? session.today)
            })
        }
    }

    private func finish(allToInbox: Bool) {
        file(rows.compactMap { $0.resolved(allToInbox: allToInbox) })
        dismiss()
    }
}

// MARK: - Export as PDF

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
/// the typed font (or her hand), and her ink where she wrote it, on the same rows. Drawn with
/// SwiftUI into a Core Graphics PDF, so it is the same on iPhone, iPad and Mac (Mac review 13).
enum PagePDF {
    static func title(_ page: Page) -> String {
        page.day.map { "Mira page, \(Labels.shortMonthName($0.month)) \($0.day), \($0.year)" } ?? "Mira page"
    }

    @MainActor
    static func make(_ page: Page, typedFont: String?) -> URL? {
        let day = page.day.map { "\($0.iso)" } ?? "page"
        let url = FileManager.default.temporaryDirectory.appending(path: "Mira page \(day).pdf")
        let lh: CGFloat = NotebookView.Layout.inkLineHeight
        let top: CGFloat = NotebookView.Layout.top
        var ink: Image?
        var inkRect = CGRect.zero
        var writing = TextBoxes.Ink()
        #if canImport(PencilKit)
        if let data = page.drawing, let d = try? PKDrawing(data: data), !d.strokes.isEmpty {
            inkRect = d.bounds.insetBy(dx: -4, dy: -4)
            ink = inkImage(d, rect: inkRect)
            writing = TextBoxes.Ink(PageInk.writing(d), lineHeight: Double(lh), top: Double(top))
        }
        #endif
        let lines = page.textLines
        let width = max(820, inkRect.maxX + 40)
        // At least this tall; typed lines that sit under the ink, or wrap, make it taller.
        let height = max(1060, inkRect.maxY + lh + 34)
        let sheet = PagePDFSheet(page: page, lines: lines, typedFont: typedFont, ink: ink, inkRect: inkRect, writing: writing,
                                 width: width, minHeight: height, minRows: Int(((height - top - 34) / lh).rounded(.down)))
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: sheet)
        var written = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            written = true
        }
        return written ? url : nil
    }

    #if canImport(PencilKit)
    /// Her ink as it looks in light mode, at twice the size for print.
    @MainActor
    private static func inkImage(_ d: PKDrawing, rect: CGRect) -> Image? {
        #if os(iOS)
        var out: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent { out = d.image(from: rect, scale: 2) }
        return out.map { Image(uiImage: $0) }
        #elseif os(macOS)
        var out: NSImage?
        if let light = NSAppearance(named: .aqua) {
            light.performAsCurrentDrawingAppearance { out = d.image(from: rect, scale: 2) }
        } else {
            out = d.image(from: rect, scale: 2)
        }
        return out.map { Image(nsImage: $0) }
        #else
        return nil
        #endif
    }
    #endif

    /// The typed font she picked (the Text tool's Sans, Serif or Hand), as on the page.
    static func font(_ id: String?) -> Font {
        switch id {
        case "serif": return .custom("Fraunces", size: 17.5)
        case "hand": return .custom("Caveat", size: 28)
        default: return .custom("Inter", size: 17.5)
        }
    }
}

/// What the PDF draws: the paper, Mira's margin rule, the heading, the typed lines and the ink.
private struct PagePDFSheet: View {
    let page: Page
    let lines: [Page.TextLine]
    let typedFont: String?
    let ink: Image?
    let inkRect: CGRect
    let writing: TextBoxes.Ink
    let width: CGFloat
    let minHeight: CGFloat
    let minRows: Int

    private let lh = NotebookView.Layout.inkLineHeight
    private let gutter = NotebookView.Layout.inkGutter
    private let top = NotebookView.Layout.top

    var body: some View {
        ZStack(alignment: .topLeading) {
            // The heading in amber and the typed lines, clear of the ink as on the page.
            let places = page.textLineRows
            TypedRows(step: lh, leading: gutter, trailing: Self.margin, ink: writing, minRows: minRows, spare: 1) {
                row(Text(page.heading ?? "").font(.custom("Caveat", size: 36)).foregroundStyle(MiraTheme.accentInk))
                    .typedPart(.heading(words: page.heading != nil))
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    row(Text(line.text).font(line.inHand ? .custom("Caveat", size: 31) : PagePDF.font(typedFont))
                        .foregroundStyle(Color.miraNavy))
                        .typedPart(.line(minRow: places.indices.contains(i) ? places[i] : 0))
                }
            }
            .padding(.top, top)
            .padding(.bottom, 34)
            if let ink {
                ink.resizable().frame(width: inkRect.width, height: inkRect.height)
                    .offset(x: inkRect.minX, y: inkRect.minY)
            }
        }
        .frame(width: width, alignment: .topLeading)
        .frame(minHeight: minHeight, alignment: .topLeading)
        .background(alignment: .topLeading) {
            // Mira's margin rule.
            MiraTheme.margin.frame(width: 1.5).frame(maxHeight: .infinity).offset(x: width - Self.margin)
        }
        .background { paper }
        .background(MiraTheme.cardWarm)
        .fixedSize(horizontal: false, vertical: true)
    }

    private static let margin: CGFloat = 250

    /// A line sitting on its row, 7 points above the rule, as on the page.
    private func row(_ text: Text) -> some View {
        text.fixedSize(horizontal: false, vertical: true)
            .typedWords()
            .padding(.leading, gutter + 4)
            .padding(.trailing, Self.margin + 14)
            .padding(.bottom, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private var paper: some View {
        Canvas { cg, size in
            let step = lh / 2
            switch page.paperID {
            case "lined":
                var y = top + lh
                while y < size.height - 34 {
                    cg.fill(Path(CGRect(x: 0, y: y - 1, width: size.width, height: 1)), with: .color(MiraTheme.Notebook.rule)); y += lh
                }
            case "dotted":
                var y: CGFloat = 10
                while y < size.height {
                    var x = step / 2
                    while x < size.width {
                        cg.fill(Path(ellipseIn: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)), with: .color(MiraTheme.Notebook.dot)); x += step
                    }
                    y += step
                }
            case "grid":
                var y: CGFloat = 10
                while y < size.height { cg.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(MiraTheme.Notebook.grid)); y += step }
                var x: CGFloat = 0
                while x < size.width { cg.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(MiraTheme.Notebook.grid)); x += step }
            default: break
            }
        }
    }
}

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
        pan.allowedTouchTypes = InkCanvas.fingerInk || FingerWriting.isOn() ? [NSNumber(value: UITouch.TouchType.direct.rawValue), NSNumber(value: UITouch.TouchType.pencil.rawValue)]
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
