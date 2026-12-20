import Foundation
import Observation
import MiraCore

/// The device services a screen may read: calendars, Health and nudges.
/// The app makes the real ones; previews use fixed stand-ins. Each is optional to the user.
@MainActor
@Observable
public final class Connections {
    public let calendar: CalendarSource
    public let health: HealthSource
    public let nudges: NudgeCoordinator?
    /// The weather and the day's light, for the sky chip. Nil where the app doesn't offer it.
    public let sky: SkySource?
    /// Bumped when access changes, so screens read again.
    public private(set) var revision = 0
    /// Apple Health has been connected (asked and answered). Read again when the app comes
    /// back, since access can change in the Health app.
    public private(set) var healthConnected = false
    /// Connected, but Mira now reads more than she was asked about: Settings offers to ask.
    public private(set) var healthHasMore = false
    /// Health has given Mira a value (steps, sleep or mindful, today or yesterday). Asked is
    /// not allowed: HealthKit never says a read was declined, so this is the honest "connected".
    public private(set) var healthReading = false

    /// Her own Claude key, when she adds one (Settings › AI).
    public let claude: ClaudeAccount

    public init(calendar: CalendarSource, health: HealthSource, nudges: NudgeCoordinator? = nil, sky: SkySource? = nil,
                claude: ClaudeAccount? = nil) {
        self.claude = claude ?? ClaudeAccount()
        self.calendar = (calendar as? VisibleCalendarSource) ?? VisibleCalendarSource(calendar)
        self.health = health
        self.nudges = nudges
        self.sky = sky
        // Events added in Apple Calendar show without waiting for something else to change.
        calendarChanges = NotificationCenter.default.addObserver(
            forName: Notification.Name("EKEventStoreChangedNotification"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // A new time zone moves every event's day and minute: read them again (architect 7).
        zoneChanges = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    @ObservationIgnored nonisolated(unsafe) private var calendarChanges: NSObjectProtocol?
    @ObservationIgnored nonisolated(unsafe) private var zoneChanges: NSObjectProtocol?

    /// Every calendar change bumps this; the cached events go with it (architect 4).
    private func calendarChanged() {
        (calendar as? VisibleCalendarSource)?.invalidate()
        revision += 1
    }

    /// Wires calendars to the store once at launch: `shown` is the ids she switched on (through
    /// Queries); `seen` files every calendar Mira hasn't seen yet as off (`Commands.adoptCalendars`).
    /// It runs now and whenever calendars are read again, so every way access is given, and a
    /// calendar added later, follows the same rule.
    public func useCalendarChoices(shown: @escaping () -> Set<String>, seen: @escaping ([DeviceCalendar]) -> Void) {
        (calendar as? VisibleCalendarSource)?.shown = shown
        calendarsSeen = seen
        seen(calendar.calendars())
        calendarChanged()
    }

    @ObservationIgnored private var calendarsSeen: (([DeviceCalendar]) -> Void)?

    /// Screens read calendars, location and notifications again: access may have changed in
    /// iOS Settings while Mira was away. Call whenever the app is active again.
    public func refresh() {
        calendarsSeen?(calendar.calendars())
        calendarChanged()
    }

    public func connectSky() async {
        await sky?.requestAccess()
        revision += 1
    }

    public func connectCalendar() async {
        _ = await calendar.requestAccess()
        calendarsSeen?(calendar.calendars())
        calendarChanged()
    }

    public func connectHealth() async {
        _ = await health.requestAccess()
        await refreshHealth()
        revision += 1
    }

    static func reads(_ health: HealthSource) async -> Bool {
        let today = LocalDay.today()
        for day in [today, today.adding(days: -1)] {
            for m in [HealthMetric.steps, .sleepMinutes, .mindfulMinutes] where await health.value(m, on: day) != nil { return true }
        }
        return false
    }

    /// Reads whether Health is connected. Call at launch and whenever the app is active again.
    public func refreshHealth() async {
        let now = await health.isConnected()
        let more = now ? await health.hasNewThingsToAsk() : false
        let reading = now ? await Self.reads(health) : false
        if now != healthConnected || more != healthHasMore || reading != healthReading {
            healthConnected = now
            healthHasMore = more
            healthReading = reading
            revision += 1
        }
    }

    /// Stand-ins for previews and tests.
    public static func fixed(events: [CalendarEvent] = [], calendars: [DeviceCalendar] = [],
                             health: [HealthMetric: Double] = [:], sky: SkyReading? = nil, calendarGranted: Bool = true) -> Connections {
        Connections(calendar: FixedCalendarSource(events: events, calendars: calendars, granted: calendarGranted), health: FixedHealthSource(health),
                    sky: FixedSkySource(sky))
    }
}
