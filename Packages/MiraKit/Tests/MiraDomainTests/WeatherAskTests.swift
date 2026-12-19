import Testing
import Foundation
@testable import MiraServices
import MiraCore

/// Audit, Dec 18: the weather never asked for location, so the sky chip never showed.
@MainActor
struct WeatherAskTests {
    final class AskingSky: SkySource {
        var asked = 0
        var allowed = false
        var canRead: Bool { allowed }
        func requestAccess() async { asked += 1; allowed = true }
        func reading() async -> SkyReading? { allowed ? SkyReading(temperature: 57, summary: "Clear and bright", symbol: .sun, sunrise: nil, sunset: nil) : nil }
    }

    @Test func showTheWeatherAsksAndTodayReadsAgain() async {
        let sky = AskingSky()
        let c = Connections.fixed()
        let live = Connections(calendar: c.calendar, health: c.health, sky: sky)
        let before = live.revision
        #expect(await sky.reading() == nil)
        await live.connectSky()
        #expect(sky.asked == 1)
        #expect(live.revision != before, "Today's sky doesn't read again after she says yes")
        #expect(await sky.reading()?.temperature == 57)
    }
}

/// Dec 19: she connected Health and Settings still showed "Connect Health", because Mira had
/// since learned to read more types than she was first asked about.
@MainActor
struct HealthConnectedTests {
    final class AskedBefore: HealthSource {
        var isAvailable: Bool { true }
        func requestAccess() async -> Bool { true }
        func isConnected() async -> Bool { true }
        func hasNewThingsToAsk() async -> Bool { true }
        func value(_ metric: HealthMetric, on day: LocalDay) async -> Double? { nil }
    }

    @Test func connectedEvenWhenMiraReadsMoreNow() async {
        let c = Connections(calendar: Connections.fixed().calendar, health: AskedBefore())
        await c.refreshHealth()
        #expect(c.healthConnected, "Shows Connect Health after she connected")
        #expect(c.healthHasMore)
    }
}
