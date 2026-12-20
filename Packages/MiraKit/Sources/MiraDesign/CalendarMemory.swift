import Foundation
import MiraCore

/// What the Calendar remembers while she is away from it (calendar review, UI 4): the scale,
/// the date she was looking at, and the view she chose for each scale. The prototype keeps these
/// for the session (`M.view.calV`, `calPV`); Mira keeps them in the window's scene storage, so
/// "Page →" and back, or Today and back, lands where she was.
///
/// Rules:
/// - Each scale keeps its own view, separately for the iPhone and the wider layouts (their view
///   lists differ). A view that isn't offered falls back to that scale's default.
/// - Defaults follow the prototype: Week opens in List on iPhone and Blocks elsewhere
///   (designer 4); Day in Agenda, Month in Grid, Year in Glance.
/// - The date is kept only for the day it was chosen on: the next day Calendar opens on today.
public struct CalendarMemory: Codable, Equatable, Sendable {
    public var scale: String = "day"
    /// The date she was on, as "yyyy-mm-dd"; nil follows today.
    public var anchorISO: String?
    /// The day the date was kept.
    public var keptOnISO: String?
    /// "phone.week" → "List", "wide.week" → "Spread".
    public var views: [String: String] = [:]

    public init() {}

    public static func defaultView(_ scale: String, phone: Bool) -> String {
        switch scale {
        case "week": return phone ? "List" : "Blocks"
        case "month": return "Grid"
        case "year": return "Glance"
        default: return "Agenda"
        }
    }

    private static func key(_ scale: String, phone: Bool) -> String { "\(phone ? "phone" : "wide").\(scale)" }

    /// The view for `scale`: her choice if it is still offered, else the default.
    public func view(_ scale: String, phone: Bool, offered: [String]? = nil) -> String {
        if let v = views[Self.key(scale, phone: phone)], offered?.contains(v) ?? true { return v }
        return Self.defaultView(scale, phone: phone)
    }

    public mutating func setView(_ view: String, for scale: String, phone: Bool) {
        views[Self.key(scale, phone: phone)] = view
    }

    /// The date to show, or nil for today. A date kept on an earlier day is dropped.
    public func anchor(today: LocalDay) -> LocalDay? {
        guard keptOnISO == today.iso, let iso = anchorISO else { return nil }
        return LocalDay(iso: iso)
    }

    public mutating func setAnchor(_ day: LocalDay?, today: LocalDay) {
        anchorISO = day == today ? nil : day?.iso
        keptOnISO = anchorISO == nil ? nil : today.iso
    }

    /// As text, for scene storage. Bad or old text reads as a fresh memory.
    public var raw: String {
        (try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    public init(raw: String) {
        self = raw.data(using: .utf8).flatMap { try? JSONDecoder().decode(CalendarMemory.self, from: $0) } ?? CalendarMemory()
    }
}
