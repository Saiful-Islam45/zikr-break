import Foundation
import Combine

/// Single source of truth for wisdom cards.
///
/// Policy (in priority order):
/// 1. **Live APIs when online** — every launch (and periodically during a long
///    session) tries HadeethEnc/AlQuran Cloud first.
/// 2. **Disk cache when offline** — the last successful API refresh, capped at
///    `ContentCache.maxCards` (50).
/// 3. **Bundled cards** — always present, so a first run with no network works.
///
/// A failed refresh never removes content and never fabricates a card.
@MainActor
final class ContentRepository: ObservableObject {

    @Published private(set) var cards: [WisdomCard] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastRefresh: Date?

    /// Max size of the in-memory/on-disk card pool.
    static let maxCards = ContentCache.maxCards

    private let providers: [any WisdomProvider]
    private let cache: ContentCache
    private let bundledCards: [WisdomCard]
    private let refreshInterval: TimeInterval
    private var lastServedID: String?

    init(
        providers: [any WisdomProvider] = [HadeethEncProvider(), QuranCloudProvider()],
        cache: ContentCache = ContentCache(),
        bundledCards: [WisdomCard]? = nil,
        refreshInterval: TimeInterval = 30 * 60
    ) {
        self.providers = providers
        self.cache = cache
        self.bundledCards = bundledCards ?? BundledContent.wisdomCards
        self.refreshInterval = refreshInterval
        self.cards = Array(self.bundledCards.prefix(Self.maxCards))
    }

    var count: Int { cards.count }
    var hadithCount: Int { cards.filter { $0.kind == .hadith }.count }
    var quranCount: Int { cards.filter { $0.kind == .quranVerse }.count }

    /// Load the cache instantly (so a break never waits on the network), then
    /// always attempt a live fetch. Offline → the cached/bundled pool remains.
    func bootstrap() async {
        if let cached = cache.load() {
            cards = merge(base: bundledCards, additions: cached.cards.filter(BreakSizing.fits))
            lastRefresh = cached.savedAt
        }
        await refresh()
    }

    /// Refresh when the cache is stale; used between breaks.
    func refreshIfNeeded() async {
        guard cacheNeedsRefresh else { return }
        await refresh()
    }

    /// Refresh from all providers; partial failures are tolerated.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        var fetched: [WisdomCard] = []
        await withTaskGroup(of: [WisdomCard].self) { group in
            for provider in providers {
                group.addTask {
                    // Providers are independent: one failing must not block the other.
                    (try? await provider.fetchCards(limit: 10)) ?? []
                }
            }
            for await cards in group {
                fetched.append(contentsOf: cards)
            }
        }

        let usable = fetched.filter(BreakSizing.fits)
        guard !usable.isEmpty else { return }

        cards = merge(base: cards, additions: usable)
        lastRefresh = Date()
        try? cache.save(cards: cards)
    }

    /// Random card, avoiding an immediate repeat when possible.
    func nextCard() -> WisdomCard? {
        guard !cards.isEmpty else { return nil }
        let pool = cards.count > 1 ? cards.filter { $0.id != lastServedID } : cards
        let picked = pool.randomElement() ?? cards[0]
        lastServedID = picked.id
        return picked
    }

    private var cacheNeedsRefresh: Bool {
        guard let lastRefresh else { return true }
        return Date().timeIntervalSince(lastRefresh) > refreshInterval
    }

    /// New cards take precedence over old ones, duplicates collapse by id, and
    /// the pool is capped at 50.
    private func merge(base: [WisdomCard], additions: [WisdomCard]) -> [WisdomCard] {
        var seen = Set<String>()
        var merged: [WisdomCard] = []
        merged.reserveCapacity(min(Self.maxCards, base.count + additions.count))

        for card in additions + base where seen.insert(card.id).inserted {
            merged.append(card)
            if merged.count == Self.maxCards { break }
        }
        return merged
    }
}
