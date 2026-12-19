import Foundation

/// What a collection item is. It decides how a tracker counts it (pages, episodes, chapters).
public enum ItemType: String, Codable, Sendable, CaseIterable {
    case book, show, film, anime, manga, podcast, audiobook, music, game, art, recipe, other

    /// The plain word, for "Track something from your books?".
    public var plural: String {
        switch self {
        case .book: "books"
        case .show: "shows"
        case .film: "films"
        case .anime: "anime"
        case .manga: "manga"
        case .podcast: "podcasts"
        case .audiobook: "audiobooks"
        case .music: "music"
        case .game: "games"
        case .art: "art"
        case .recipe: "recipes"
        case .other: "things"
        }
    }
}

/// Where a collection looks things up. Each is a free catalogue Nebula also uses (Spotify left
/// out); `photoList` is her own photo with its name underneath, for anything without one.
public enum CollectionSource: String, Codable, Sendable, CaseIterable {
    case openLibrary, tmdb, aniList, iTunes, appleMusic, wikipediaGames, artInstitute, recipes, photoList

    /// The catalogue's name, as the source picker shows it.
    public var label: String {
        switch self {
        case .openLibrary: "Open Library"
        case .tmdb: "TMDB"
        case .aniList: "AniList"
        case .iTunes: "Apple Podcasts and Books"
        case .appleMusic: "Apple Music"
        case .wikipediaGames: "Wikipedia"
        case .artInstitute: "Art Institute of Chicago"
        case .recipes: "Recipe links"
        case .photoList: "Your photos"
        }
    }

    /// What it finds, in plain words.
    public var finds: String {
        switch self {
        case .openLibrary: "Books, with covers and page counts"
        case .tmdb: "Shows and films, with posters"
        case .aniList: "Anime and manga"
        case .iTunes: "Podcasts and audiobooks"
        case .appleMusic: "Albums and songs"
        case .wikipediaGames: "Video games"
        case .artInstitute: "Paintings and artworks"
        case .recipes: "Paste a recipe link and Mira fills in the rest"
        case .photoList: "Your own photo, with its name underneath"
        }
    }

    /// The item type a new item from here starts as. TMDB and AniList say per result.
    public var defaultType: ItemType {
        switch self {
        case .openLibrary: .book
        case .tmdb: .show
        case .aniList: .anime
        case .iTunes: .podcast
        case .appleMusic: .music
        case .wikipediaGames: .game
        case .artInstitute: .art
        case .recipes: .recipe
        case .photoList: .other
        }
    }

    /// The collection style that suits it (covers on a shelf, posters, boxes, cards).
    public var style: CollectionStyle {
        switch self {
        case .openLibrary, .iTunes: .shelf
        case .tmdb, .aniList, .artInstitute: .poster
        case .wikipediaGames: .box
        case .appleMusic: .record
        case .recipes: .card
        case .photoList: .stamp
        }
    }
}

/// An item's title as written and as looked up. astrid keeps emoji on her titles
/// ("🎓 A Novel — Its Author"): they stay on what's shown, but a catalogue search and matching
/// use the words alone, and "Title — Author" splits into title and creator.
public enum ThingTitle {
    /// The title without its leading emoji and the spaces after them.
    public static func lookup(_ title: String) -> String {
        var s = Substring(title.trimmingCharacters(in: .whitespacesAndNewlines))
        while let c = s.first, isEmoji(c) || c.isWhitespace { s = s.dropFirst() }
        return String(s)
    }

    static func isEmoji(_ c: Character) -> Bool {
        guard let first = c.unicodeScalars.first else { return false }
        if c.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation }) { return true }
        // Text-style emoji (☀︎, ♥) are emoji above plain ASCII; digits and # are not.
        return first.properties.isEmoji && first.value > 0x7F
    }

    /// Item types whose things have a creator: an author, director, artist or maker.
    public static func hasCreator(_ type: ItemType) -> Bool {
        switch type {
        case .book, .audiobook, .manga, .music, .art, .podcast, .film, .game, .other: true
        case .show, .anime, .recipe: false
        }
    }

    /// "Title — Author" (or " – ", " - ") as title and creator, for things that have creators.
    /// The shown title keeps any emoji it had.
    public static func split(_ title: String, type: ItemType) -> (title: String, creator: String?) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hasCreator(type) else { return (t, nil) }
        for sep in [" — ", " – ", " - "] {
            guard let r = t.range(of: sep) else { continue }
            let head = t[..<r.lowerBound].trimmingCharacters(in: .whitespaces)
            let tail = t[r.upperBound...].trimmingCharacters(in: .whitespaces)
            if !lookup(head).isEmpty, !tail.isEmpty { return (head, tail) }
        }
        return (t, nil)
    }
}

/// A source matched to what she typed, and the item type it brings.
public struct SourceMatch: Equatable, Sendable {
    public var source: CollectionSource
    public var type: ItemType
    public init(_ source: CollectionSource, _ type: ItemType) { self.source = source; self.type = type }
}

/// Matches a collection's name to the one catalogue for it. "Books" offers Open Library and
/// nothing else; a name with no catalogue ("Rocks") becomes a photo list.
public enum SourceMatcher {
    /// Words, most specific first: "anime" before "show", "audiobook" before "book",
    /// "board game" before "game".
    static let table: [(words: [String], match: SourceMatch?)] = [
        (["board game", "boardgame", "card game", "tabletop", "puzzle", "lego"], nil),
        (["audiobook", "audio book", "audible"], SourceMatch(.iTunes, .audiobook)),
        (["anime"], SourceMatch(.aniList, .anime)),
        (["manga", "manhwa", "webtoon"], SourceMatch(.aniList, .manga)),
        (["podcast"], SourceMatch(.iTunes, .podcast)),
        (["book", "novel", "reading", "read", "tbr", "library", "comic", "poetry", "memoir"], SourceMatch(.openLibrary, .book)),
        (["film", "movie", "cinema", "cinephile", "film club", "letterboxd"], SourceMatch(.tmdb, .film)),
        (["show", "tv", "series", "watching", "drama", "sitcom", "documentar"], SourceMatch(.tmdb, .show)),
        // A watch list that says nothing more is films; "anime watch list" and "TV watchlist"
        // match their more specific word above first.
        (["watchlist", "watch list"], SourceMatch(.tmdb, .film)),
        (["video game", "game", "gaming", "playstation", "xbox", "nintendo", "switch", "steam"], SourceMatch(.wikipediaGames, .game)),
        (["album", "music", "song", "vinyl", "record", "playlist"], SourceMatch(.appleMusic, .music)),
        (["art", "painting", "museum", "gallery", "artwork"], SourceMatch(.artInstitute, .art)),
        (["recipe", "cooking", "baking", "food", "meal", "dish", "dessert", "cookbook"], SourceMatch(.recipes, .recipe)),
    ]

    /// The one source for this name, or nil for a photo list.
    public static func match(_ name: String) -> SourceMatch? {
        let n = " " + name.lowercased().replacingOccurrences(of: "&", with: " and ")
            .map { $0.isLetter || $0.isNumber ? $0 : " " }.reduce(into: "") { $0.append($1) } + " "
        for row in table {
            for w in row.words where contains(n, w) { return row.match }
        }
        return nil
    }

    /// A collection whose name says nothing is known by its look: a shelf holds books.
    public static func byStyle(_ style: CollectionStyle) -> SourceMatch {
        switch style {
        case .shelf: SourceMatch(.openLibrary, .book)
        case .poster: SourceMatch(.tmdb, .show)
        case .box: SourceMatch(.wikipediaGames, .game)
        case .record: SourceMatch(.appleMusic, .music)
        case .card: SourceMatch(.recipes, .recipe)
        case .stamp: SourceMatch(.photoList, .other)
        }
    }

    /// For a list whose name says it holds things ("Films to see", "Board games"): its source,
    /// or a photo list for things with no catalogue. Nil when the name names no kind of thing,
    /// and for plain lists such as groceries, packing or errands, which stay lists.
    public static func thingsMatch(_ name: String) -> SourceMatch? {
        let n = " " + name.lowercased().replacingOccurrences(of: "&", with: " and ")
            .map { $0.isLetter || $0.isNumber ? $0 : " " }.reduce(into: "") { $0.append($1) } + " "
        let plain = ["grocery", "groceries", "shopping", "to do", "todo", "packing", "pack", "errand", "chore",
                     "checklist", "check list", "supplies", "meal plan", "meal prep"]
        if plain.contains(where: { contains(n, $0) }) { return nil }
        for row in table {
            for w in row.words where contains(n, w) { return row.match ?? SourceMatch(.photoList, .other) }
        }
        return nil
    }

    /// The source, falling back to a photo list.
    public static func source(for name: String) -> SourceMatch {
        match(name) ?? SourceMatch(.photoList, .other)
    }

    /// Whole words only, with a plural s: "art" matches "art" and "arts", never "party";
    /// "documentar" (a stem) matches "documentary" and "documentaries".
    static func contains(_ text: String, _ word: String) -> Bool {
        if word.hasSuffix("documentar") { return text.contains(" " + word) }
        return text.contains(" \(word) ") || text.contains(" \(word)s ") || text.contains(" \(word)es ")
    }
}

/// Her own tags for a collection's things (Dec 18: tags, not statuses). An item can have
/// several: a book can be To be read and Want to buy at once. Two of them can be "smart":
/// Mira adds the start tag when tracking starts and the finish tag when she says it's done.
public enum CollectionTags {
    /// Tags to tap and add, in the collection's own words.
    public static func suggestions(for type: ItemType) -> [String] {
        switch type {
        case .book, .audiobook: ["To be read", "Reading", "Completed", "Want to buy", "Gave away", "Did not finish", "Favourite"]
        case .show, .anime: ["Want to watch", "Watching", "Watched", "Stopped", "Favourite"]
        case .film: ["Want to watch", "Watched", "Favourite", "Rewatch", "Own it"]
        case .manga: ["To be read", "Reading", "Completed", "Did not finish", "Favourite"]
        case .game: ["Want to play", "Playing", "Played", "Own it", "Stopped", "Favourite"]
        case .music, .podcast: ["Want to hear", "Listening", "Loved", "Own it"]
        case .recipe: ["Want to try", "Made it", "Favourite", "Weeknight"]
        case .art: ["Want to see", "Seen", "Favourite"]
        case .other: ["Want", "Have", "Favourite", "Gave away"]
        }
    }

    /// What a new collection starts with: a small set she can rename or remove.
    public static func starter(for type: ItemType) -> [String] {
        switch type {
        case .film: ["Want to watch", "Watched"]
        case .recipe: ["Want to try", "Made it"]
        case .other: ["Want", "Have"]
        default: Array(suggestions(for: type).prefix(3))
        }
    }

    /// Mira's guess at the tag for "started": Reading, Watching, Playing…
    public static func guessStart(_ tags: [String]) -> String? {
        let words = ["reading", "watching", "playing", "listening", "in progress", "started", "trying", "doing", "current"]
        return tags.first { t in words.contains { t.lowercased().contains($0) } }
    }

    /// Mira's guess at the tag for "finished": Completed, Read, Watched, Played…
    public static func guessFinish(_ tags: [String]) -> String? {
        let exact = ["read", "watched", "played", "seen", "made it", "been", "loved", "done", "finished", "completed", "complete"]
        return tags.first { exact.contains($0.lowercased()) }
            ?? tags.first { t in ["complete", "finish", "done"].contains { t.lowercased().contains($0) } }
    }

    /// The plain words for a status from before tags ("want to", "in progress", "finished",
    /// "dropped"); her own words stay as she wrote them.
    public static func word(forStatus status: String, type: ItemType) -> String {
        let s = status.trimmingCharacters(in: .whitespaces)
        let table: [String: String]
        switch type {
        case .book, .audiobook, .manga: table = ["want to": "To be read", "in progress": "Reading", "finished": "Completed", "dropped": "Did not finish"]
        case .show, .anime: table = ["want to": "Want to watch", "in progress": "Watching", "finished": "Watched", "dropped": "Stopped"]
        case .film: table = ["want to": "Want to watch", "in progress": "Watching", "finished": "Watched", "dropped": "Stopped"]
        case .game: table = ["want to": "Want to play", "in progress": "Playing", "finished": "Played", "dropped": "Stopped"]
        case .music, .podcast: table = ["want to": "Want to hear", "in progress": "Listening", "finished": "Loved", "dropped": "Stopped"]
        case .recipe: table = ["want to": "Want to try", "in progress": "Trying", "finished": "Made it", "dropped": "Stopped"]
        case .art: table = ["want to": "Want to see", "in progress": "Seeing", "finished": "Seen", "dropped": "Stopped"]
        case .other: table = ["want to": "Want", "in progress": "In progress", "finished": "Done", "dropped": "Stopped"]
        }
        if let w = table[s.lowercased()] { return w }
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}
