import Foundation
import MiraCore

/// Start the day and Close out have one switch and one time each, on Planner (Q18). The card on
/// Today and the notification both read these; Notifications only says whether they also notify.
extension Preferences {
    public static let standardCloseAt = NudgeSettings.standardCloseOutMinute

    /// When Start the day comes up: her own time, or when she's usually up.
    public var startAt: Int {
        get { startMinute ?? awake.start }
        set { startMinute = newValue }
    }

    /// When Close out comes up: her own time, or 9 PM.
    public var closeAt: Int {
        get { closeMinute ?? Self.standardCloseAt }
        set { closeMinute = newValue }
    }

    /// Start the day shows from its time until noon, or for five hours when she starts late.
    public func startCardDue(minute: Int) -> Bool {
        startRitual && minute >= startAt && minute < max(12 * 60, startAt + 5 * 60)
    }

    /// Fills the one time per ritual from what an older build saved: Planner's own Close out time
    /// if she had moved it, else the notification's time. Switches are left exactly as they were,
    /// so nothing that was off starts notifying. Gives the same answer until she picks a new time.
    func carryingRitualTimes(from nudges: NudgeSettings?) -> Preferences {
        var p = self
        if p.startMinute == nil { p.startMinute = nudges?.startDayMinute }
        if p.closeMinute == nil {
            if closeFrom != Preferences().closeFrom {
                p.closeMinute = closeFrom
            } else if let m = nudges?.closeOutMinute, m >= 12 * 60 {
                // A notification after midnight would hold the card up all of the next day.
                p.closeMinute = m
            }
        }
        return p
    }
}

/// The one "Also notify me" switch on Notifications, over both rituals.
extension NudgeSettings {
    /// The rituals that notify now: switched on in Planner, and not switched off here.
    public func notifiedRituals(_ p: Preferences) -> (start: Bool, close: Bool) {
        (p.startRitual && startDayOn, p.closeRitual && closeOutOn)
    }

    public mutating func setNotifiesRituals(_ on: Bool) {
        startDayOn = on
        closeOutOn = on
    }

    /// "Start the day at 7 AM and Close out at 9 PM": what the switch covers, or would.
    public func ritualNotifyLine(_ p: Preferences) -> String {
        let now = notifiedRituals(p)
        let on = now.start || now.close
        var parts: [String] = []
        if on ? now.start : p.startRitual { parts.append("Start the day at \(Labels.time(minute: p.startAt))") }
        if on ? now.close : p.closeRitual { parts.append("Close out at \(Labels.time(minute: p.closeAt))") }
        return parts.joined(separator: " and ")
    }
}
