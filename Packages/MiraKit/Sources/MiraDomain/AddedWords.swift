import Foundation
import MiraCore
import MiraModel

/// What an add says, on its toast, in Ask and in What Mira did: what was added and where
/// (build 14, 5.62). "Added “milk” to Anytime", "Added “dentist” to tomorrow at 3:00 PM",
/// "Added “a thought” to Notes". It said only "Added" before.
public enum AddedWords {
    /// - Parameter project: where a thing with no day went, when it went into a project.
    public static func message(title: String, kind: EntryKind, day: LocalDay?, startMinute: Int?, project: String? = nil,
                               today: LocalDay) -> String {
        let name = "“\(title.trimmingCharacters(in: .whitespacesAndNewlines))”"
        if kind == .note { return "Added \(name) to \(project ?? "Notes")" }
        guard let day else { return "Added \(name) to \(project ?? "Anytime")" }
        let at = startMinute.map { " at " + Labels.time(minute: $0) } ?? ""
        // Today is a place in the app: "Added “milk” to Today".
        let place = day == today ? "Today" : Labels.dayInSentence(day, today: today)
        return "Added \(name) to \(place)\(at)"
    }

    public static func message(for entry: Entry, today: LocalDay) -> String {
        message(title: entry.title, kind: entry.kind, day: entry.isAnytime ? nil : entry.day, startMinute: entry.startMinute,
                project: entry.project.map(\.title), today: today)
    }
}
