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
        (["film", "movie", "cinema", "letterboxd"], SourceMatch(.tmdb, .film)),
        (["show", "tv", "series", "watchlist", "watch list", "watching", "drama", "sitcom", "documentar"], SourceMatch(.tmdb, .show)),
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
