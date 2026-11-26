import Foundation

/// Loads the curated content shipped inside the app bundle, so every feature
/// works with no network at all.
enum BundledContent {

    static var zikrs: [Zikr] {
        decode("zikr", as: [Zikr].self) ?? []
    }

    static var wisdomCards: [WisdomCard] {
        decode("wisdom_fallback", as: [WisdomCard].self) ?? []
    }

    private static func decode<T: Decodable>(_ name: String, as type: T.Type) -> T? {
        // 1. Assembled .app bundle (Contents/Resources).
        // 2. SwiftPM resource bundle, for `swift run` during development.
        guard let url = Bundle.main.url(forResource: name, withExtension: "json")
                ?? Bundle.module.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }

        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            assertionFailure("Bundled content '\(name).json' failed to decode: \(error)")
            return nil
        }
    }
}