import Foundation
import SwiftData
import MiraCore
import MiraModel

/// Which things of one type in a Mira file are already in Mira, and what a link to one of them
/// means. By id first, then by name ignoring case. Each thing in Mira answers for one thing in the
/// file at most, so two "take meds" on one day stay two.
@MainActor
final class MiraMatches<T: PersistentModel> {
    enum Match {
        /// Not in Mira yet.
        case new
        /// Already in Mira, or in its Trash with this same id.
        case mira(T)
        /// The same thing as an earlier one in the file.
        case same(Int)
        /// Can't come in; the review says why.
        case left
    }

    private(set) var all: [Match] = []
    /// The Mira id each will have, for the ones the file gives an id.
    let ids: [UUID?]
    private var made: [Int: T] = [:]
    private let byRawID: [String: Int]
    private let byName: [String: [Int]]
    private let storeByID: [UUID: T]
    private let storeByName: [String: [T]]
    private let isLive: (T) -> Bool

    static func key(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    private static func plain(_ s: String) -> String { key(s.withoutLeadingEmoji) }

    /// - Parameters:
    ///   - merges: two with one name and no ids are one thing (an area, a person), not two (a task).
    ///   - rank: how well something in Mira with the same name fits, lowest first; nil when it isn't it.
    init(_ file: [(id: String?, name: String)], section: String, store: [T], id: (T) -> UUID, name: (T) -> String,
         isLive: @escaping (T) -> Bool, merges: Bool = true, left: Set<Int> = [], rank: (Int, T) -> Int? = { _, _ in 0 }) {
        self.isLive = isLive
        ids = file.map { MiraFileID.uuid($0.id, section: section, name: $0.name) }
        var rawIDs: [String: Int] = [:], names: [String: [Int]] = [:]
        for (i, f) in file.enumerated() where !left.contains(i) {
            if let raw = f.id.map(Self.key), rawIDs[raw] == nil { rawIDs[raw] = i }
            names[Self.key(f.name), default: []].append(i)
        }
        byRawID = rawIDs
        byName = names
        storeByID = Dictionary(store.map { (id($0), $0) }, uniquingKeysWith: { a, b in isLive(a) ? a : b })
        storeByName = Dictionary(grouping: store.filter(isLive)) { Self.key(name($0)) }

        var out: [Match?] = file.indices.map { left.contains($0) ? .left : nil }
        var claimed = Set<PersistentIdentifier>()
        var seen: [UUID: Int] = [:]
        for i in file.indices where out[i] == nil {
            guard let u = ids[i] else { continue }
            if let first = seen[u] { out[i] = .same(first); continue }
            seen[u] = i
            if let m = storeByID[u] { out[i] = .mira(m); claimed.insert(m.persistentModelID) }
        }
        var firstByName: [String: Int] = [:]
        for i in file.indices where out[i] == nil {
            let k = Self.key(file[i].name)
            let fits = (storeByName[k] ?? []).filter { !claimed.contains($0.persistentModelID) }
                .compactMap { m in rank(i, m).map { ($0, m) } }
            if let best = fits.min(by: { $0.0 < $1.0 }) {
                out[i] = .mira(best.1)
                claimed.insert(best.1.persistentModelID)
            }
            if merges {
                if let first = firstByName[k], out[i] == nil, file[i].id == nil { out[i] = .same(first) } else if firstByName[k] == nil { firstByName[k] = i }
            }
        }
        all = out.map { $0 ?? .new }
    }

    func made(_ i: Int, _ model: T) { made[i] = model }

    /// The thing itself: in Mira already, or made by this import. Nil while it's neither.
    func model(_ i: Int) -> T? {
        switch all[i] {
        case .new: made[i]
        case .mira(let m): m
        case .same(let j): model(j)
        case .left: nil
        }
    }

    enum Found { case file(Int), store(T) }

    /// What a link names: an id or a name, in the file first, then in Mira. "Health" finds
    /// "🏃 Health" when nothing is called just that.
    func find(_ ref: String) -> Found? {
        let k = Self.key(ref)
        guard !k.isEmpty else { return nil }
        if let i = byRawID[k] { return .file(i) }
        if let u = UUID(uuidString: k), let m = storeByID[u], isLive(m) { return .store(m) }
        if let i = byName[k]?.first { return .file(i) }
        if let m = storeByName[k]?.first { return .store(m) }
        let p = Self.plain(ref)
        let inFile = byName.filter { Self.plain($0.key) == p }.flatMap(\.value)
        if let i = inFile.min() { return .file(i) }
        return storeByName.first { Self.plain($0.key) == p }?.value.first.map { .store($0) }
    }

    func model(for ref: String?) -> T? {
        switch ref.flatMap(find) {
        case .file(let i): model(i)
        case .store(let m): m
        case nil: nil
        }
    }

    /// What a link names, only when it's in Mira already.
    func already(_ ref: String?) -> T? {
        switch ref.flatMap(find) {
        case .file(let i): if case .mira(let m) = resolved(i) { m } else { nil }
        case .store(let m): m
        case nil: nil
        }
    }

    func resolved(_ i: Int) -> Match { if case .same(let j) = all[i] { resolved(j) } else { all[i] } }
}

/// A thing's own things (a project's milestones, a collection's items) against what it holds in
/// Mira already.
enum MiraKid<M> { case have(M), trashed(M), new }

@MainActor
func matchKids<M: PersistentModel>(_ file: [(id: UUID?, name: String)], have: [M], id: (M) -> UUID, name: (M) -> String,
                                   isLive: (M) -> Bool) -> [MiraKid<M>] {
    guard !have.isEmpty else { return file.map { _ in .new } }
    let byID = Dictionary(have.map { (id($0), $0) }, uniquingKeysWith: { a, b in isLive(a) ? a : b })
    var out: [MiraKid<M>?] = file.map { f in f.id.flatMap { byID[$0] }.map { isLive($0) ? .have($0) : .trashed($0) } }
    var claimed = Set(out.compactMap { k -> PersistentIdentifier? in if case .have(let m) = k { m.persistentModelID } else { nil } })
    var byName = Dictionary(grouping: have.filter(isLive)) { name($0) }
    for i in file.indices where out[i] == nil {
        var left = byName[file[i].name] ?? []
        left.removeAll { claimed.contains($0.persistentModelID) }
        if let m = left.first { out[i] = .have(m); claimed.insert(m.persistentModelID) }
        byName[file[i].name] = left
    }
    return out.map { $0 ?? .new }
}
