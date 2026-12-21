import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign
#if canImport(PencilKit)
import PencilKit
#endif

// MARK: - Parse, one way in

/// Reads a page and files it. The reading itself (what's new, joining lines, rules then the model)
/// is `PageReader` in the domain; this adds the ink reader and the session.
@MainActor
enum PageParser {
    /// Every page's ink is written on 54-point lines (iPad and Mac, in either orientation).
    static let inkLineHeight: Double = 54

    /// `typedTops` is where each typed line starts on the page on show, in the ink's points, so
    /// typed lines and ink are read in the order they come down the page.
    static func read(_ page: Page, day: LocalDay, session: MiraSession, typedTops: [Double]? = nil) async -> [LineToFile] {
        // Her Claude key when it's on (Settings › AI), else the on-device model, else the rules.
        await PageReader.read(page, day: day, queries: session.queries, ink: inkReader, lineHeight: inkLineHeight,
                              typedTops: typedTops ?? PageInk.typedTops(page),
                              pipeline: ParsePipeline(refiner: session.refiner), cloud: session.cloud)
    }

    /// Reads and files straight away, with one Undo for the lot (the welcome's first page).
    static func parse(_ page: Page, day: LocalDay, session: MiraSession) async -> (FileSummary, Undo) {
        let lines = await read(page, day: day, session: session)
        return session.commands.file(lines, on: page, gate: ParsePipeline().gate)
    }

    static func parseContext(day: LocalDay, session: MiraSession) -> ParseContext {
        PageReader.parseContext(day: day, queries: session.queries)
    }

    static var inkReader: (any InkLineReader)? {
        #if canImport(PencilKit) && os(iOS)
        PencilInkReader()
        #else
        nil
        #endif
    }
}

extension MiraSession {
    /// Parse from anywhere (the Notebook's bar, a Library tile): reads the page and hands back
    /// what Mira found for her to check. With nothing new, the page counts as read and says so.
    func readForReview(_ page: Page, typedTops: [Double]? = nil) async -> ReviewBatch? {
        let day = page.day ?? today
        let lines = await PageParser.read(page, day: day, session: self, typedTops: typedTops)
        guard !lines.isEmpty else {
            _ = commands.markRead(page)
            changed()
            toasts.show(message: "Nothing new to read on this page")
            return nil
        }
        return ReviewBatch(page: page, lines: lines, context: PageParser.parseContext(day: day, session: self))
    }
}

// MARK: - Reading ink

#if canImport(PencilKit) && os(iOS)
/// The notebook's ink reader for `PageReader`.
struct PencilInkReader: InkLineReader {
    func lines(in drawing: Data, customWords: [String]) async -> [ReadLine] {
        guard let d = try? PKDrawing(data: drawing), !d.strokes.isEmpty else { return [] }
        return await InkReader.lines(in: d, customWords: customWords).map {
            ReadLine(text: $0.text, bounds: $0.bounds, legibility: $0.legibility)
        }
    }
}

/// Turns ink into lines of text. Each written line is cut out on its own and drawn on solid white
/// at a size Vision reads well, so one messy line can't spoil its neighbours. Runs off the main
/// thread: drawings and images are values, and nothing here touches the store.
enum InkReader {
    /// Ink between two ruled lines, measured in page points.
    struct Row: Sendable {
        var rect: CGRect
        var strokes: [PKStroke]
    }

    /// Measured with the ink bench (-MiraInkBench, 45 written lines, neat to small and messy):
    /// rows about 130 px tall, choosing among Vision's top five guesses the one with the most
    /// planner and personal words, read 37 of 45 lines exactly; the old whole-page reading, 24.
    struct Tuning: Sendable {
        var rowHeightPx: CGFloat = 130
        var pad: CGFloat = 16
        var options = TextRecognizer.ReadOptions(candidates: 5)
    }

    @concurrent
    static func lines(in drawing: PKDrawing, customWords: [String], tuning: Tuning = Tuning()) async -> [(text: String, bounds: LineBounds?, legibility: Double)] {
        var out: [(String, LineBounds?, Double)] = []
        for row in rows(of: drawing) {
            let pad = tuning.pad
            let rect = row.rect.insetBy(dx: -pad, dy: -pad)
            // Scale so the written line is about this many pixels tall, where Vision reads handwriting best.
            let scale = min(5, max(1, tuning.rowHeightPx / max(row.rect.height, 1)))
            guard let cg = render(PKDrawing(strokes: row.strokes), in: rect, scale: scale),
                  let read = try? await TextRecognizer.lines(in: cg, customWords: customWords, options: tuning.options) else { continue }
            for r in read where !r.text.trimmingCharacters(in: .whitespaces).isEmpty {
                // Back into page points.
                let b = LineBounds(x: rect.minX + r.bounds.x / scale, y: rect.minY + r.bounds.y / scale,
                                   width: r.bounds.width / scale, height: r.bounds.height / scale)
                out.append((r.text, b, r.confidence))
            }
        }
        return out
    }

    /// Groups strokes into written lines by how much they overlap up and down. Small marks
    /// (dots, crossbars, apostrophes) join the line they sit nearest.
    static func rows(of drawing: PKDrawing) -> [Row] {
        // Highlighter is colour behind words, not writing: leave it out of the reading.
        let strokes = drawing.strokes
            .filter { $0.ink.inkType != .marker }
            .sorted { $0.renderBounds.midY < $1.renderBounds.midY }
        var rows: [Row] = []
        for stroke in strokes {
            let b = stroke.renderBounds
            if let i = rows.firstIndex(where: { row in
                let overlap = min(row.rect.maxY, b.maxY) - max(row.rect.minY, b.minY)
                return overlap > min(b.height, row.rect.height) * 0.4 || (b.height < 12 && abs(row.rect.midY - b.midY) < 30)
            }) {
                rows[i].rect = rows[i].rect.union(b)
                rows[i].strokes.append(stroke)
            } else {
                rows.append(Row(rect: b, strokes: [stroke]))
            }
        }
        return rows.sorted { $0.rect.minY < $1.rect.minY }
    }

    /// The ink on solid white, drawn as in light mode, so no part of it is transparent.
    static func render(_ drawing: PKDrawing, in rect: CGRect, scale: CGFloat) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        var ink = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            ink = drawing.image(from: rect, scale: scale)
        }
        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: rect.size))
            ink.draw(in: CGRect(origin: .zero, size: rect.size))
        }
        return image.cgImage
    }
}
#endif

// MARK: - Ink on every device

/// Each stroke's bounds and a picture of a page's ink, cached by page and save, so the page's
/// body never decodes the drawing again on a redraw.
@MainActor
enum PageInk {
    private static var bounds: [UUID: (Date, [LineBounds])] = [:]

    static func strokeBounds(_ page: Page?) -> [LineBounds] {
        guard let page, let data = page.drawing, !data.isEmpty else { return [] }
        if let c = bounds[page.id], c.0 == page.updatedAt { return c.1 }
        let out = strokeBounds(data)
        bounds[page.id] = (page.updatedAt, out)
        return out
    }

    /// The bounds of each stroke in a drawing, on every platform PencilKit runs on.
    static func strokeBounds(_ data: Data?) -> [LineBounds] {
        guard let data, !data.isEmpty else { return [] }
        #if canImport(PencilKit)
        return ((try? PKDrawing(data: data))?.strokes ?? []).map { s in
            let r = s.renderBounds
            return LineBounds(x: r.minX, y: r.minY, width: r.width, height: r.height)
        }
        #else
        return []
        #endif
    }

    #if canImport(PencilKit)
    private static var pictures: [UUID: (Date, Image, CGRect)] = [:]

    /// The page's ink as a picture, drawn as in light mode (the page is a lit sheet), with the
    /// rectangle it covers in page points. For iPhone and Mac, where there's no canvas.
    static func picture(_ page: Page) -> (image: Image, rect: CGRect)? {
        guard let data = page.drawing, !data.isEmpty else { return nil }
        if let c = pictures[page.id], c.0 == page.updatedAt { return (c.1, c.2) }
        guard let d = try? PKDrawing(data: data), !d.strokes.isEmpty else { return nil }
        let rect = d.bounds.insetBy(dx: -4, dy: -4)
        #if os(iOS)
        var ui = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent { ui = d.image(from: rect, scale: 2) }
        let image = Image(uiImage: ui)
        #elseif os(macOS)
        var ns = NSImage()
        (NSAppearance(named: .aqua) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance { ns = d.image(from: rect, scale: 2) }
        let image = Image(nsImage: ns)
        #endif
        pictures[page.id] = (page.updatedAt, image, rect)
        return (image, rect)
    }
    #endif
}
