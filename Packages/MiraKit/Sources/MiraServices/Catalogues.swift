import Foundation
import MiraCore
#if canImport(LinkPresentation)
import LinkPresentation
#endif

/// One result from a catalogue, ready to add to a collection or track.
public struct CatalogueMatch: Identifiable, Sendable, Equatable {
    public var id: String { sourceID }
    /// The catalogue's own id, with its prefix ("ol:/works/OL1W", "tmdb:tv:1396", "anilist:154587").
    public var sourceID: String
    public var title: String
    /// Author, artist, studio or platform.
    public var creator: String?
    public var year: Int?
    /// Stored on the item: "ol:<id>" for Open Library, "url:<https…>" for the rest.
    public var coverRef: String?
    public var type: ItemType
    /// Pages, episodes or chapters, when the catalogue says.
    public var total: Double?
    public var runtime: Int?
    public var link: String?

    public init(sourceID: String, title: String, creator: String? = nil, year: Int? = nil, coverRef: String? = nil,
                type: ItemType, total: Double? = nil, runtime: Int? = nil, link: String? = nil) {
        self.sourceID = sourceID; self.title = title; self.creator = creator; self.year = year
        self.coverRef = coverRef; self.type = type; self.total = total; self.runtime = runtime; self.link = link
    }

    /// "Ursula K. Le Guin · 1969".
    public var byline: String {
        [creator, year.map(String.init)].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Searches the free catalogues Nebula uses (no Spotify). Each call is one plain request; a
/// failure or no network gives no results, never an error on screen.
public struct Catalogues: Sendable {
    public var session: URLSession
    /// The TMDB key from the build (MIRA_TMDB_KEY), empty when there isn't one.
    public var tmdbKey: String

    public init(session: URLSession = .shared, tmdbKey: String? = nil) {
        self.session = session
        self.tmdbKey = (tmdbKey ?? Bundle.main.object(forInfoDictionaryKey: "MiraTMDBKey") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether this source can search here. TMDB needs a key; the rest are free.
    public func canSearch(_ source: CollectionSource) -> Bool {
        switch source {
        case .tmdb: !tmdbKey.isEmpty && !tmdbKey.hasPrefix("$(")
        case .photoList, .recipes: false
        default: true
        }
    }

    public func search(_ text: String, in source: CollectionSource, type: ItemType) async -> [CatalogueMatch] {
        await lookUp(text, in: source, type: type).matches
    }

    /// A search that also says when the catalogue couldn't be reached, so "offline" doesn't
    /// look like "no results" (audit, Dec 18).
    public func lookUp(_ text: String, in source: CollectionSource, type: ItemType) async -> (matches: [CatalogueMatch], failed: Bool) {
        let r = await find(text, in: source, type: type)
        return (r.matches, r.problem != nil)
    }

    /// Looks it up, and says what went wrong when it can't: offline, not set up (a refused key),
    /// or busy (rate limits, the catalogue down), so each reads as what it is.
    public func find(_ text: String, in source: CollectionSource, type: ItemType) async -> (matches: [CatalogueMatch], problem: CatalogueProblem?) {
        // Emoji at the front ("🧿 a title") are hers, not the catalogue's.
        let q = ThingTitle.lookup(text)
        guard q.count >= 2, canSearch(source) else { return ([], nil) }
        do {
            switch source {
            case .openLibrary: return (try await openLibrary(q), nil)
            case .tmdb: return (try await tmdb(q, type: type), nil)
            case .aniList: return (try await aniList(q, type: type), nil)
            case .iTunes: return (try await iTunes(q, media: type == .audiobook ? "audiobook" : "podcast", type: type), nil)
            case .appleMusic: return (try await iTunes(q, media: "music", type: .music), nil)
            case .wikipediaGames: return (try await wikipediaGames(q), nil)
            case .artInstitute: return (try await artInstitute(q), nil)
            case .recipes, .photoList: return ([], nil)
            }
        } catch is CancellationError {
            return ([], nil)
        } catch let e as URLError where e.code == .cancelled {
            return ([], nil)
        } catch let e as CatalogueStatus {
            return ([], e.problem)
        } catch {
            return ([], .offline)
        }
    }

    /// The toast when a search couldn't reach its catalogue.
    public static func unreachable(_ source: CollectionSource) -> String {
        "Couldn't reach \(source.label). Check your connection and try again."
    }

    /// One line for the sheet, in plain words, that ends by offering her own way in.
    public static func say(_ problem: CatalogueProblem, _ source: CollectionSource) -> String {
        switch problem {
        case .offline: "Can't reach \(source.label) right now. Add it as your own."
        case .notSetUp: "Searching \(source.label) isn't working on this device, so add it as your own."
        case .busy: "\(source.label) is busy right now. Try again in a minute, or add it as your own."
        }
    }

    /// Fills in what a search leaves out: a show's episodes, a film's runtime.
    public func details(_ m: CatalogueMatch) async -> CatalogueMatch {
        guard m.sourceID.hasPrefix("tmdb:"), canSearch(.tmdb) else { return m }
        let parts = m.sourceID.split(separator: ":")
        guard parts.count == 3 else { return m }
        struct Detail: Decodable { let number_of_episodes: Int?; let runtime: Int? }
        guard let d: Detail = try? await tmdbGet("/3/\(parts[1])/\(parts[2])", [:]) else { return m }
        var out = m
        if let e = d.number_of_episodes { out.total = Double(e) }
        if let r = d.runtime, r > 0 { out.runtime = r }
        return out
    }

    // MARK: Open Library

    func openLibrary(_ q: String) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct Doc: Decodable {
                let key: String; let title: String; let author_name: [String]?
                let first_publish_year: Int?; let cover_i: Int?; let number_of_pages_median: Int?
            }
            let docs: [Doc]
        }
        let r: R = try await get("https://openlibrary.org/search.json", [
            "q": q, "limit": "10", "fields": "key,title,author_name,first_publish_year,cover_i,number_of_pages_median"])
        return r.docs.map {
            CatalogueMatch(sourceID: "ol:" + $0.key, title: $0.title, creator: $0.author_name?.first, year: $0.first_publish_year,
                           coverRef: $0.cover_i.map { "ol:\($0)" }, type: .book, total: $0.number_of_pages_median.map(Double.init))
        }
    }

    // MARK: TMDB

    func tmdb(_ q: String, type: ItemType) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct Item: Decodable {
                let id: Int; let media_type: String?; let title: String?; let name: String?
                let release_date: String?; let first_air_date: String?; let poster_path: String?
            }
            let results: [Item]
        }
        let r: R = try await tmdbGet("/3/search/multi", ["query": q, "include_adult": "false"])
        return r.results.compactMap { i in
            guard let media = i.media_type, media == "movie" || media == "tv" else { return nil }
            let date = (media == "movie" ? i.release_date : i.first_air_date) ?? ""
            return CatalogueMatch(sourceID: "tmdb:\(media):\(i.id)", title: (media == "movie" ? i.title : i.name) ?? "",
                                  year: Int(date.prefix(4)), coverRef: i.poster_path.map { "url:https://image.tmdb.org/t/p/w342\($0)" },
                                  type: media == "movie" ? .film : .show)
        }
        // Only her collection's kind: films in "Films", shows in "Shows".
        .filter { !$0.title.isEmpty && (type != .film && type != .show || $0.type == type) }
    }

    /// TMDB takes the short v3 key as `api_key`; the long read token (it starts "eyJ") as a
    /// Bearer header.
    func tmdbGet<T: Decodable>(_ path: String, _ query: [String: String]) async throws -> T {
        var c = URLComponents(string: "https://api.themoviedb.org" + path)!
        var items = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        let bearer = tmdbKey.count > 60 && tmdbKey.hasPrefix("eyJ")
        if !bearer { items.append(URLQueryItem(name: "api_key", value: tmdbKey)) }
        c.queryItems = items
        var req = URLRequest(url: c.url!)
        if bearer { req.setValue("Bearer \(tmdbKey)", forHTTPHeaderField: "Authorization") }
        return try await fetch(req)
    }

    // MARK: AniList

    func aniList(_ q: String, type: ItemType) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct D: Decodable { let Page: P }
            struct P: Decodable { let media: [M] }
            struct M: Decodable {
                struct T: Decodable { let romaji: String?; let english: String? }
                struct C: Decodable { let large: String? }
                struct S: Decodable { let year: Int? }
                let id: Int; let title: T; let coverImage: C?; let startDate: S?
                let episodes: Int?; let chapters: Int?; let type: String?
            }
            let data: D
        }
        let kind = type == .manga ? "MANGA" : "ANIME"
        let query = """
        query ($q: String) { Page(perPage: 10) { media(search: $q, type: \(kind), isAdult: false) {
          id type title { romaji english } coverImage { large } startDate { year } episodes chapters } } }
        """
        var req = URLRequest(url: URL(string: "https://graphql.anilist.co")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["query": query, "variables": ["q": q]])
        let r: R = try await fetch(req)
        return r.data.Page.media.map { m in
            let isManga = m.type == "MANGA"
            return CatalogueMatch(sourceID: "anilist:\(m.id)", title: m.title.english ?? m.title.romaji ?? "",
                                  year: m.startDate?.year, coverRef: m.coverImage?.large.map { "url:" + $0 },
                                  type: isManga ? .manga : .anime, total: (isManga ? m.chapters : m.episodes).map(Double.init))
        }.filter { !$0.title.isEmpty }
    }

    // MARK: iTunes (podcasts, audiobooks, albums)

    func iTunes(_ q: String, media: String, type: ItemType) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct I: Decodable {
                let collectionId: Int?; let trackId: Int?; let collectionName: String?; let trackName: String?
                let artistName: String?; let artworkUrl100: String?; let releaseDate: String?; let trackCount: Int?
            }
            let results: [I]
        }
        let entity = media == "music" ? "album" : media == "audiobook" ? "audiobook" : "podcast"
        let r: R = try await get("https://itunes.apple.com/search", ["term": q, "media": media, "entity": entity, "limit": "10"])
        return r.results.compactMap { i in
            guard let id = i.collectionId ?? i.trackId, let title = i.collectionName ?? i.trackName else { return nil }
            let art = i.artworkUrl100?.replacingOccurrences(of: "100x100", with: "600x600")
            return CatalogueMatch(sourceID: "itunes:\(id)", title: title, creator: i.artistName,
                                  year: i.releaseDate.flatMap { Int($0.prefix(4)) }, coverRef: art.map { "url:" + $0 },
                                  type: type, total: type == .podcast ? nil : i.trackCount.map(Double.init))
        }
    }

    // MARK: Wikipedia (video games)

    func wikipediaGames(_ q: String) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct Q: Decodable { let pages: [String: P]? }
            struct P: Decodable {
                struct Th: Decodable { let source: String }
                let pageid: Int; let title: String; let index: Int?; let thumbnail: Th?; let description: String?
            }
            let query: Q?
        }
        let r: R = try await get("https://en.wikipedia.org/w/api.php", [
            "action": "query", "format": "json", "generator": "search", "gsrlimit": "10",
            "gsrsearch": "\(q) hastemplate:\"Infobox video game\"",
            "prop": "pageimages|description", "piprop": "thumbnail", "pithumbsize": "400"])
        return (r.query?.pages?.values.sorted { ($0.index ?? 0) < ($1.index ?? 0) } ?? []).map { p in
            // Descriptions read "2020 video game": keep the year.
            let year = p.description.flatMap { d in d.firstMatch(of: /\b(19|20)\d{2}\b/).flatMap { Int(d[$0.range]) } }
            return CatalogueMatch(sourceID: "wiki:\(p.pageid)",
                                  title: p.title.replacingOccurrences(of: #" \((\d{4} )?video game\)"#, with: "", options: .regularExpression),
                                  year: year, coverRef: p.thumbnail.map { "url:" + $0.source }, type: .game)
        }
    }

    // MARK: Art Institute of Chicago

    func artInstitute(_ q: String) async throws -> [CatalogueMatch] {
        struct R: Decodable {
            struct A: Decodable { let id: Int; let title: String?; let artist_title: String?; let image_id: String?; let date_end: Int? }
            let data: [A]
        }
        var req = request("https://api.artic.edu/api/v1/artworks/search", [
            "q": q, "limit": "10", "fields": "id,title,artist_title,image_id,date_end"])
        req.setValue("Mira planner app", forHTTPHeaderField: "AIC-User-Agent")
        let r: R = try await fetch(req)
        return r.data.compactMap { a in
            guard let t = a.title else { return nil }
            return CatalogueMatch(sourceID: "aic:\(a.id)", title: t, creator: a.artist_title, year: a.date_end,
                                  coverRef: a.image_id.map { "url:https://www.artic.edu/iiif/2/\($0)/full/400,/0/default.jpg" }, type: .art)
        }
    }

    // MARK: Links (recipes, anything)

    /// A link's title and picture, for recipes and "any link".
    @MainActor
    public func preview(_ link: String) async -> (match: CatalogueMatch, image: Data?)? {
        var s = link.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s), url.host() != nil else { return nil }
        #if canImport(LinkPresentation)
        let provider = LPMetadataProvider()
        provider.timeout = 8
        guard let meta = try? await provider.startFetchingMetadata(for: url) else { return nil }
        var image: Data?
        if let p = meta.imageProvider {
            image = await withCheckedContinuation { (done: CheckedContinuation<Data?, Never>) in
                _ = p.loadDataRepresentation(for: .image) { data, _ in done.resume(returning: data) }
            }
        }
        let title = meta.title ?? url.host() ?? s
        return (CatalogueMatch(sourceID: "link:" + url.absoluteString, title: title, creator: url.host()?.replacingOccurrences(of: "www.", with: ""),
                               type: .recipe, link: url.absoluteString), image)
        #else
        return nil
        #endif
    }

    // MARK: Plumbing

    func request(_ base: String, _ query: [String: String]) -> URLRequest {
        var c = URLComponents(string: base)!
        c.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        var req = URLRequest(url: c.url!)
        req.timeoutInterval = 10
        req.setValue("Mira/1.0 (planner app)", forHTTPHeaderField: "User-Agent")
        return req
    }

    func get<T: Decodable>(_ base: String, _ query: [String: String]) async throws -> T {
        try await fetch(request(base, query))
    }

    func fetch<T: Decodable>(_ req: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw CatalogueStatus(code: code) }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

/// Why a catalogue search found nothing to show.
public enum CatalogueProblem: Sendable, Equatable {
    /// No network, or it timed out.
    case offline
    /// The catalogue refused the key (401, 403).
    case notSetUp
    /// Too many searches, or the catalogue is down (429, 5xx).
    case busy
}

/// A catalogue's answer that wasn't a 2xx.
struct CatalogueStatus: Error {
    let code: Int
    var problem: CatalogueProblem {
        switch code {
        case 401, 403: .notSetUp
        case 0: .offline
        default: .busy
        }
    }
}
