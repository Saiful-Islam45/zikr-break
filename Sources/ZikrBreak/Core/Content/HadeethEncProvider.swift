import Foundation

/// Fetches authentic hadith with Bangla + English translations from HadeethEnc.com.
///
/// HadeethEnc terms of use: content is shown **verbatim**, without modification,
/// and the publisher (HadeethEnc.com) must be credited. Both rules are enforced
/// by this mapping: text fields are copied as-is and every card carries an
/// attribution + source link.
struct HadeethEncProvider: WisdomProvider {

    let name = "HadeethEnc"

    /// Root category 5 = "Virtues and etiquette" (ফযীলত ও শিষ্ঠাচার), 689 hadiths.
    var categoryID: Int = 5
    var perPage: Int = 50
    var maxListPage: Int = 14
    var detailConcurrency: Int = 6

    func fetchCards(limit: Int) async throws -> [WisdomCard] {
        let ids = try await sampleIDs(limit: max(limit * 3, 18))
        var cards: [WisdomCard] = []

        try await withThrowingTaskGroup(of: WisdomCard?.self) { group in
            var iterator = ids.makeIterator()
            var inFlight = 0
            let maxInFlight = max(1, detailConcurrency)

            while let id = iterator.next() {
                if inFlight >= maxInFlight, let card = try await group.next() {
                    if let card { cards.append(card) }
                    inFlight -= 1
                }
                group.addTask { try await Self.detailCard(id: id) }
                inFlight += 1
            }
            for try await card in group {
                if let card { cards.append(card) }
            }
        }

        let usable = cards.filter(BreakSizing.fits)
        guard !usable.isEmpty else { throw ContentError.noCards }
        return Array(usable.prefix(limit))
    }

    /// Pick random hadith ids from the category listing.
    private func sampleIDs(limit: Int) async throws -> [String] {
        let page = Int.random(in: 1...max(1, maxListPage))
        var comps = URLComponents(string: "https://hadeethenc.com/api/v1/hadeeths/list/")!
        comps.queryItems = [
            .init(name: "language", value: "bn"),
            .init(name: "category_id", value: String(categoryID)),
            .init(name: "page", value: String(page)),
            .init(name: "per_page", value: String(perPage)),
        ]
        let data = try await ContentHTTP.data(from: comps.url!)
        let listing = try JSONDecoder().decode(ListingResponse.self, from: data)
        let allIDs = listing.data.map(\.id)
        guard !allIDs.isEmpty else { throw ContentError.noCards }
        return Array(allIDs.shuffled().prefix(limit))
    }

    static func detailCard(id: String) async throws -> WisdomCard? {
        async let bnData = ContentHTTP.data(from: detailURL(id: id, language: "bn"))
        async let enData = ContentHTTP.data(from: detailURL(id: id, language: "en"))

        let decoder = JSONDecoder()
        let bn = try decoder.decode(Detail.self, from: try await bnData)
        let en = try decoder.decode(Detail.self, from: try await enData)
        return makeCard(id: id, bn: bn, en: en)
    }

    /// Pure mapping from the two language payloads to a card.
    static func makeCard(id: String, bn: Detail, en: Detail) -> WisdomCard? {
        guard let arabic = bn.hadeethAr?.trimmedNonEmpty,
              let bangla = bn.hadeeth?.trimmedNonEmpty,
              let english = en.hadeeth?.trimmedNonEmpty
        else { return nil }

        return WisdomCard(
            id: "henc-\(id)",
            kind: .hadith,
            arabic: arabic,
            bangla: bangla,
            english: english,
            source: SourceRef(
                collection: bn.attribution?.trimmedNonEmpty ?? "Hadith",
                reference: "HadeethEnc #\(id)",
                url: URL(string: "https://hadeethenc.com/bn/browse/hadith/\(id)")!,
                grade: bn.grade?.trimmedNonEmpty,
                attribution: "HadeethEnc.com"
            )
        )
    }

    private static func detailURL(id: String, language: String) -> URL {
        var comps = URLComponents(string: "https://hadeethenc.com/api/v1/hadeeths/one/")!
        comps.queryItems = [
            .init(name: "id", value: id),
            .init(name: "language", value: language),
        ]
        return comps.url!
    }

    // MARK: - DTOs

    private struct ListingResponse: Decodable {
        struct Item: Decodable { let id: String }
        let data: [Item]
    }

    struct Detail: Decodable {
        let id: String?
        let hadeeth: String?
        let hadeethAr: String?
        let attribution: String?
        let grade: String?

        enum CodingKeys: String, CodingKey {
            case id
            case hadeeth
            case hadeethAr = "hadeeth_ar"
            case attribution
            case grade
        }
    }
}

extension String {
    var trimmedNonEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}