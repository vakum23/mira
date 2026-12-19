import Foundation
import Testing
import MiraCore
import MiraServices

/// Settings architect 9: "connected" means Health has given a value, not just that she was asked.
@MainActor
struct HealthHonestyTests {
    /// Asked and answered, but nothing comes back: what HealthKit shows after Don't Allow.
    final class AskedButSilent: HealthSource {
        var isAvailable: Bool { true }
        func requestAccess() async -> Bool { true }
        func isConnected() async -> Bool { true }
        func value(_ metric: HealthMetric, on day: LocalDay) async -> Double? { nil }
    }

    @Test func askedIsNotConnected() async {
        let c = Connections(calendar: FixedCalendarSource(), health: AskedButSilent())
        await c.refreshHealth()
        #expect(c.healthConnected && !c.healthReading)
    }

    @Test func aValueIsConnected() async {
        let c = Connections(calendar: FixedCalendarSource(), health: FixedHealthSource([.steps: 4200]))
        await c.refreshHealth()
        #expect(c.healthConnected && c.healthReading)
    }

    /// The Mac: no Health, so nothing to connect and no button for it.
    @Test func noHealthIsNeverConnected() async {
        let c = Connections(calendar: FixedCalendarSource(), health: FixedHealthSource())
        await c.refreshHealth()
        #expect(!c.health.isAvailable && !c.healthReading)
    }
}
