import Foundation

/// Small values that live inside a model (repeat rules, subtasks, routine steps) are stored
/// as JSON `Data`. That keeps the SwiftData and CloudKit schema flat and easy to migrate,
/// and avoids SwiftData's composite-attribute rules for enums with payloads.
enum BlobCoding {
    static func decode<T: Decodable>(_ type: T.Type, from data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func encode<T: Encodable>(_ value: T?) -> Data? {
        guard let value else { return nil }
        return try? JSONEncoder().encode(value)
    }
}
