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
            out.append(p)
        }
        return out
    }

    public func isConfident(_ line: ParsedLine) -> Bool { line.confidence >= gate }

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
