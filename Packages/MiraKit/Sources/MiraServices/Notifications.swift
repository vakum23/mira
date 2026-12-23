import Foundation
import MiraCore
#if canImport(UserNotifications)
import UserNotifications
#endif

/// What the user tapped on a nudge.
public enum NudgeAction: String, Sendable {
    case done = "mira.done"
    /// Remind again in an hour. Changes nothing in the store.
    case later = "mira.later"
    case tomorrow = "mira.tomorrow"
    /// Resurfacing: put the item on today.
    case today = "mira.today"
    /// Delete (to Trash). The identifier is the old "Let go" one, so a notification already
    /// delivered still answers.
    case delete = "mira.letgo"
    /// Close out the day: open tasks move to tomorrow, the day stays open.
    case moveOpen = "mira.moveopen"
    case open = "mira.open"
}

/// Whether Mira may show notifications, as iOS says now.
public enum NudgeAccess: Sendable { case notAsked, on, off }

/// Hands planned nudges to the system. Planning again replaces what was scheduled.
@MainActor
public protocol NudgeScheduler: AnyObject {
    func requestAccess() async -> Bool
    /// Read fresh each time: she can change it in iOS Settings at any moment.
    func access() async -> NudgeAccess
    func replace(with nudges: [PlannedNudge]) async
    /// Nudges already shown today, for the daily maximum.
    func shownToday() async -> Int
    func snooze(_ id: String, title: String, body: String, minutes: Int) async
}

/// Does nothing. For previews, tests and when notifications are off.
@MainActor
public final class SilentNudgeScheduler: NudgeScheduler {
    public private(set) var scheduled: [PlannedNudge] = []
    public init() {}
    public func requestAccess() async -> Bool { false }
    public func access() async -> NudgeAccess { .notAsked }
    public func replace(with nudges: [PlannedNudge]) async { scheduled = nudges }
    public func shownToday() async -> Int { 0 }
    public func snooze(_ id: String, title: String, body: String, minutes: Int) async {}
}

#if canImport(UserNotifications)
@MainActor
public final class LocalNudgeScheduler: NSObject, NudgeScheduler, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private let calendar = Calendar.current
    /// Called on the main actor when the user taps a nudge or one of its buttons.
    public var onAction: (@MainActor (NudgeAction, _ subjectID: String, _ kind: NudgeKind, _ nudgeID: String) -> Void)?

    /// The resurfacing nudge's destructive button: "Delete", as every task menu says (build 13, 1.5).
    public static let deleteTitle = "Delete"
    static let taskCategory = "mira.task"
    static let resurfaceCategory = "mira.resurface"
    static let plainCategory = "mira.plain"
    static let closeOutCategory = "mira.closeout"

    public override init() {
        super.init()
        center.delegate = self
        let done = UNNotificationAction(identifier: NudgeAction.done.rawValue, title: "Done")
        let later = UNNotificationAction(identifier: NudgeAction.later.rawValue, title: "Later")
        let tomorrow = UNNotificationAction(identifier: NudgeAction.tomorrow.rawValue, title: "Tomorrow")
        let today = UNNotificationAction(identifier: NudgeAction.today.rawValue, title: "Today")
        let delete = UNNotificationAction(identifier: NudgeAction.delete.rawValue, title: Self.deleteTitle, options: .destructive)
        let moveOpen = UNNotificationAction(identifier: NudgeAction.moveOpen.rawValue, title: "Move open to tomorrow")
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.taskCategory, actions: [done, later, tomorrow], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.resurfaceCategory, actions: [today, delete], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.plainCategory, actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.closeOutCategory, actions: [moveOpen], intentIdentifiers: []),
        ])
    }

    public func requestAccess() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    public func access() async -> NudgeAccess {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .off
        default: .on
        }
    }

    public func replace(with nudges: [PlannedNudge]) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let ours = pending.filter { id in NudgeKind.allCases.contains { id.hasPrefix($0.prefix) } }
        let keep = Set(nudges.map(\.id))
        center.removePendingNotificationRequests(withIdentifiers: ours.filter { !keep.contains($0) })
        for n in nudges {
            let content = UNMutableNotificationContent()
            content.title = n.title
            content.body = n.body
            content.sound = .default
            content.threadIdentifier = n.kind.rawValue
            content.categoryIdentifier = switch n.kind {
            case .reminder: n.offersActions ? Self.taskCategory : Self.plainCategory
            case .resurfacing: Self.resurfaceCategory
            case .closeOut: n.offersActions ? Self.closeOutCategory : Self.plainCategory
            case .pacing, .noticed, .startDay: Self.plainCategory
            }
            content.userInfo = ["subject": n.subjectID, "kind": n.kind.rawValue, "day": n.day.iso]
            var when = DateComponents()
            when.year = n.day.year; when.month = n.day.month; when.day = n.day.day
            when.hour = n.minute / 60; when.minute = n.minute % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: n.id, content: content, trigger: trigger))
        }
    }

    #if DEBUG
    /// Screenshots only (-MiraNudgePreview YES): one of each nudge, a few seconds apart, with the
    /// real categories. Provisional access delivers them quietly with no permission prompt.
    public func previewEveryKind() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .provisional])
        let samples: [(String, NudgeKind, String, String)] = [
            ("reminder", .reminder, "Call the venue", "At 2 PM"),
            ("pacing", .pacing, "Garden plan", "Due in 9 days. Next: pick the raised beds"),
            ("resurface", .resurfacing, "Fix the bike light", "Waiting in Anytime for 3 weeks. Still want it?"),
            ("noticed", .noticed, "Mira noticed", "You've slept under 7 hours three nights running. Tonight's free after 8."),
            ("startday", .startDay, "Good morning, Robin", "5 things today. First up: Design review at 10 AM. What's your one line for today?"),
            ("closeout", .closeOut, "Close out the day", "3 of 5 done. 2 still open can move to tomorrow."),
        ]
        for (i, n) in samples.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = n.2
            content.body = n.3
            content.threadIdentifier = "preview." + n.0
            content.categoryIdentifier = switch n.1 {
            case .reminder: Self.taskCategory
            case .resurfacing: Self.resurfaceCategory
            case .closeOut: Self.closeOutCategory
            default: Self.plainCategory
            }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(2 + i), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "preview." + n.0, content: content, trigger: trigger))
        }
    }
    #endif

    public func shownToday() async -> Int {
        let today = LocalDay.today()
        return await center.deliveredNotifications().filter { LocalDay($0.date) == today }.count
    }

    public func snooze(_ id: String, title: String, body: String, minutes: Int) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id + ".later", content: content, trigger: trigger))
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let subject = info["subject"] as? String ?? ""
        let kind = NudgeKind(rawValue: info["kind"] as? String ?? "") ?? .reminder
        let nudgeID = response.notification.request.identifier
        let action = NudgeAction(rawValue: response.actionIdentifier) ?? .open
        let title = response.notification.request.content.title
        let body = response.notification.request.content.body
        await MainActor.run {
            if action == .later {
                Task { await self.snooze(nudgeID, title: title, body: body, minutes: 60) }
            }
            self.onAction?(action, subject, kind, nudgeID)
        }
    }
}

extension NudgeKind {
    var prefix: String {
        switch self {
        case .reminder: return "reminder."
        case .pacing: return "pacing."
        case .resurfacing: return "resurface."
        case .noticed: return "noticed."
        case .startDay: return "startday."
        case .closeOut: return "closeout."
        }
    }
}
#endif
