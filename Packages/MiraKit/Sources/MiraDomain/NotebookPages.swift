import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

// MARK: - Paper

extension Page {
    /// The page's paper in one spelling: "lined", "dotted", "grid" or "blank". Older pages
    /// (and the model's default) say "dot", which reads as "dotted" here.
    public var paperID: String { Self.paperID(paper) }

    public static func paperID(_ raw: String) -> String {
        switch raw {
        case "dot", "dotted": return "dotted"
        case "plain", "blank": return "blank"
        case "grid": return "grid"
        default: return "lined"
        }
    }
}

extension Commands {
    /// Changes one page's paper, with an Undo.
    public func setPaper(_ paper: String, on page: Page) -> Undo {
        let before = page.paper
        page.paper = Page.paperID(paper)
        try? context.save()
        return Undo("Paper changed") { [self] in
            page.paper = before
            try? self.context.save()
        }
    }
}

extension Queries {
    /// Everyone she knows, by name.
    public func people() -> [Person] {
        (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil },
                                                    sortBy: [SortDescriptor(\.name)]))) ?? []
    }
}

// MARK: - Which lines are filed already

/// The lines a page has filed already, to leave out of the next Parse.
///
/// Typed lines are matched by which line they are: the second typed "call mom" is its own line,
/// filed once, even when the first is filed already. A typed line and a handwritten one with the
/// same words are different lines too. Handwritten lines are matched by where they sit.
public struct FiledLines {
    private var typed: [String: Int] = [:]
    private var typedKeys: [String] = []
    private var ink: [LineBounds] = []

    public init(_ page: Page) {
        for line in page.shownLines {
            if let b = line.bounds { ink.append(b) } else { typed[Self.key(line.text), default: 0] += 1 }
        }
        typedKeys = page.textLines.map { Self.key($0.text) }
    }

    public static func key(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// True when the page has filed this line already. A typed line given without its place on
    /// the page uses up one filed line with the same words, so repeats are counted.
    public mutating func claim(_ line: LineToFile, on page: Page) -> Bool {
        isFiled(text: line.parsed.source, bounds: line.bounds, typedIndex: line.typedIndex)
    }

    public mutating func isFiled(text: String, bounds: LineBounds?, typedIndex: Int?) -> Bool {
        if let b = bounds { return ink.contains { Self.sameSpot($0, b) } }
        if let i = typedIndex, typedKeys.indices.contains(i) {
            let key = typedKeys[i]
            let nth = typedKeys[..<i].filter { $0 == key }.count
            return nth < typed[key, default: 0]
        }
        let key = Self.key(text)
        guard let n = typed[key], n > 0 else { return false }
        typed[key] = n - 1
        return true
    }

    /// Ink read where a filed line was read: mostly the same band, centred inside it.
    static func sameSpot(_ f: LineBounds, _ b: LineBounds) -> Bool {
        let overlap = min(f.y + f.height, b.y + b.height) - max(f.y, b.y)
        return overlap > min(f.height, b.height) * 0.6 && b.x + b.width / 2 > f.x && b.x + b.width / 2 < f.x + f.width
    }
}

// MARK: - Reading a page

/// One line read off a page, before Mira's guess: typed, or handwritten with where it sits.
public struct ReadLine: Sendable, Equatable {
    public var text: String
    public var bounds: LineBounds?
    public var legibility: Double
    public var typedIndex: Int?

    public init(text: String, bounds: LineBounds? = nil, legibility: Double = 1, typedIndex: Int? = nil) {
        self.text = text
        self.bounds = bounds
        self.legibility = legibility
        self.typedIndex = typedIndex
    }
}

/// Turns a page's ink into lines of text. The notebook gives one (PencilKit and Vision); tests and
/// devices with no ink reading give none.
@MainActor
public protocol InkLineReader {
    func lines(in drawing: Data, customWords: [String]) async -> [ReadLine]
}

/// Reads a page for Parse: its typed lines and ink, minus what's filed already, joined into
/// thoughts, with Mira's guess for each. Nothing is filed here; that waits for her review.
@MainActor
public enum PageReader {
    /// The page's lines that Parse should offer, in order.
    public static func unread(_ lines: [ReadLine], on page: Page) -> [ReadLine] {
        var filed = FiledLines(page)
        return lines.filter { !filed.isFiled(text: $0.text, bounds: $0.bounds, typedIndex: $0.typedIndex) }
    }

    /// The typed lines on a page, each with its place.
    public static func typedLines(_ page: Page) -> [ReadLine] {
        page.textLines.enumerated().map { ReadLine(text: $1.text, typedIndex: $0) }
    }

    public static func read(_ page: Page, day: LocalDay, queries: Queries, ink: (any InkLineReader)?,
                            lineHeight: Double, typedTops: [Double] = [], pipeline: ParsePipeline = ParsePipeline(),
                            cloud: (any CloudHelper)? = nil) async -> [LineToFile] {
        var lines = typedLines(page)
        if let ink, let data = page.drawing, !data.isEmpty {
            lines += await ink.lines(in: data, customWords: customWords(queries))
        }
        lines = inPageOrder(lines, typedTops: typedTops)
        // Lines already filed from this page are left out before reading on, so Parse only spends
        // time (and the on-device model) on what's new.
        lines = unread(lines, on: page)
        // One thought written over two lines is one item: put the lines back together by meaning.
        lines = await grouped(lines, lineHeight: lineHeight, cloud: cloud)

        let context = parseContext(day: day, queries: queries)
        // Rules first; the lines they're unsure of go to the on-device model all at once, each
        // time-boxed, so a page reads in seconds whatever its length.
        var parsed = lines.map { RuleParser.parse($0.text, context: context) }
        if pipeline.refiner.isAvailable {
            let refiner = pipeline.refiner
            await withTaskGroup(of: (Int, ParsedLine).self) { group in
                for (i, p) in parsed.enumerated() where p.needsModel {
                    group.addTask { (i, await refined(p, by: refiner, context: context, timeBox: pipeline.timeBox)) }
                }
                for await (i, p) in group { parsed[i] = p }
            }
            // The date a line implies but the rules missed.
            parsed = await pipeline.fillDates(parsed, context: context, timeBox: pipeline.timeBox)
        }
        return zip(lines, parsed).map { line, p in
            LineToFile(parsed: p, bounds: line.bounds, legibility: line.legibility, typedIndex: line.typedIndex)
        }
    }

    /// Typed lines and ink as they come down the page. `typedTops` is where each typed line starts,
    /// in the ink's own points; without it typed lines come first, as they were given.
    public static func inPageOrder(_ lines: [ReadLine], typedTops: [Double]) -> [ReadLine] {
        guard !typedTops.isEmpty else { return lines }
        func place(_ l: ReadLine) -> Double {
            if let b = l.bounds { return b.y + b.height / 2 }
            guard let i = l.typedIndex, typedTops.indices.contains(i) else { return -.infinity }
            return typedTops[i]
        }
        return lines.enumerated().sorted { a, b in
            let (x, y) = (place(a.element), place(b.element))
            return x == y ? a.offset < b.offset : x < y
        }.map(\.element)
    }

    static func grouped(_ lines: [ReadLine], lineHeight: Double, cloud: (any CloudHelper)? = nil) async -> [ReadLine] {
        var judge: (@Sendable (String, String) async -> Bool)?
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *), OnDeviceJoinJudge.isAvailable {
            judge = { a, b in
                // Time-boxed like the refiner: no answer in 3 seconds means they stay apart.
                await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                    let once = ResumeOnce(done)
                    Task { once.resume(await OnDeviceJoinJudge.sameThought(a, b)) }
                    Task { try? await Task.sleep(for: .seconds(3)); once.resume(false) }
                }
            }
        }
        #endif
        // Her Claude key when it's on; any problem asks the device instead.
        if let cloud {
            let device = judge
            judge = { a, b in
                let answer: Bool? = await withCheckedContinuation { (done: CheckedContinuation<Bool?, Never>) in
                    let once = ResumeOnce(done)
                    Task { once.resume(await cloud.sameThought(a, b)) }
                    Task { try? await Task.sleep(for: .seconds(20)); once.resume(nil) }
                }
                if let answer { return answer }
                return await device?(a, b) ?? false
            }
        }
        // Typed lines are never joined (the grouper only joins lines with a place on the page),
        // so each keeps its own place.
        let out = await LineGrouper.group(lines.map { LineGrouper.Line(text: $0.text, bounds: $0.bounds, legibility: $0.legibility) },
                                          lineHeight: lineHeight, judge: judge)
        var typed = lines.filter { $0.bounds == nil }.makeIterator()
        return out.map { g in
            if g.bounds == nil, let t = typed.next() { return ReadLine(text: g.text, legibility: g.legibility, typedIndex: t.typedIndex) }
            return ReadLine(text: g.text, bounds: g.bounds, legibility: g.legibility)
        }
    }

    /// The user's own names, projects and habits, so handwriting reads as their words.
    public static func customWords(_ queries: Queries) -> [String] {
        queries.people().map(\.name) + queries.projects().map(\.title) + queries.habits().map(\.title)
    }

    public static func parseContext(day: LocalDay, queries: Queries) -> ParseContext {
        ParseContext(pageDay: day, people: queries.people().map(\.name), projects: queries.projects().map(\.title),
                     habits: queries.habits().map(\.title))
    }

    /// The model's reading of one line, or the rules' own if it takes longer than a few seconds,
    /// so Parse never hangs on a slow model (an unsure rules guess goes to Inbox, as always).
    private static func refined(_ line: ParsedLine, by refiner: any LineRefiner, context: ParseContext,
                                timeBox: Duration = .seconds(3)) async -> ParsedLine {
        // Not a task group: a group waits for every child, and the model doesn't stop when cancelled.
        await withCheckedContinuation { (done: CheckedContinuation<ParsedLine, Never>) in
            let once = ResumeOnce(done)
            Task { once.resume(await refiner.refine(line, context: context)) }
            Task { try? await Task.sleep(for: timeBox); once.resume(line) }
        }
    }
}

/// Resumes a continuation with whichever answer comes first, and ignores the rest.
public final class ResumeOnce<T: Sendable>: @unchecked Sendable {
    private var continuation: CheckedContinuation<T, Never>?
    private let lock = NSLock()
    public init(_ c: CheckedContinuation<T, Never>) { continuation = c }
    public func resume(_ value: T) {
        lock.lock()
        let c = continuation
        continuation = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}
