import SwiftUI

/// Islamic-inspired theme: deep emerald, cream and gold.
///
/// Kept as plain values (not extensions on `Color` per-view) so the palette
/// is reviewable in one place and reusable from AppKit.
enum Theme {
    // Primary palette
    static let emeraldDeep = Color(red: 0.024, green: 0.137, blue: 0.102)      // #06231A
    static let emerald = Color(red: 0.043, green: 0.239, blue: 0.180)         // #0B3D2E
    static let emeraldLight = Color(red: 0.078, green: 0.325, blue: 0.176)    // #14532D
    static let gold = Color(red: 0.831, green: 0.627, blue: 0.153)             // #D4A027
    static let cream = Color(red: 0.961, green: 0.941, blue: 0.878)            // #F5F0E0
    static let creamDim = Color(red: 0.961, green: 0.941, blue: 0.878).opacity(0.72)

    static let backgroundGradient = LinearGradient(
        colors: [emerald, emeraldDeep],
        startPoint: .top,
        endPoint: .bottom
    )

    static let cardBackground = LinearGradient(
        colors: [
            Color.white.opacity(0.10),
            Color.white.opacity(0.04),
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    // Typography

    static func arabic(_ size: CGFloat = 26) -> Font {
        .system(size: size, weight: .medium, design: .serif)
    }

    static func bangla(_ size: CGFloat = 15) -> Font {
        .system(size: size, weight: .regular)
    }

    static func banglaBold(_ size: CGFloat = 15) -> Font {
        .system(size: size, weight: .semibold)
    }

    // Layout
    static let cornerRadius: CGFloat = 18
    static let breakSize = CGSize(width: 920, height: 680)
    static let settingsSize = CGSize(width: 920, height: 560)
}