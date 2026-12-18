import Foundation

/// A book found on Open Library.
public struct BookMatch: Identifiable, Sendable, Equatable {
    public var id: String { key }
    public var key: String
    public var title: String
    public var author: String?
    public var year: Int?
    /// Stored on the item as its coverRef: "ol:<cover id>".
    public var coverRef: String?
}

/// Book search and covers from Open Library (openlibrary.org). No account or key is needed.
/// Covers are cached on disk; the store keeps only the reference.
public actor OpenLibrary {
    public static let shared = OpenLibrary()

    private let session: URLSession
    private let cacheFolder: URL

    public init(session: URLSession = .shared) {
        self.session = session
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        cacheFolder = caches.appending(path: "Covers", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
    }

    struct SearchResponse: Decodable {
        struct Doc: Decodable {
            let key: String
            let title: String
            let author_name: [String]?
            let first_publish_year: Int?
            let cover_i: Int?
        }
        let docs: [Doc]
    }

    public func search(_ text: String, limit: Int = 8) async throws -> [BookMatch] {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var c = URLComponents(string: "https://openlibrary.org/search.json")!
        c.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "limit", value: String(limit)),
                        URLQueryItem(name: "fields", value: "key,title,author_name,first_publish_year,cover_i")]
        var request = URLRequest(url: c.url!)
        request.setValue("Mira/1.0 (planner app)", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await session.data(for: request)
        return try Self.parse(data)
    }

    static func parse(_ data: Data) throws -> [BookMatch] {
        try JSONDecoder().decode(SearchResponse.self, from: data).docs.map {
            BookMatch(key: $0.key, title: $0.title, author: $0.author_name?.first, year: $0.first_publish_year,
                      coverRef: $0.cover_i.map { "ol:\($0)" })
        }
    }

    /// The cover's image data, from the disk cache or Open Library.
    public func cover(_ ref: String, size: String = "M") async -> Data? {
        // Covers from other catalogues (TMDB, AniList, iTunes, Wikipedia) are plain URLs.
        if ref.hasPrefix("url:"), let url = URL(string: String(ref.dropFirst(4))), url.scheme == "https" {
            let name = String(ref.utf8.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1) }, radix: 36)
            let file = cacheFolder.appending(path: "u-\(name).img")
            if let data = try? Data(contentsOf: file) { return data }
            guard let (data, response) = try? await session.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            try? data.write(to: file)
            return data
        }
        guard ref.hasPrefix("ol:") else { return nil }
        let id = ref.dropFirst(3)
        let file = cacheFolder.appending(path: "\(id)-\(size).jpg")
        if let data = try? Data(contentsOf: file) { return data }
        guard let url = URL(string: "https://covers.openlibrary.org/b/id/\(id)-\(size).jpg?default=false"),
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        try? data.write(to: file)
        return data
    }
}
