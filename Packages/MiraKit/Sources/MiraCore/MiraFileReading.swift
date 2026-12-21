import Foundation

// The forgiving half of the Mira file: one bad item never sinks the file, and nothing that is left
// out is left out silently. `MiraReadLog` rides along with the decoder and collects both.

/// Something the review tells her about: where it was, and what about it.
public struct MiraNote: Hashable, Sendable {
    /// "Task “Buy shoes”", "Milestone “Run a 10k” in project 1".
    public var place: String
    public var text: String
    public init(_ place: String, _ text: String) { self.place = place; self.text = text }
    public var words: String { "\(place): \(text)" }
}

/// Any key, by its text.
struct MiraKey: CodingKey, ExpressibleByStringLiteral {
    let stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init(stringLiteral value: String) { stringValue = value }
    init?(intValue: Int) { nil }
}

/// One thing in the file.
public protocol MiraItem: Codable, Equatable, Sendable {
    init()
    /// Throws `MiraUnreadable` when what it holds can't be used.
    func check() throws
}

extension MiraItem {
    public func check() throws {}

    /// A name is needed. Only a thing Mira wrote itself, which has an id, may have an empty one.
    static func need(_ name: String?, id: String?) throws {
        guard let name else { throw MiraUnreadable("it has no title") }
        if id == nil, name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw MiraUnreadable("it has no title") }
    }
}

/// A thing written in full, or as just its words: "Charger" for {"title": "Charger"}.
public enum MiraWritten<Full: MiraItem>: Codable, Equatable, Sendable {
    case words(String)
    case full(Full)

    public init(from decoder: Decoder) throws {
        if let s = try? decoder.singleValueContainer().decode(String.self) { self = .words(s) } else { self = .full(try Full(from: decoder)) }
    }
    public func encode(to encoder: Encoder) throws {
        switch self {
        case .words(let s):
            var c = encoder.singleValueContainer()
            try c.encode(s)
        case .full(let f): try f.encode(to: encoder)
        }
    }
}

/// How a list's members are checked and which keys they know.
protocol MiraListed: Codable, Equatable, Sendable {
    static var known: Set<String> { get }
    func checked() throws
}

extension MiraWritten: MiraListed {
    static var known: Set<String> { MiraReadLog.keys(of: Full.self) }
    func checked() throws { if case .full(let f) = self { try f.check() } }
}

/// A list in the file. Left out when it's empty; a missing one reads as empty; one that can't be
/// read is noted and skipped, and so is each thing in it that can't be.
@propertyWrapper
public struct MiraList<Element: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var wrappedValue: [Element]
    public init(wrappedValue: [Element]) { self.wrappedValue = wrappedValue }

    public init(from decoder: Decoder) throws {
        let log = MiraReadLog.of(decoder)
        wrappedValue = []
        guard var list = try? decoder.unkeyedContainer() else {
            let what = "it should be a list, in [ ]"
            guard let log else { throw MiraUnreadable(what) }
            log.unreadable.append(MiraNote(MiraReadLog.place(decoder.codingPath, name: nil), what))
            return
        }
        var number = 0
        while !list.isAtEnd {
            number += 1
            let one = try list.superDecoder()
            let path = decoder.codingPath + [MiraIndex(number)]
            do {
                let element = try Element(from: one)
                if let m = element as? any MiraListed { try m.checked() } else if let m = element as? any MiraItem { try m.check() }
                wrappedValue.append(element)
                log?.unknown(in: one, element, path: path)
            } catch {
                guard let log else { throw error }
                let why = MiraReadLog.words(error)
                // With no title, its date would read like one: it's named by its number instead.
                let name = why == "it has no title" ? nil : MiraReadLog.name(in: one)
                log.unreadable.append(MiraNote(MiraReadLog.place(path, name: name), why))
            }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(wrappedValue)
    }
}

/// A place in a list, counted from 1.
struct MiraIndex: CodingKey {
    let number: Int
    init(_ n: Int) { number = n }
    var stringValue: String { "\(number)" }
    var intValue: Int? { number }
    init?(stringValue: String) { nil }
    init?(intValue: Int) { number = intValue }
}

extension KeyedDecodingContainer {
    func decode<T>(_ type: MiraList<T>.Type, forKey key: Key) throws -> MiraList<T> {
        try decodeIfPresent(type, forKey: key) ?? MiraList(wrappedValue: [])
    }
}

extension KeyedEncodingContainer {
    mutating func encode<T>(_ value: MiraList<T>, forKey key: Key) throws {
        if !value.wrappedValue.isEmpty { try encodeIfPresent(value, forKey: key) }
    }
}

/// What couldn't be read, and what Mira doesn't know, collected while one file is decoded.
final class MiraReadLog: @unchecked Sendable {
    static let key = CodingUserInfoKey(rawValue: "mira.readLog")!
    static func of(_ decoder: Decoder) -> MiraReadLog? { decoder.userInfo[key] as? MiraReadLog }

    var unreadable: [MiraNote] = []
    var unknown: [MiraNote] = []

    // MARK: Keys

    /// The keys a thing has: its own stored properties, so a new one is known without a second list.
    static func keys<T: MiraItem>(of type: T.Type) -> Set<String> {
        Set(Mirror(reflecting: T()).children.compactMap(\.label).map { $0.hasPrefix("_") ? String($0.dropFirst()) : $0 })
    }

    private var cache: [ObjectIdentifier: Set<String>] = [:]

    func unknown<T>(in decoder: Decoder, _ element: T, path: [any CodingKey]) {
        guard let c = try? decoder.container(keyedBy: MiraKey.self) else { return }
        let id = ObjectIdentifier(T.self)
        let known: Set<String>
        if let k = cache[id] {
            known = k
        } else {
            if let l = T.self as? any MiraListed.Type { known = l.known } else if let m = T.self as? any MiraItem.Type { known = Self.keys(of: m) } else { return }
            cache[id] = known
        }
        let extra = c.allKeys.map(\.stringValue).filter { !known.contains($0) }.sorted()
        guard !extra.isEmpty else { return }
        let place = Self.place(path, name: Self.name(in: decoder))
        for k in extra { unknown.append(MiraNote(place, "“\(k)”")) }
    }

    /// Keys inside a small object such as a repeat.
    func unknown(_ keys: [MiraKey], besides known: [String], in decoder: Decoder) {
        for k in keys.map(\.stringValue).sorted() where !known.contains(k) {
            unknown.append(MiraNote(Self.place(decoder.codingPath, name: nil), "“\(k)”"))
        }
    }

    // MARK: Words

    static func name(in decoder: Decoder) -> String? {
        if let s = try? decoder.singleValueContainer().decode(String.self) { return s }
        guard let c = try? decoder.container(keyedBy: MiraKey.self) else { return nil }
        for k: MiraKey in ["title", "name", "date"] {
            if let s = try? c.decode(String.self, forKey: k), !s.isEmpty { return s }
        }
        return nil
    }

    private static let nouns = [
        "areas": "area", "projects": "project", "milestones": "milestone", "tasks": "task", "events": "event", "habits": "habit",
        "routines": "routine", "people": "person", "lists": "list", "collections": "collection", "items": "item", "trackers": "tracker",
        "inbox": "Inbox line", "notes": "note", "pages": "notebook page", "days": "day", "steps": "step", "subtasks": "subtask",
        "learned": "learned rule", "miraDid": "“Mira did” line", "calendars": "calendar", "log": "log", "history": "history day", "lines": "line",
    ]

    /// "Milestone “Run a 10k” in project 1", from where the decoder was.
    static func place(_ path: [any CodingKey], name: String?) -> String {
        var parts: [(noun: String, number: Int?)] = []
        var i = 0
        while i < path.count {
            let key = path[i].stringValue
            if i + 1 < path.count, let n = path[i + 1].intValue {
                // The decoder counts from 0; `MiraIndex` already counts from 1.
                parts.append((nouns[key] ?? key, path[i + 1] is MiraIndex ? n : n + 1))
                i += 2
            } else {
                parts.append(("“\(key)”", nil))
                i += 1
            }
        }
        var words = parts.map { p in p.number.map { "\(p.noun) \($0)" } ?? p.noun }
        if let name, !name.isEmpty, let last = parts.last, last.number != nil {
            words[words.count - 1] = "\(last.noun) “\(name.count > 60 ? name.prefix(60) + "…" : name[...])”"
        }
        let out = words.reversed().joined(separator: " in ")
        return out.isEmpty ? "The file" : out.prefix(1).uppercased() + out.dropFirst()
    }

    static func words(_ error: any Error) -> String {
        if let e = error as? MiraUnreadable { return e.why }
        guard let e = error as? DecodingError else { return "Mira can't read it" }
        switch e {
        case .keyNotFound(let key, _):
            return ["title", "name"].contains(key.stringValue) ? "it has no title" : "it has no \(key.stringValue)"
        case .valueNotFound(_, let c), .dataCorrupted(let c):
            return c.codingPath.last.map { $0.intValue == nil ? "Mira can't read its “\($0.stringValue)”" : "Mira can't read it" } ?? "Mira can't read it"
        case .typeMismatch(let type, let c):
            guard let key = c.codingPath.last, key.intValue == nil else { return "it should be written in { } or as words in quotes" }
            let want = type == Bool.self ? "true or false" : type == String.self ? "words in quotes"
                : type == Int.self || type == Double.self ? "a number" : "written another way"
            return "its “\(key.stringValue)” should be \(want)"
        @unknown default: return "Mira can't read it"
        }
    }
}

/// What reading a Mira file gave: the file, and everything in it that didn't come through.
public struct MiraReading: Sendable {
    public var file: MiraFile
    /// Things that couldn't be read, with why. They're left out.
    public var unreadable: [MiraNote]
    /// Keys Mira doesn't know, with where they were.
    public var unknown: [MiraNote]
    public init(file: MiraFile, unreadable: [MiraNote] = [], unknown: [MiraNote] = []) {
        self.file = file; self.unreadable = unreadable; self.unknown = unknown
    }
}

/// Why a whole file can't be read.
public enum MiraFileError: Error, Equatable, Sendable {
    case empty, notJSON, notMira, nebula, oldSummary, newer

    public var words: String {
        switch self {
        case .empty: "That file is empty."
        case .notJSON: "Mira couldn't read that file. It isn't written as JSON all the way through, so part of it may be missing."
        case .notMira: "That isn't a Mira file. A Mira file starts with {\"mira\": 1}."
        case .nebula: "That looks like a Nebula backup. Choose Import from Nebula instead."
        case .oldSummary: "That's a summary from an older Mira, which can't be read back. Make a new backup in Settings."
        case .newer: "That file is from a newer Mira. Update Mira, then try again."
        }
    }
}

extension MiraFile {
    /// Reads a file someone chose. Safe to run off the main actor.
    public static func read(_ data: Data) throws -> MiraReading {
        guard data.contains(where: { !" \n\r\t".utf8.contains($0) }) else { throw MiraFileError.empty }
        let log = MiraReadLog()
        let decoder = Self.decoder
        decoder.userInfo[MiraReadLog.key] = log
        let file: MiraFile
        do {
            file = try decoder.decode(MiraFile.self, from: data)
        } catch let e as MiraFileError {
            throw e
        } catch DecodingError.dataCorrupted {
            throw MiraFileError.notJSON
        } catch {
            throw MiraFileError.notMira
        }
        return MiraReading(file: file, unreadable: log.unreadable, unknown: log.unknown)
    }

    static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        d.dateDecodingStrategy = .custom { try MiraMoment(from: $0).date }
        return d
    }

    /// The file's bytes: readable, and the same every time for the same things.
    public func data() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // A number that isn't one never stops a backup.
        e.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        e.dateEncodingStrategy = .custom { date, encoder in try MiraMoment(date).encode(to: encoder) }
        return try e.encode(self)
    }
}
