import Foundation
import MiraCore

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
        cacheFolder = Self.folder
        try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
    }

    private static let folder: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return caches.appending(path: "Covers", directoryHint: .isDirectory)
    }()

    /// Where a cover is kept on this device.
    private static func file(_ ref: String, size: String) -> URL? {
        // Covers from other catalogues (TMDB, AniList, iTunes, Wikipedia) are plain URLs.
        if ref.hasPrefix("url:") {
            let name = String(ref.utf8.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1) }, radix: 36)
            return folder.appending(path: "u-\(name).img")
        }
        guard ref.hasPrefix("ol:") else { return nil }
        return folder.appending(path: "\(ref.dropFirst(3))-\(size).jpg")
    }

    /// The cover if this device already has it. Never goes to the network.
    public nonisolated static func cached(_ ref: String, size: String = "M") -> Data? {
        file(ref, size: size).flatMap { try? Data(contentsOf: $0) }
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
        if let data = Self.cached(ref, size: size) { return data }
        guard let file = Self.file(ref, size: size) else { return nil }
        let address = ref.hasPrefix("url:") ? String(ref.dropFirst(4))
            : "https://covers.openlibrary.org/b/id/\(ref.dropFirst(3))-\(size).jpg?default=false"
        guard let url = URL(string: address), url.scheme == "https",
              let (data, response) = try? await session.data(from: url),
              let status = (response as? HTTPURLResponse)?.statusCode else { return nil }
        guard status == 200 else {
            // Gone for good (not busy, not offline): don't ask on every visit.
            if [400, 403, 404, 410].contains(status) { CoverMisses.remember(ref) }
            return nil
        }
        try? data.write(to: file)
        return data
    }
}
