import Foundation
import Combine

/// Read-only library of dhikr phrases.
struct ZikrLibrary: Sendable {
    let zikrs: [Zikr]

    init(zikrs: [Zikr]? = nil) {
        let loaded = zikrs ?? BundledContent.zikrs
        self.zikrs = loaded.isEmpty ? [.fallback] : loaded
    }

    func random(excluding id: String?) -> Zikr? {
        guard !zikrs.isEmpty else { return nil }
        let pool = zikrs.count > 1 ? zikrs.filter { $0.id != id } : zikrs
        return pool.randomElement()
    }
}

extension Zikr {
    /// Safety net only; the bundled library should never be empty.
    static let fallback = Zikr(
        id: "fallback-subhanallah",
        arabic: "سُبْحَانَ اللَّهِ",
        transliteration: "Subhan Allah",
        englishMeaning: "Glory be to Allah.",
        banglaMeaning: "আল্লাহ পবিত্র।",
        targetCount: nil,
        source: SourceRef(
            collection: "Sahih Muslim",
            reference: "Hadith 2698",
            url: URL(string: "https://sunnah.com/muslim:2698")!,
            grade: "Sahih",
            attribution: nil
        )
    )
}

/// State for one dhikr counter, plus a persisted daily total.
@MainActor
final class ZikrSession: ObservableObject {

    @Published private(set) var zikr: Zikr
    @Published private(set) var count: Int = 0
    @Published private(set) var todayTotal: Int = 0

    private let library: ZikrLibrary
    private let defaults: UserDefaults

    init(library: ZikrLibrary = ZikrLibrary(), defaults: UserDefaults = .standard) {
        self.library = library
        self.defaults = defaults
        let first = library.random(excluding: nil) ?? .fallback
        self.zikr = first
        self.todayTotal = defaults.integer(forKey: Self.todayKey())
    }

    var targetCount: Int? { zikr.targetCount }

    var progress: Double {
        guard let target = zikr.targetCount, target > 0 else { return 0 }
        return min(1, Double(count) / Double(target))
    }

    var hasReachedTarget: Bool {
        guard let target = zikr.targetCount else { return false }
        return count >= target
    }

    /// Start a fresh dhikr for a new break (new phrase, counter back to zero).
    func beginBreak() {
        zikr = library.random(excluding: zikr.id) ?? zikr
        count = 0
    }

    func tap() {
        count += 1
        todayTotal += 1
        defaults.set(todayTotal, forKey: Self.todayKey())
    }

    func reset() {
        count = 0
    }

    /// Replace the current phrase with a different one and reset the counter.
    func reroll() {
        zikr = library.random(excluding: zikr.id) ?? zikr
        count = 0
    }

    private static func todayKey(date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "zikr.todayTotal.\(formatter.string(from: date))"
    }
}