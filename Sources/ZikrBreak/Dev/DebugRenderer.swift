#if DEBUG
import AppKit
import SwiftUI

/// Renders SwiftUI screens to PNG for visual review without a display session.
///
/// Usage: `swift run ZikrBreak --render-break /path/out.png`
///        `swift run ZikrBreak --render-settings /path/out.png`
@MainActor
enum DebugRenderer {

    static func renderBreak(to path: String, cardID: String? = nil) {
        _ = NSApplication.shared

        let defaults = makeDefaults()
        let settings = AppSettings(
            defaults: defaults,
            demo: DemoOverrides(workSeconds: 60, breakSeconds: 180, autoStart: false)
        )
        let scheduler = BreakScheduler(settings: settings)
        let session = ZikrSession(library: ZikrLibrary(), defaults: defaults)
        session.tap()
        session.tap()
        session.tap()

        let repo = ContentRepository(
            providers: [],
            cache: ContentCache(directory: FileManager.default.temporaryDirectory
                .appendingPathComponent("zikr-render-cache", isDirectory: true)),
            bundledCards: BundledContent.wisdomCards
        )

        scheduler.startSession()
        scheduler.startBreakNow()

        // Default to the longest bundled card so the worst case is reviewed.
        let card = cardID.flatMap { id in repo.cards.first { $0.id == id } }
            ?? repo.cards.max { $0.bangla.count < $1.bangla.count }

        let view = BreakView(
            scheduler: scheduler,
            settings: settings,
            zikrSession: session,
            card: card,
            onEndBreak: {}
        )
        render(view, size: Theme.breakSize, to: path)
        scheduler.stopSession()
    }

    static func renderSettings(to path: String) {
        _ = NSApplication.shared

        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults)
        let repo = ContentRepository(
            providers: [],
            cache: ContentCache(directory: FileManager.default.temporaryDirectory
                .appendingPathComponent("zikr-render-cache", isDirectory: true)),
            bundledCards: BundledContent.wisdomCards
        )

        let view = SettingsView(
            settings: settings,
            content: repo,
            loginItem: LoginItemManager()
        )
        render(view, size: Theme.settingsSize, to: path)
    }

    private static func makeDefaults() -> UserDefaults {
        let suite = "zikr.render.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private static func render<V: View>(_ view: V, size: CGSize, to path: String) {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            fputs("failed to allocate bitmap\n", stderr)
            return
        }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        guard let png = rep.representation(using: .png, properties: [:]) else {
            fputs("failed to encode png\n", stderr)
            return
        }

        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("[ZikrBreak] rendered \(path)")
        } catch {
            fputs("failed to write png: \(error)\n", stderr)
        }
    }
}
#endif