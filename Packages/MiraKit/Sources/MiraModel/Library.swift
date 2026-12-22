import Foundation
import SwiftData
import MiraCore

/// A living widget: mood, water, steps, sleep, reading, a countdown or a custom tracker.
/// Trackers that read Apple Health store no logs; they read HealthKit when they draw.
@Model
public final class Tracker {
    public var id: UUID = UUID()
    public var kindRaw: String = TrackerKind.custom.rawValue
    public var name: String = ""
    public var unit: String?
    public var goal: Double?
    public var styleRaw: String = TrackerStyle.count.rawValue
    public var placementRaw: String = TrackerPlacement.today.rawValue
    public var readsHealth: Bool = false
    /// For countdowns.
    public var targetDayISO: String?
    /// For reading and watching trackers: the collection item it follows.
    public var itemID: UUID?
    public var sortOrder: Double = 0
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
    /// Everything else it's set to (a `TrackerConfig`), as JSON. nil reads as what `kind` implies.
    public var configData: Data?

    @Relationship(deleteRule: .cascade, inverse: \TrackerLog.tracker)
    public var logs: [TrackerLog]? = []

    public init(kind: TrackerKind, name: String, style: TrackerStyle, unit: String? = nil, goal: Double? = nil) {
        self.kindRaw = kind.rawValue
        self.name = name
        self.styleRaw = style.rawValue
        self.unit = unit
        self.goal = goal
    }
}

extension Tracker {
    public var kind: TrackerKind {
        get { TrackerKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }

    public var style: TrackerStyle {
        get { TrackerStyle(rawValue: styleRaw) ?? .count }
        set { styleRaw = newValue.rawValue }
    }

    public var placement: TrackerPlacement {
        get { TrackerPlacement(rawValue: placementRaw) ?? .today }
        set { placementRaw = newValue.rawValue }
    }

    public var targetDay: LocalDay? {
        get { targetDayISO.flatMap(LocalDay.init(iso:)) }
        set { targetDayISO = newValue?.iso }
    }

    /// Its settings. A tracker from before version 2 reads as what its kind always meant.
    public var config: TrackerConfig {
        get { BlobCoding.decode(TrackerConfig.self, from: configData) ?? Self.implied(kind: kind, style: style, targetDayISO: targetDayISO) }
        set { configData = BlobCoding.encode(newValue) }
    }

    public var mode: TrackerMode { config.resolvedMode }

    /// What the built-in trackers are, in the new terms.
    public static func implied(kind: TrackerKind, style: TrackerStyle, targetDayISO: String?) -> TrackerConfig {
        var c = TrackerConfig()
        switch kind {
        case .mood: c.mode = .check; c.check = .faces
        case .water: c.mode = .check; c.check = .count
        case .steps: c.mode = .check; c.check = .health; c.healthMetric = "steps"
        case .sleep: c.mode = .check; c.check = .health; c.healthMetric = "sleepMinutes"
        case .mindful: c.mode = .check; c.check = .health; c.healthMetric = "mindfulMinutes"
        case .reading: c.mode = .thing; c.itemType = .book
        case .watching: c.mode = .thing; c.itemType = .show
        case .countdown: c.mode = .number; c.number = .until; c.dayISO = targetDayISO
        case .custom:
            switch style {
            case .faces: c.mode = .check; c.check = .faces
            case .scale: c.mode = .check; c.check = .scale
            case .yesNo: c.mode = .check; c.check = .yesNo
            case .count: c.mode = .check; c.check = .count
            case .number: c.mode = .number; c.number = .total
            }
        }
        return c
    }

    public func total(on day: LocalDay) -> Double {
        (logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }.reduce(0) { $0 + $1.value }
    }

    /// The latest value logged on `day`, for trackers where only the last pick counts (mood).
    public func latest(on day: LocalDay) -> TrackerLog? {
        (logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }.max { $0.createdAt < $1.createdAt }
    }
}

@Model
public final class TrackerLog {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    public var value: Double = 0
    /// For mood: the word picked, such as "calm".
    public var label: String?
    /// A few words with the log ("finished it on the train").
    public var note: String?
    public var createdAt: Date = Date()
    public var deletedAt: Date?
    public var tracker: Tracker?

    public init(day: LocalDay, value: Double, label: String? = nil, tracker: Tracker) {
        self.dayISO = day.iso
        self.value = value
        self.label = label
        self.tracker = tracker
    }
}

/// Person pages are queries over the entries tagged with them.
@Model
public final class Person {
    public var id: UUID = UUID()
    public var name: String = ""
    public var about: String = ""
    public var birthdayData: Data?
    /// Only the one contact the user picked is read from Contacts.
    public var contactID: String?
    /// Where she put them in People (V7).
    public var sortOrder: Double = 0
    public var createdAt: Date = Date()
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

    @Relationship(deleteRule: .nullify, inverse: \Entry.people)
    public var entries: [Entry]? = []

    public init(name: String, about: String = "", birthday: MonthDay? = nil) {
        self.name = name
        self.about = about
        self.birthdayData = BlobCoding.encode(birthday)
    }
}

extension Entry {
    /// The people on it who aren't deleted: a person in Trash isn't shown, edited or exported.
    public var livePeople: [Person] { (people ?? []).filter { $0.deletedAt == nil } }
}

extension Person {
    public var birthday: MonthDay? {
        get { BlobCoding.decode(MonthDay.self, from: birthdayData) }
        set { birthdayData = BlobCoding.encode(newValue) }
    }
}

/// A library of things: books, shows, films, games, recipes, places.
/// Named `LibraryCollection` because `Collection` is taken by the Swift standard library.
@Model
public final class LibraryCollection {
    public var id: UUID = UUID()
    public var title: String = ""
    public var styleRaw: String = CollectionStyle.shelf.rawValue
    /// Statuses from before version 3; read only to turn them into tags. Not shown.
    public var statuses: [String] = ["want to", "in progress", "finished"]
    /// Her tags for its things, in the order she lists them. An item can have several.
    public var tags: [String] = []
    /// The tag Mira adds when she starts tracking one ("Reading"). Nil: Mira adds nothing.
    public var startTag: String?
    /// The tag Mira adds when she says it's finished ("Completed"), taking the start tag off.
    public var finishTag: String?
    public var sortOrder: Double = 0
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
    /// The catalogue it looks things up in (`CollectionSource`); nil reads as a photo list.
    public var sourceRaw: String?
    /// What its items are (`ItemType`), so trackers count them right.
    public var itemTypeRaw: String?

    @Relationship(deleteRule: .cascade, inverse: \CollectionItem.collection)
    public var items: [CollectionItem]? = []

    public init(title: String, style: CollectionStyle, statuses: [String]? = nil) {
        self.title = title
        self.styleRaw = style.rawValue
        if let statuses { self.statuses = statuses }
    }
}

extension LibraryCollection {
    public var style: CollectionStyle {
        get { CollectionStyle(rawValue: styleRaw) ?? .shelf }
        set { styleRaw = newValue.rawValue }
    }

    /// Its catalogue. One from before version 2 that wasn't filled in yet reads from its name,
    /// then its look.
    public var source: CollectionSource {
        get { sourceRaw.flatMap(CollectionSource.init(rawValue:)) ?? implied.source }
        set { sourceRaw = newValue.rawValue }
    }

    public var itemType: ItemType {
        get { itemTypeRaw.flatMap(ItemType.init(rawValue:)) ?? (sourceRaw == nil ? implied.type : source.defaultType) }
        set { itemTypeRaw = newValue.rawValue }
    }

    private var implied: SourceMatch { SourceMatcher.match(title) ?? SourceMatcher.byStyle(style) }
}

extension CollectionItem {
    public var itemType: ItemType {
        get { itemTypeRaw.flatMap(ItemType.init(rawValue:)) ?? collection?.itemType ?? .other }
        set { itemTypeRaw = newValue.rawValue }
    }

    /// Done: it has the collection's finish tag.
    public var isDone: Bool {
        guard let f = collection?.finishTag, !f.isEmpty else { return false }
        return tags.contains(f)
    }
    /// Under way: it has the collection's start tag and not the finish one.
    public var isStarted: Bool {
        guard let s = collection?.startTag, !s.isEmpty else { return false }
        return tags.contains(s) && !isDone
    }

    /// The tag words that mean she set it aside.
    public static let setAsideWords: Set<String> = ["stopped", "did not finish", "dnf", "gave away", "dropped", "abandoned", "on hold"]

    /// Set aside: tagged Stopped, Did not finish, Gave away, Dropped or Abandoned.
    public var isSetAside: Bool { tags.contains { Self.setAsideWords.contains($0.lowercased()) } }

    /// Not started and not finished, in a collection that has a start tag.
    public var isWaiting: Bool { collection?.startTag != nil && !isStarted && !isDone && !isSetAside }

    /// The order on a shelf: under way first, then finished, then waiting, then set aside;
    /// her own order inside each.
    public static func shelfOrder(_ items: [CollectionItem]) -> [CollectionItem] {
        func rank(_ i: CollectionItem) -> Int { i.isStarted ? 0 : i.isDone ? 1 : i.isSetAside ? 3 : 2 }
        return items.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}

@Model
public final class CollectionItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var creator: String?
    public var status: String = ""
    public var rating: Int?
    public var tags: [String] = []
    public var note: String = ""
    /// Where she put it in its collection (V7).
    public var sortOrder: Double = 0
    public var startedAt: Date?
    public var finishedAt: Date?
    /// A key for the cover cached on disk (books come from Open Library). Never the image itself.
    public var coverRef: String?
    public var createdAt: Date = Date()
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
    /// The catalogue's own id ("/works/OL45883W", "tmdb:tv:1396").
    public var sourceID: String?
    /// What it is (`ItemType`); nil reads as its collection's type.
    public var itemTypeRaw: String?
    /// How long it is, when the catalogue knows: pages, episodes or chapters.
    public var total: Double?
    /// A film's runtime in minutes.
    public var runtime: Int?
    public var year: Int?
    /// Where it came from (a recipe or any link).
    public var link: String?
    /// Her own photo, for a photo list. Synced as an asset, not inline.
    @Attribute(.externalStorage) public var photo: Data?

    public var collection: LibraryCollection?

    public init(title: String, creator: String? = nil, status: String, collection: LibraryCollection) {
        self.title = title
        self.creator = creator
        self.status = status
        self.collection = collection
    }
}

/// One notebook page.
@Model
public final class Page {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    /// PKDrawing data. Kept out of the main table and synced as a CloudKit asset.
    @Attribute(.externalStorage) public var drawing: Data?
    public var typedText: String?
    public var parsedAt: Date?
    public var paper: String = "dot"
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

    @Relationship(deleteRule: .cascade, inverse: \CaptureLine.page)
    public var lines: [CaptureLine]? = []

    public init(day: LocalDay) {
        self.dayISO = day.iso
    }
}

/// Links a written line to what it became, so Mira's marks can show on the page.
@Model
public final class CaptureLine {
    public var id: UUID = UUID()
    public var text: String = ""
    public var boundsData: Data?
    public var confidence: Double = 1
    /// Mira's pencil mark beside the line, such as "petco is on your walk".
    public var mark: String = ""
    public var order: Int = 0
    public var page: Page?
    public var entry: Entry?

    public init(text: String, order: Int, confidence: Double = 1, page: Page? = nil) {
        self.text = text
        self.order = order
        self.confidence = confidence
        self.page = page
    }
}

extension CaptureLine {
    public var bounds: LineBounds? {
        get { BlobCoding.decode(LineBounds.self, from: boundsData) }
        set { boundsData = BlobCoding.encode(newValue) }
    }
}
