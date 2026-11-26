import Foundation

/// A source of wisdom cards (hadith or Qur'an verses).
protocol WisdomProvider: Sendable {
    var name: String { get }
    func fetchCards(limit: Int) async throws -> [WisdomCard]
}

/// Cards must stay readable during a 3-minute break. Very long hadiths (full
/// chains of narration) are skipped rather than truncated, so the text always
/// remains verbatim while the popup stays scannable.
enum BreakSizing {
    static let maxArabic = 320
    static let maxBangla = 360
    static let maxEnglish = 380

    static func fits(_ card: WisdomCard) -> Bool {
        card.arabic.count <= maxArabic
            && card.bangla.count <= maxBangla
            && card.english.count <= maxEnglish
    }
}

enum ContentError: LocalizedError {
    case badStatus(Int)
    case invalidResponse
    case noCards

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "Content server returned HTTP \(code)."
        case .invalidResponse: return "Unexpected content response."
        case .noCards: return "No usable content was returned."
        }
    }
}

/// Shared HTTP plumbing for providers.
enum ContentHTTP {
    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "User-Agent": "ZikrBreak/1.0 (macOS)",
            "Accept": "application/json",
        ]
        return URLSession(configuration: config)
    }()

    static func data(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ContentError.badStatus(http.statusCode)
        }
        return data
    }
}