import Foundation

/// On-disk JSON cache for wisdom cards fetched from APIs.
///
/// Used from the main actor only; deliberately simple, no shared mutable state.
struct ContentCache {

    /// Hard limit for the offline cache: enough variety, small enough to stay
    /// fast to load and to keep the API usage polite.
    static let maxCards = 50

    struct Envelope: Codable {
        let savedAt: Date
        let cards: [WisdomCard]
    }

    private let fileURL: URL

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ZikrBreak", isDirectory: true)
        self.fileURL = base.appendingPathComponent("wisdom-cache.json")
    }

    func load() -> (cards: [WisdomCard], savedAt: Date)? {
        guard let data = try? Data(contentsOf: fileURL),
              let envelope = try? Self.decoder.decode(Envelope.self, from: data)
        else { return nil }
        return (Array(envelope.cards.prefix(Self.maxCards)), envelope.savedAt)
    }

    func save(cards: [WisdomCard]) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let envelope = Envelope(savedAt: Date(), cards: Array(cards.prefix(Self.maxCards)))
        let data = try Self.encoder.encode(envelope)
        try data.write(to: fileURL, options: .atomic)
    }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}