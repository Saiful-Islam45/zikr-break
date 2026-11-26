import Foundation

// MARK: - WisdomKind

/// The kind of reminder shown on the wisdom card.
enum WisdomKind: String, Codable, Sendable, CaseIterable {
    case hadith
    case quranVerse

    var badgeLabel: String {
        switch self {
        case .hadith: return "হাদিস"
        case .quranVerse: return "কুরআন"
        }
    }

    var badgeSymbol: String {
        switch self {
        case .hadith: return "book.closed.fill"
        case .quranVerse: return "book.pages.fill"
        }
    }
}

// MARK: - SourceRef

/// Provenance for a piece of content. Every card must carry one.
struct SourceRef: Codable, Hashable, Sendable {
    /// e.g. "Sahih al-Bukhari" or "The Qur'an"
    let collection: String
    /// e.g. "Hadith 6021" or "Surah Ash-Sharh 94:5"
    let reference: String
    /// Clickable, human-verifiable source link.
    let url: URL
    /// e.g. "Sahih", "Hasan"
    let grade: String?
    /// e.g. "HadeethEnc.com"
    let attribution: String?
}

// MARK: - Zikr

/// A dhikr phrase with its meanings and, where authentically narrated, a target count.
struct Zikr: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let arabic: String
    let transliteration: String
    let englishMeaning: String
    let banglaMeaning: String
    /// Only set where the narration itself specifies a count (e.g. 33, 100).
    let targetCount: Int?
    let source: SourceRef
}

// MARK: - WisdomCard

/// A hadith or Qur'an verse shown during a break.
struct WisdomCard: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let kind: WisdomKind
    let arabic: String
    let bangla: String
    let english: String
    let source: SourceRef
}

// MARK: - Display helpers

extension SourceRef {
    /// "Sahih al-Bukhari · Hadith 6021 · Sahih"
    var displayLine: String {
        [collection, reference, grade].compactMap { $0 }.joined(separator: " · ")
    }
}
