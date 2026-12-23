import Foundation
import SwiftData
import MiraCore
import MiraModel

/// Something picked to track: an item already in the library, or one found in a catalogue.
public struct ThingPick: Sendable {
    public var itemID: UUID?
    public var title: String
    public var creator: String?
    public var type: ItemType
    public var sourceID: String?
    public var coverRef: String?
    public var total: Double?
    public var runtime: Int?
    /// A link it came from (a recipe, any page), and that page's picture.
    public var link: String?
    public var photo: Data?
    public var year: Int?

    public init(itemID: UUID? = nil, title: String, creator: String? = nil, type: ItemType,
                sourceID: String? = nil, coverRef: String? = nil, total: Double? = nil, runtime: Int? = nil,
                link: String? = nil, photo: Data? = nil, year: Int? = nil) {
        self.itemID = itemID; self.title = title; self.creator = creator; self.type = type
        self.sourceID = sourceID; self.coverRef = coverRef; self.total = total; self.runtime = runtime
        self.link = link; self.photo = photo; self.year = year
    }
}

extension Queries {
    /// The collection a type of thing belongs in: one holding that type, or one whose catalogue
    /// brings it (so an anime finds "Anime & manga").
    public func collection(for type: ItemType) -> LibraryCollection? {
        let all = collections()
        // The same catalogue isn't enough: TMDB fills both Shows and Films, so a film never
        // lands in a collection that says it holds something else (Dec 19: Endgame in Shows).
        return all.first { $0.itemType == type }
            ?? all.first { c in SourceMatcher.match(c.title)?.type == type }
            ?? all.first { $0.source != .photoList && $0.itemType == .other && $0.source == SourceMatcher.match(type.plural)?.source }
    }

    /// The item a thing tracker follows.
    public func item(of tracker: Tracker) -> CollectionItem? {
        tracker.itemID.flatMap { collectionItem(id: $0) }
    }

    /// Whether "Mark as finished?" is waiting for her on this tracker: it reached the end, the
    /// item isn't done, and she hasn't answered yet.
    public func asksToFinish(_ tracker: Tracker, through day: LocalDay) -> Bool {
        guard let item = item(of: tracker) else { return false }
        return ThingRules.shouldAskToFinish(type: item.itemType, total: item.total ?? tracker.config.copy?.total ?? tracker.goal,
                                            logged: reached(tracker, through: day),
                                            isDone: item.isDone, alreadyAsked: tracker.config.askedToFinish == true)
    }
}

extension Commands {
    // MARK: Making and arranging trackers

    /// A new tracker after the others, set up as she chose.
    public func addTracker(name: String, config: TrackerConfig, unit: String? = nil, goal: Double? = nil,
                           kind: TrackerKind = .custom) throws -> (Tracker, Undo) {
        let t = try makeTracker(name: name, config: config, unit: unit, goal: goal, kind: kind)
        persist()
        // Undoing an add takes it away for good: a tracker that never was isn't kept in Trash.
        return (t, Undo("Added \(t.name)") { [self] in
            self.context.delete(t)
            self.persist()
        })
    }

    /// Changes a tracker's name and settings. Its history stays.
    public func update(_ tracker: Tracker, name: String, config: TrackerConfig, unit: String?, goal: Double?) throws -> Undo {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { throw DomainError.emptyTitle }
        let before = (tracker.name, tracker.configData, tracker.unit, tracker.goal, tracker.styleRaw, tracker.readsHealth, tracker.targetDayISO)
        tracker.name = n
        tracker.config = config
        tracker.unit = unit
        tracker.goal = goal
        tracker.style = Self.style(for: config)
        tracker.readsHealth = config.check == .health || config.from == .health
        tracker.targetDayISO = config.number == .until ? config.dayISO : tracker.targetDayISO
        persist()
        return Undo("Saved") { [self] in
            (tracker.name, tracker.configData, tracker.unit, tracker.goal, tracker.styleRaw, tracker.readsHealth, tracker.targetDayISO) = before
            self.persist()
        }
    }

    /// Puts trackers in this order.
    public func reorder(_ trackers: [Tracker]) -> Undo {
        let before = trackers.map { ($0, $0.sortOrder) }
        for (i, t) in trackers.enumerated() { t.sortOrder = Double(i + 1) }
        persist()
        return Undo("Moved") { [self] in
            for (t, o) in before { t.sortOrder = o }
            self.persist()
        }
    }

    private func persist() { try? context.save() }

    static func style(for c: TrackerConfig) -> TrackerStyle {
        switch c.resolvedMode {
        case .check:
            switch c.check ?? .yesNo {
            case .faces: .faces
            case .scale: .scale
            case .yesNo: .yesNo
            case .count: .count
            case .health: .number
            }
        case .number, .thing, .words, .place: .number
        }
    }

    // MARK: Things

    /// Tracks a thing. One that isn't in the library yet is added quietly to the matching
    /// collection (made if there is none), so the library stays the single list; one she
    /// wanted to start moves to in progress.
    public func trackThing(_ pick: ThingPick, name: String? = nil, setup: ThingSetup = ThingSetup()) throws -> (Tracker, CollectionItem, Undo) {
        let q = Queries(context)
        var undos: [Undo] = []
        let item: CollectionItem
        if let id = pick.itemID, let existing = q.collectionItem(id: id) {
            item = existing
        } else {
            let collection: LibraryCollection
            if let c = q.collection(for: pick.type) {
                collection = c
            } else {
                let title = pick.type.plural.prefix(1).uppercased() + pick.type.plural.dropFirst()
                let match = SourceMatcher.match(pick.type.plural) ?? SourceMatch(.photoList, pick.type)
                let (c, u) = try addCollection(title: String(title), source: match.source, type: pick.type)
                collection = c
                undos.append(u)
            }
            let (i, u) = try addItem(from: pick, to: collection)
            item = i
            undos.append(u)
        }
        var config = TrackerConfig(mode: .thing)
        config.itemType = item.itemType
        if let total = setup.total, item.total == nil { item.total = total }
        config.startAt = setup.startAt.flatMap { $0 > 0 ? $0 : nil }
        config.tile = setup.tile == .widget ? nil : setup.tile
        config.dailyGoal = setup.dailyGoal
        config.finishBy = setup.finishBy
        config.itemSince = Date()
        config.copy = ThingCopy(title: item.title, creator: item.creator, coverRef: item.coverRef, type: item.itemType,
                                total: item.total, reached: config.startAt)
        let unit = ThingUnit.of(item.itemType)
        let (t, u) = try addTracker(name: name?.isEmpty == false ? name! : item.title, config: config,
                                    unit: unit.unit, goal: item.total,
                                    kind: item.itemType == .book ? .reading : [.show, .anime].contains(item.itemType) ? .watching : .custom)
        t.itemID = item.id
        undos.append(u)
        if let next = ThingRules.tagsOnStart(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
            undos.append(setTags(item, next))
        }
        persist()
        let all = undos
        return (t, item, Undo("Tracking \(item.title)") {
            for u in all.reversed() { try u.revert() }
        })
    }

    /// Logs today's pages, episodes or a yes. `askToFinish` is true once, when the log reaches
    /// the end of the thing (or a film is watched) and it isn't marked done yet.
    public func logThing(_ tracker: Tracker, amount: Double, on day: LocalDay, note: String? = nil) -> (undo: Undo, askToFinish: Bool) {
        let q = Queries(context)
        let log = TrackerLog(day: day, value: amount, tracker: tracker)
        log.note = note?.isEmpty == true ? nil : note
        context.insert(log)
        var statusUndo: Undo?
        let item = q.item(of: tracker)
        if let item, let next = ThingRules.tagsOnStart(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
            statusUndo = setTags(item, next)
        }
        persist()
        // Trackers from before version 2 kept the length as their goal.
        refreshCopy(tracker, through: day)
        let ask = q.asksToFinish(tracker, through: day)
        return (Undo("Logged") { [self] in
            try statusUndo?.revert()
            self.context.delete(log)
            self.persist()
        }, ask)
    }

    /// Her answer to "Mark as finished?". Either way Mira won't ask again for this tracker.
    public func answerFinish(_ tracker: Tracker, finished: Bool) -> Undo {
        let configBefore = tracker.configData
        var c = tracker.config
        c.askedToFinish = true
        tracker.config = c
        var statusUndo: Undo?
        if finished, let item = Queries(context).item(of: tracker),
           let done = ThingRules.tagsOnFinish(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
            statusUndo = setTags(item, done)
        }
        persist()
        return Undo(finished ? "Marked as finished" : "Kept going") { [self] in
            try statusUndo?.revert()
            tracker.configData = configBefore
            self.persist()
        }
    }

    // MARK: Collections with a source

    /// One thing from a catalogue match, a link or a name, made the same way from the Library
    /// and from Today's tracker flow: its type, length, year, link and (small) photo.
    public func addItem(from pick: ThingPick, to collection: LibraryCollection) throws -> (CollectionItem, Undo) {
        let (i, u) = try addItem(pick.title, creator: pick.creator, to: collection, coverRef: pick.coverRef)
        i.sourceID = pick.sourceID
        i.itemType = pick.type
        i.total = pick.total
        i.runtime = pick.runtime
        i.year = pick.year
        i.link = pick.link
        i.photo = pick.photo.flatMap { PhotoShrink.shrink($0) }
        persist()
        return (i, u)
    }

    /// A collection that looks things up in `source` (a photo list when there's none), in
    /// `style` or the source's own look.
    public func addCollection(title: String, source: CollectionSource, type: ItemType? = nil, style: CollectionStyle? = nil,
                              tags: [String]? = nil, smart: (start: String?, finish: String?)? = nil) throws -> (LibraryCollection, Undo) {
        let c = try makeCollection(title: title, source: source, type: type, style: style, tags: tags, smart: smart)
        persist()
        return (c, Undo("\(c.title) created") { [self] in
            context.delete(c)
            persist()
        })
    }

    /// Adds a photo-list item: her photo with its name, and the link it came from. The photo is
    /// kept small (PhotoShrink.shrink).
    public func addPhotoItem(_ title: String, photo: Data?, link: String? = nil, to collection: LibraryCollection) throws -> (CollectionItem, Undo) {
        let (i, u) = try addItem(title, to: collection)
        i.photo = photo.flatMap { PhotoShrink.shrink($0) }
        let l = link?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        i.link = l.isEmpty ? nil : l
        persist()
        return (i, u)
    }
}

// MARK: - Values she doesn't type

/// Where a tracker's value comes from when it isn't her own logs.
public enum ReadOnlySource: String, Sendable {
    case health, calendar
    /// The small note on the tile.
    public var note: String { self == .health ? "From Apple Health" : "From your calendar" }
}

extension Tracker {
    /// Apple Health or the calendar, when the value is read from there. Such a tracker shows
    /// the live value and never a +N, a stepper or tap-to-log (Dec 18: "+1,500" on Steps did
    /// nothing, because Health had the steps).
    public var readOnlySource: ReadOnlySource? {
        let c = config
        if c.resolvedFrom == .calendar { return .calendar }
        if readsHealth || c.resolvedFrom == .health || (c.resolvedMode == .check && c.check == .health) { return .health }
        return nil
    }

    /// True when she logs it herself.
    public var takesManualLogs: Bool { readOnlySource == nil }
}

// MARK: - A day's total (build 13, spec 1.9)

extension Queries {
    /// What was logged on `day` itself: the number "set a day's total" shows and replaces. For a
    /// running total it's that day's share, not the total so far.
    public func dayTotal(of tracker: Tracker, on day: LocalDay) -> Double { tracker.total(on: day) }

    /// Whether a tracker's day can be set by typing: a number she logs herself (a total, a goal, a
    /// count, typed sleep), not Apple Health or the calendar, not a book or show (pages go through
    /// "where did you stop"), not a face, a scale or a yes/no.
    public func takesDayTotal(_ tracker: Tracker) -> Bool {
        guard tracker.takesManualLogs else { return false }
        let c = tracker.config
        switch tracker.kind {
        case .water, .steps, .sleep, .mindful: return true
        case .mood, .reading, .watching, .countdown: return false
        case .custom:
            if c.resolvedMode == .check { return c.check == .count }
            return c.resolvedMode == .number && c.resolvedFrom == .typed && [.goal, .total].contains(c.number ?? .total)
        }
    }
}

extension Commands {
    /// Sets a day's total for a number tracker: the day's logs are replaced by one of `total`, or
    /// none for 0. Undo brings the old ones back. Nil when nothing changes or Mira reads the value
    /// (Apple Health, the calendar). A negative total is refused.
    public func setTotal(_ tracker: Tracker, on day: LocalDay, to total: Double) throws -> Undo? {
        guard total >= 0, total.isFinite else { throw DomainError.invalidAmount }
        guard tracker.takesManualLogs else { return nil }
        let old = (tracker.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }
        guard old.reduce(0, { $0 + $1.value }) != total else { return nil }
        let now = Date()
        for l in old { l.deletedAt = now }
        var made: TrackerLog?
        if total > 0 {
            let log = TrackerLog(day: day, value: total, tracker: tracker)
            context.insert(log)
            made = log
        }
        persist()
        return Undo("Total set") { [self] in
            if let made { self.context.delete(made) }
            for l in old { l.deletedAt = nil }
            self.persist()
        }
    }
}
