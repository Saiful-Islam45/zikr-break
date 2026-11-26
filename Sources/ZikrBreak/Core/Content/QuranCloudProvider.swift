import Foundation

/// Fetches Qur'an verses (Uthmani Arabic + Bangla + English) from AlQuran Cloud.
///
/// Only a curated list of short, uplifting ayahs is requested, so a break card
/// always fits the popup and is meaningful out of context.
struct QuranCloudProvider: WisdomProvider {

    let name = "AlQuran Cloud"

    static let curatedAyahs: [(surah: Int, ayah: Int)] = [
        (94, 5), (94, 6), (2, 152), (2, 186), (3, 139), (3, 160),
        (13, 28), (39, 53), (65, 3), (40, 60), (7, 56), (16, 97),
        (29, 69), (93, 5),
    ]

    func fetchCards(limit: Int) async throws -> [WisdomCard] {
        let picks = Array(Self.curatedAyahs.shuffled().prefix(max(1, limit)))
        var cards: [WisdomCard] = []

        try await withThrowingTaskGroup(of: WisdomCard?.self) { group in
            for pick in picks {
                group.addTask { try await Self.card(surah: pick.surah, ayah: pick.ayah) }
            }
            for try await card in group {
                if let card { cards.append(card) }
            }
        }

        let usable = cards.filter(BreakSizing.fits)
        guard !usable.isEmpty else { throw ContentError.noCards }
        return usable
    }

    static func card(surah: Int, ayah: Int) async throws -> WisdomCard? {
        let url = URL(string:
            "https://api.alquran.cloud/v1/ayah/\(surah):\(ayah)/editions/quran-uthmani,bn.bengali,en.sahih"
        )!
        let data = try await ContentHTTP.data(from: url)
        let response = try JSONDecoder().decode(Response.self, from: data)
        return makeCard(surah: surah, ayah: ayah, response: response)
    }

    /// Pure mapping from a decoded API response to a card.
    static func makeCard(surah: Int, ayah: Int, response: Response) -> WisdomCard? {
        var arabic: String?
        var bangla: String?
        var english: String?
        var surahName: String?

        for edition in response.data {
            switch edition.edition.identifier {
            case "quran-uthmani": arabic = edition.text
            case "bn.bengali": bangla = edition.text
            case "en.sahih": english = edition.text
            default: break
            }
            surahName = edition.surah.englishName
        }

        guard let arabic = arabic?.trimmedNonEmpty,
              let bangla = bangla?.trimmedNonEmpty,
              let english = english?.trimmedNonEmpty
        else { return nil }

        return WisdomCard(
            id: "quran-\(surah)-\(ayah)",
            kind: .quranVerse,
            arabic: arabic,
            bangla: bangla,
            english: english,
            source: SourceRef(
                collection: "আল-কুরআনুল কারীম",
                reference: "\(surahName ?? "Surah") \(surah):\(ayah)",
                url: URL(string: "https://quran.com/\(surah)/\(ayah)")!,
                grade: nil,
                attribution: "AlQuran Cloud · bn: Muhiuddin Khan · en: Saheeh International"
            )
        )
    }

    // MARK: - DTOs

    struct Response: Decodable {
        struct EditionText: Decodable {
            let text: String
            let edition: Edition
            let surah: Surah
            let numberInSurah: Int
        }
        struct Edition: Decodable {
            let identifier: String
            let englishName: String
        }
        struct Surah: Decodable {
            let number: Int
            let englishName: String
        }
        let data: [EditionText]
    }
}