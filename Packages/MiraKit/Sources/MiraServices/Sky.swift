import Foundation
import CoreLocation
import MiraCore
#if canImport(WeatherKit)
import WeatherKit
#endif

/// What the sky chip on Today shows: the temperature and a few words now, and the day's light.
public struct SkyReading: Sendable, Equatable {
    public enum Symbol: String, Sendable { case sun, moon, fog, cloud, rain, snow }
    public var temperature: Int?
    public var summary: String?
    public var symbol: Symbol
    /// Minutes after midnight, local time.
    public var sunrise: Int?
    public var sunset: Int?

    public init(temperature: Int?, summary: String?, symbol: Symbol, sunrise: Int?, sunset: Int?) {
        self.temperature = temperature
        self.summary = summary
        self.symbol = symbol
        self.sunrise = sunrise
        self.sunset = sunset
    }
}

@MainActor
public protocol SkySource: AnyObject {
    /// Whether the user has let Mira use their location.
    var canRead: Bool { get }
    /// She said no (or it's off in Settings): Mira can't ask again, only point to Settings.
    var wasRefused: Bool { get }
    /// Asks for location and returns once she has answered.
    func requestAccess() async
    func reading() async -> SkyReading?
}

public extension SkySource {
    var wasRefused: Bool { false }
}

/// A fixed sky, for previews and the sample day.
@MainActor
public final class FixedSkySource: SkySource {
    let value: SkyReading?
    public init(_ value: SkyReading?) { self.value = value }
    public var canRead: Bool { value != nil }
    public func requestAccess() async {}
    public func reading() async -> SkyReading? { value }
}

/// Apple Weather through WeatherKit, at the device's rough location. Asks for location only
/// when the user turns it on; without it the chip stays hidden. Readings are kept for 20 minutes.
@MainActor
public final class WeatherSkySource: NSObject, SkySource, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var cached: (Date, SkyReading)?
    private var waiting: [CheckedContinuation<CLLocation?, Never>] = []
    private var answering: [CheckedContinuation<Void, Never>] = []

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    public var canRead: Bool {
        switch manager.authorizationStatus {
        case .authorizedAlways: return true
        #if os(iOS) || os(watchOS)
        case .authorizedWhenInUse: return true
        #endif
        default: return false
        }
    }

    public var wasRefused: Bool {
        [.denied, .restricted].contains(manager.authorizationStatus)
    }

    public func requestAccess() async {
        guard manager.authorizationStatus == .notDetermined else { return }
        await withCheckedContinuation { c in
            answering.append(c)
            #if os(macOS)
            manager.requestAlwaysAuthorization()
            #else
            manager.requestWhenInUseAuthorization()
            #endif
        }
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard status != .notDetermined else { return }
            let a = self.answering
            self.answering = []
            a.forEach { $0.resume() }
        }
    }

    public func reading() async -> SkyReading? {
        if let (at, r) = cached, Date().timeIntervalSince(at) < 20 * 60 { return r }
        guard canRead, let location = await location() else { return nil }
        #if canImport(WeatherKit)
        do {
            let (current, daily) = try await WeatherService.shared.weather(for: location, including: .current, .daily)
            let today = daily.forecast.first
            let cal = Calendar.current
            func minutes(_ d: Date?) -> Int? { d.map { cal.component(.hour, from: $0) * 60 + cal.component(.minute, from: $0) } }
            let temp = current.temperature.converted(to: Locale.current.measurementSystem == .us ? .fahrenheit : .celsius).value
            let r = SkyReading(temperature: Int(temp.rounded()), summary: Self.words(current.condition, isDaylight: current.isDaylight),
                               symbol: Self.symbol(current.condition, isDaylight: current.isDaylight),
                               sunrise: minutes(today?.sun.sunrise), sunset: minutes(today?.sun.sunset))
            cached = (Date(), r)
            return r
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    private func location() async -> CLLocation? {
        if let l = manager.location, Date().timeIntervalSince(l.timestamp) < 3600 { return l }
        return await withCheckedContinuation { c in
            waiting.append(c)
            manager.requestLocation()
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let l = locations.last
        Task { @MainActor in self.finish(l) }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }

    private func finish(_ l: CLLocation?) {
        let w = waiting
        waiting = []
        w.forEach { $0.resume(returning: l) }
    }

    #if canImport(WeatherKit)
    /// A few plain words, as the prototype writes them: "Clear and bright", "Fog until 10".
    static func words(_ c: WeatherCondition, isDaylight: Bool) -> String {
        switch c {
        case .clear, .mostlyClear: return isDaylight ? "Clear and bright" : "Clear night"
        case .partlyCloudy: return "Some cloud"
        case .mostlyCloudy, .cloudy: return "Cloudy"
        case .foggy, .haze, .smoky: return "Foggy"
        case .drizzle: return "Drizzle"
        case .rain, .heavyRain, .sunShowers: return "Rain"
        case .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms, .thunderstorms: return "Storms"
        case .snow, .heavySnow, .flurries, .sunFlurries, .blowingSnow, .blizzard: return "Snow"
        case .sleet, .freezingRain, .freezingDrizzle, .wintryMix, .hail: return "Icy"
        case .windy, .breezy: return "Windy"
        case .hot: return "Hot"
        case .frigid: return "Very cold"
        default: return isDaylight ? "Clear and bright" : "Clear night"
        }
    }

    static func symbol(_ c: WeatherCondition, isDaylight: Bool) -> SkyReading.Symbol {
        switch c {
        case .foggy, .haze, .smoky: return .fog
        case .mostlyCloudy, .cloudy, .partlyCloudy: return .cloud
        case .drizzle, .rain, .heavyRain, .sunShowers, .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms, .thunderstorms: return .rain
        case .snow, .heavySnow, .flurries, .sunFlurries, .blowingSnow, .blizzard, .sleet, .freezingRain, .freezingDrizzle, .wintryMix, .hail: return .snow
        default: return isDaylight ? .sun : .moon
        }
    }
    #endif
}
