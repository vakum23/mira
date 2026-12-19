import Foundation
import MiraCore
#if canImport(HealthKit)
import HealthKit
#endif

/// What Mira can read from Health. Nothing is copied into Mira's store.
public enum HealthMetric: String, Sendable, CaseIterable {
    case steps
    case sleepMinutes
    case mindfulMinutes
    case exerciseMinutes
    case activeEnergy
    case distance
    case flights
    case water
    case restingHeartRate
    case weight

    public init?(tracker: TrackerKind) {
        switch tracker {
        case .steps: self = .steps
        case .sleep: self = .sleepMinutes
        case .mindful: self = .mindfulMinutes
        default: return nil
        }
    }

    /// The tracker's metric, from its settings or its kind.
    public init?(config: TrackerConfig, kind: TrackerKind) {
        if let raw = config.healthMetric, let m = HealthMetric(rawValue: raw) { self = m } else { self.init(tracker: kind) }
    }

    public var label: String {
        switch self {
        case .steps: "Steps"
        case .sleepMinutes: "Sleep"
        case .mindfulMinutes: "Mindful minutes"
        case .exerciseMinutes: "Exercise minutes"
        case .activeEnergy: "Active energy"
        case .distance: "Walking and running distance"
        case .flights: "Flights climbed"
        case .water: "Water"
        case .restingHeartRate: "Resting heart rate"
        case .weight: "Weight"
        }
    }

    /// The unit it reads in, as shown.
    public var unit: String {
        switch self {
        case .steps: "steps"
        case .sleepMinutes, .mindfulMinutes, .exerciseMinutes: "minutes"
        case .activeEnergy: "kcal"
        case .distance: "km"
        case .flights: "flights"
        case .water: "ml"
        case .restingHeartRate: "bpm"
        case .weight: "kg"
        }
    }

    /// The unit a tracker shows and keeps its goal in: sleep in hours, the rest as Health reads.
    public var shownUnit: String { self == .sleepMinutes ? "hours" : unit }

    /// Health's reading in the shown unit (sleep minutes as hours). No view converts by hand.
    public func shown(_ raw: Double) -> Double { self == .sleepMinutes ? raw / 60 : raw }

    /// The suggested goal in the shown unit (8 hours of sleep, not 480).
    public var suggestedGoalShown: Double? { suggestedGoal.map(shown) }

    /// A sensible daily goal to start from, in Health's own unit.
    public var suggestedGoal: Double? {
        switch self {
        case .steps: 10_000
        case .sleepMinutes: 480
        case .mindfulMinutes: 10
        case .exerciseMinutes: 30
        case .activeEnergy: 500
        case .distance: 5
        case .flights: 10
        case .water: 2000
        case .restingHeartRate, .weight: nil
        }
    }
}

@MainActor
public protocol HealthSource: AnyObject {
    var isAvailable: Bool { get }
    func requestAccess() async -> Bool
    /// True once she has been asked for Health and answered. Health never says what she
    /// allowed to be read, so this is "connected", not "everything is allowed".
    func isConnected() async -> Bool
    /// True when Mira reads more from Health than she has been asked about yet (it learned to
    /// read exercise, water and more after she first connected).
    func hasNewThingsToAsk() async -> Bool
    /// The day's total, or nil when Health has nothing or access was declined.
    func value(_ metric: HealthMetric, on day: LocalDay) async -> Double?
}

extension HealthSource {
    public func hasNewThingsToAsk() async -> Bool { false }

    /// What Health actually has for her: each metric with a value in the past week.
    public func available(before day: LocalDay) async -> [HealthMetric] {
        guard isAvailable, await requestAccess() else { return [] }
        var out: [HealthMetric] = []
        for m in HealthMetric.allCases {
            for back in 0..<7 {
                if let v = await value(m, on: day.adding(days: -back)), v > 0 { out.append(m); break }
            }
        }
        return out
    }
}

/// Fixed values, for previews and when Health is off.
@MainActor
public final class FixedHealthSource: HealthSource {
    public var values: [HealthMetric: Double]
    public init(_ values: [HealthMetric: Double] = [:]) { self.values = values }
    public var isAvailable: Bool { !values.isEmpty }
    public func requestAccess() async -> Bool { isAvailable }
    public func isConnected() async -> Bool { isAvailable }
    public func value(_ metric: HealthMetric, on day: LocalDay) async -> Double? { values[metric] }
}

#if canImport(HealthKit)
@MainActor
public final class HealthKitSource: HealthSource {
    private let store = HKHealthStore()
    private let calendar = Calendar.current

    public init() {}

    public var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var readTypes: Set<HKObjectType> {
        [HKQuantityType(.stepCount), HKCategoryType(.sleepAnalysis), HKCategoryType(.mindfulSession),
         HKQuantityType(.appleExerciseTime), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning),
         HKQuantityType(.flightsClimbed), HKQuantityType(.dietaryWater), HKQuantityType(.restingHeartRate), HKQuantityType(.bodyMass)]
    }

    private func sum(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ range: NSPredicate) async -> Double? {
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: HKQuantityType(id), predicate: range), options: .cumulativeSum)
        guard let result = try? await descriptor.result(for: store),
              let q = (result as HKStatistics?)?.sumQuantity() else { return nil }
        return q.doubleValue(for: unit)
    }

    private func average(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ range: NSPredicate) async -> Double? {
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: HKQuantityType(id), predicate: range), options: .discreteAverage)
        guard let result = try? await descriptor.result(for: store),
              let q = (result as HKStatistics?)?.averageQuantity() else { return nil }
        return q.doubleValue(for: unit)
    }

    public func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            return true
        } catch {
            return false
        }
    }

    /// What Mira first asked for. Once she has answered for these, Health is connected, even
    /// when Mira has since learned to read more (Dec 19: she connected, and Settings still said
    /// "Connect Health" because seven newer types hadn't been asked about).
    private var firstTypes: Set<HKObjectType> {
        [HKQuantityType(.stepCount), HKCategoryType(.sleepAnalysis), HKCategoryType(.mindfulSession)]
    }

    public func isConnected() async -> Bool {
        guard isAvailable else { return false }
        // `.unnecessary`: she has already been asked about each of these.
        return (try? await store.statusForAuthorizationRequest(toShare: [], read: firstTypes)) == .unnecessary
    }

    public func hasNewThingsToAsk() async -> Bool {
        guard isAvailable else { return false }
        return (try? await store.statusForAuthorizationRequest(toShare: [], read: readTypes)) == .shouldRequest
    }

    public func value(_ metric: HealthMetric, on day: LocalDay) async -> Double? {
        guard isAvailable else { return nil }
        let start = day.date(calendar: calendar)
        let end = day.adding(days: 1).date(calendar: calendar)
        let range = HKQuery.predicateForSamples(withStart: start, end: end)
        switch metric {
        case .steps:
            let descriptor = HKStatisticsQueryDescriptor(
                predicate: HKSamplePredicate.quantitySample(type: HKQuantityType(.stepCount), predicate: range),
                options: .cumulativeSum)
            guard let result = try? await descriptor.result(for: store),
                  // The result is optional on some SDKs and not on others.
                  let sum = (result as HKStatistics?)?.sumQuantity() else { return nil }
            return sum.doubleValue(for: .count())
        case .sleepMinutes:
            // Last night counts for today: from 6 PM the day before to noon, so tonight's sleep
            // isn't counted for today as well as tomorrow.
            let from = day.adding(days: -1).date(calendar: calendar, minute: 18 * 60)
            let cutoff = day.date(calendar: calendar, minute: 12 * 60)
            let asleep = HKQuery.predicateForSamples(withStart: from, end: cutoff)
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: asleep)],
                sortDescriptors: [])
            guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
            let asleepValues = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
            let asleepSamples = samples.filter { asleepValues.contains($0.value) }
            // Only "in bed" (an iPhone sleep schedule, no Watch): nothing to say, not "0m".
            guard !asleepSamples.isEmpty else { return nil }
            // Overlapping samples from several sources count once.
            let seconds = Spans.coveredSeconds(asleepSamples.map { ($0.startDate, $0.endDate) }, within: from...cutoff)
            return seconds / 60
        case .mindfulMinutes:
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: range)],
                sortDescriptors: [])
            guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
            return Spans.coveredSeconds(samples.map { ($0.startDate, $0.endDate) }) / 60
        case .exerciseMinutes: return await sum(.appleExerciseTime, .minute(), range)
        case .activeEnergy: return await sum(.activeEnergyBurned, .kilocalorie(), range)
        case .distance: return await sum(.distanceWalkingRunning, .meterUnit(with: .kilo), range)
        case .flights: return await sum(.flightsClimbed, .count(), range)
        case .water: return await sum(.dietaryWater, .literUnit(with: .milli), range)
        case .restingHeartRate: return await average(.restingHeartRate, .count().unitDivided(by: .minute()), range)
        case .weight:
            // The latest weighing up to that day.
            let upTo = HKQuery.predicateForSamples(withStart: nil, end: end)
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: upTo)],
                sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
            return (try? await descriptor.result(for: store))?.first?.quantity.doubleValue(for: .gramUnit(with: .kilo))
        }
    }
}
#endif
