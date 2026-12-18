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

    public init(calendar: CalendarSource, health: HealthSource, nudges: NudgeCoordinator? = nil, sky: SkySource? = nil) {
        self.calendar = calendar
        self.health = health
        self.nudges = nudges
        self.sky = sky
    }

    public func connectSky() async {
        await sky?.requestAccess()
        revision += 1
    }

    public func connectCalendar() async {
        _ = await calendar.requestAccess()
        revision += 1
    }

    public func connectHealth() async {
        _ = await health.requestAccess()
        revision += 1
    }

    /// Stand-ins for previews and tests.
    public static func fixed(events: [CalendarEvent] = [], calendars: [DeviceCalendar] = [],
                             health: [HealthMetric: Double] = [:], sky: SkyReading? = nil) -> Connections {
        Connections(calendar: FixedCalendarSource(events: events, calendars: calendars), health: FixedHealthSource(health),
                    sky: FixedSkySource(sky))
    }
}
