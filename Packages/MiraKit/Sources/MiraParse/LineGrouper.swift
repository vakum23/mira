import Foundation
import MiraCore

/// Puts handwritten lines back together by meaning, the way a person reading the page would:
/// one thought written across two lines is one item. Uses the layout (indent, gaps, bullets) and
/// the words (a line that ends mid-phrase, a next line that starts lower case). When the layout
/// and words can't decide, an optional judge (the on-device model) is asked.
public enum LineGrouper {
    public struct Line: Sendable, Equatable {
        public var text: String
        public var bounds: LineBounds?
        public var legibility: Double
        public init(text: String, bounds: LineBounds?, legibility: Double = 1) {
            self.text = text; self.bounds = bounds; self.legibility = legibility
        }
    }

    public enum Verdict: Sendable, Equatable { case joins, separate, unsure }

    /// Whether `next` continues `previous`, from layout and words alone.
    public static func verdict(_ previous: Line, _ next: Line, lineHeight: Double) -> Verdict {
        guard let a = previous.bounds, let b = next.bounds else { return .separate }
        let p = previous.text.trimmingCharacters(in: .whitespaces)
        let n = next.text.trimmingCharacters(in: .whitespaces)
        guard !p.isEmpty, !n.isEmpty else { return .separate }
        // A blank line between them, or the next line starts with a bullet: a new thing.
        let gap = b.y - (a.y + a.height)
        if gap > lineHeight * 0.9 { return .separate }
        if startsWithMarker(n) { return .separate }
        // Written further left than the line above started: a new thing.
        if b.x < a.x - lineHeight * 0.6 { return .separate }
        let lastWord = p.split(separator: " ").last.map { $0.lowercased() } ?? ""
        let endsMid = connectors.contains(lastWord) || p.hasSuffix(",") || p.hasSuffix("&") || p.hasSuffix("+") || p.hasSuffix("-")
        let endsDone = p.hasSuffix(".") || p.hasSuffix("!") || p.hasSuffix("?") || p.hasSuffix(":")
        let firstWord = n.split(separator: " ").first.map(String.init) ?? ""
        let startsLower = firstWord.first.map { $0.isLowercase } ?? false
        let startsJoined = joinersAtStart.contains(firstWord.lowercased())
        // Indented under the line above (a hanging indent): it continues.
        let indented = b.x > a.x + lineHeight * 0.5
        if endsDone && !startsJoined { return .separate }
        if endsMid || startsJoined || indented { return .joins }
        // A capital start after a line that didn't end mid-phrase reads as a new item. Lower case
        // proves little in handwriting, where most lines start lower case: ask the judge.
        if !startsLower { return .separate }
        return .unsure
    }

    /// Groups lines. `judge` is asked only about pairs the layout and words can't settle, all
    /// at once; without one, unsure pairs stay separate (as before).
    public static func group(_ lines: [Line], lineHeight: Double,
                             judge: (@Sendable (String, String) async -> Bool)? = nil) async -> [Line] {
        guard lines.count > 1 else { return lines }
        var joins = (1..<lines.count).map { i -> Bool? in
            switch verdict(lines[i - 1], lines[i], lineHeight: lineHeight) {
            case .joins: return true
            case .separate: return false
            case .unsure: return nil
            }
        }
        if let judge {
            await withTaskGroup(of: (Int, Bool).self) { group in
                for (k, j) in joins.enumerated() where j == nil {
                    let a = lines[k].text, b = lines[k + 1].text
                    group.addTask { (k, await judge(a, b)) }
                }
                for await (k, v) in group { joins[k] = v }
            }
        }
        var out = [lines[0]]
        for i in 1..<lines.count {
            if joins[i - 1] == true {
                var last = out[out.count - 1]
                last.text = merge(last.text, lines[i].text)
                last.bounds = union(last.bounds, lines[i].bounds)
                last.legibility = min(last.legibility, lines[i].legibility)
                out[out.count - 1] = last
            } else {
                out.append(lines[i])
            }
        }
        return out
    }

    static func merge(_ a: String, _ b: String) -> String {
        let a = a.trimmingCharacters(in: .whitespaces), b = b.trimmingCharacters(in: .whitespaces)
        if a.hasSuffix("-") && !a.hasSuffix(" -") { return String(a.dropLast()) + b }
        return a + " " + b
    }

    static func union(_ a: LineBounds?, _ b: LineBounds?) -> LineBounds? {
        guard let a, let b else { return a ?? b }
        let x = min(a.x, b.x), y = min(a.y, b.y)
        return LineBounds(x: x, y: y, width: max(a.x + a.width, b.x + b.width) - x, height: max(a.y + a.height, b.y + b.height) - y)
    }

    static func startsWithMarker(_ s: String) -> Bool {
        if let c = s.first, "-•*·–—□☐[>".contains(c) { return true }
        // "1." "2)" numbered items
        let head = s.prefix(3)
        if let d = head.firstIndex(where: { !$0.isNumber }), d != head.startIndex, ".)".contains(head[d]) { return true }
        return false
    }

    static let connectors: Set<String> = ["and", "or", "to", "for", "the", "a", "an", "of", "at", "with", "in", "on",
                                         "from", "about", "re:", "w/", "by", "my", "her", "his", "their", "our", "but", "so"]
    static let joinersAtStart: Set<String> = ["and", "or", "then", "but", "so", "because", "with", "w/", "to", "for", "about"]
}
