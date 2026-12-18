import Foundation
import MiraCore
#if canImport(HealthKit)
import HealthKit
#endif

/// What Mira reads from Health. Nothing is copied into Mira's store.
public enum HealthMetric: String, Sendable, CaseIterable {
    case steps
    case sleepMinutes
    case mindfulMinutes

    public init?(tracker: TrackerKind) {
        switch tracker {
        case .steps: self = .steps
        case .sleep: self = .sleepMinutes
        case .mindful: self = .mindfulMinutes
        default: return nil
        }
    }
}

@MainActor
public protocol HealthSource: AnyObject {
    var isAvailable: Bool { get }
    func requestAccess() async -> Bool
    /// The day's total, or nil when Health has nothing or access was declined.
    func value(_ metric: HealthMetric, on day: LocalDay) async -> Double?
}

/// Fixed values, for previews and when Health is off.
@MainActor
public final class FixedHealthSource: HealthSource {
    public var values: [HealthMetric: Double]
    public init(_ values: [HealthMetric: Double] = [:]) { self.values = values }
    public var isAvailable: Bool { !values.isEmpty }
    public func requestAccess() async -> Bool { isAvailable }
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
        [HKQuantityType(.stepCount), HKCategoryType(.sleepAnalysis), HKCategoryType(.mindfulSession)]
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
            // Sleep that ended this morning counts for today: look from 6 PM the day before.
            let from = day.adding(days: -1).date(calendar: calendar, minute: 18 * 60)
            let asleep = HKQuery.predicateForSamples(withStart: from, end: end)
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: asleep)],
                sortDescriptors: [])
            guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
            let asleepValues = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
            let seconds = samples.filter { asleepValues.contains($0.value) }
                .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
            return seconds / 60
        case .mindfulMinutes:
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: range)],
                sortDescriptors: [])
            guard let samples = try? await descriptor.result(for: store), !samples.isEmpty else { return nil }
            return samples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 60
        }
    }
}
#endif
