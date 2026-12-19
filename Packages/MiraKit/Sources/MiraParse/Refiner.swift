import Foundation
import MiraCore

/// Settles what the rules couldn't: the kind, the project, the area.
///
/// The model never writes to the store. It returns a typed guess, and the confidence
/// gate decides whether that guess is filed or waits in Inbox.
public protocol LineRefiner: Sendable {
    /// True when this refiner can run on this device right now.
    var isAvailable: Bool { get }
    func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine
    /// The date or time words a line implies but the rules couldn't read, rewritten in words the
    /// rules do read ("in may", "next saturday", "at 3 pm"), or "" for none. Never a resolved date:
    /// Mira resolves it herself against today, so years and weekdays stay right.
    func guessWhen(_ line: String, context: ParseContext) async -> String
}

extension LineRefiner {
    public func guessWhen(_ line: String, context: ParseContext) async -> String { "" }
}

/// The fallback on devices without Apple Intelligence: rules only. Unsure lines go to Inbox.
public struct RulesOnlyRefiner: LineRefiner {
    public init() {}
    public var isAvailable: Bool { true }
    public func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine { line }
}

/// Runs the whole capture pipeline for a page's lines: rules first, then the model for the
/// lines that need it, then the confidence gate.
public struct ParsePipeline: Sendable {
    public var refiner: any LineRefiner
    /// Lines at or above this are filed straight away; the rest go to Inbox.
    public var gate: Double

    public init(refiner: any LineRefiner = ParsePipeline.bestRefiner(), gate: Double = 0.7) {
        self.refiner = refiner
        self.gate = gate
    }

    public func parse(_ lines: [String], context: ParseContext) async -> [ParsedLine] {
        var out: [ParsedLine] = []
        for text in lines where !text.trimmingCharacters(in: .whitespaces).isEmpty {
            var p = RuleParser.parse(text, context: context)
            if p.needsModel && refiner.isAvailable {
                p = await refiner.refine(p, context: context)
            }
            // A date the line implies but the rules missed: ask the model only when there's a
            // cue, so most lines never wait on it (astrid, Dec 19: "are these not AI parsed?").
            if p.day == nil, p.startMinute == nil, p.repeatRule == nil, p.kind != .habit, p.kind != .mood,
               refiner.isAvailable, DateCues.has(text) {
                let words = await refiner.guessWhen(text, context: context)
                p = Self.fillWhen(p, from: words, context: context)
            }
            out.append(p)
        }
        return out
    }

    /// The date-fill on lines already read: for each line with a date cue but no day, time or
    /// repeat, asks the refiner for the words it implies, all at once and each time-boxed.
    public func fillDates(_ lines: [ParsedLine], context: ParseContext, timeBox: Duration = .seconds(3)) async -> [ParsedLine] {
        guard refiner.isAvailable else { return lines }
        var out = lines
        let refiner = self.refiner
        await withTaskGroup(of: (Int, String).self) { group in
            for (i, p) in lines.enumerated()
            where p.day == nil && p.startMinute == nil && p.repeatRule == nil && p.kind != .habit && p.kind != .mood && DateCues.has(p.source) {
                let text = p.source
                group.addTask {
                    await withCheckedContinuation { (done: CheckedContinuation<(Int, String), Never>) in
                        let once = FirstAnswer(done)
                        Task { once.resume((i, await refiner.guessWhen(text, context: context))) }
                        Task { try? await Task.sleep(for: timeBox); once.resume((i, "")) }
                    }
                }
            }
            for await (i, words) in group { out[i] = Self.fillWhen(out[i], from: words, context: context) }
        }
        return out
    }

    /// How long one line may wait on the refiner: Claude over the network gets longer than the
    /// on-device model.
    public var timeBox: Duration { refiner is CloudRefiner ? .seconds(20) : .seconds(3) }

    /// Fills the day and time from the model's words, read by the same rules as everything else.
    /// The rules always win: only an empty day and time are filled, never a repeat, and only with
    /// today or later.
    static func fillWhen(_ line: ParsedLine, from words: String, context: ParseContext) -> ParsedLine {
        let trimmed = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, line.day == nil, line.startMinute == nil, line.repeatRule == nil else { return line }
        let guess = RuleParser.parse(trimmed, context: context)
        guard guess.repeatRule == nil else { return line }
        var out = line
        if let d = guess.day, d >= context.pageDay {
            out.day = d
            out.isAnytime = false
        }
        if let m = guess.startMinute, (0..<(24 * 60)).contains(m), out.day != nil || guess.day == nil {
            out.startMinute = m
            if out.day == nil { out.day = context.pageDay; out.isAnytime = false }
            if let len = guess.durationMinutes { out.durationMinutes = len }
        }
        return out
    }

    /// Apple's on-device model where the device has it, otherwise rules only.
    public static func bestRefiner() -> any LineRefiner {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *) {
            let r = OnDeviceRefiner()
            if r.isAvailable { return r }
        }
        #endif
        return RulesOnlyRefiner()
    }
}

/// How legible recognised handwriting must be before Mira trusts it.
public enum Legibility {
    /// Below this, a line is "illegible" and goes to Inbox for the user to type out.
    public static let threshold = 0.35
}

/// Resumes a continuation with whichever answer comes first, and ignores the rest.
final class FirstAnswer<T: Sendable>: @unchecked Sendable {
    private var continuation: CheckedContinuation<T, Never>?
    private let lock = NSLock()
    init(_ c: CheckedContinuation<T, Never>) { continuation = c }
    func resume(_ value: T) {
        lock.lock()
        let c = continuation
        continuation = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}
