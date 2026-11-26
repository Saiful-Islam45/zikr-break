#if DEBUG
import Foundation
import AppKit

/// Minimal dependency-free test harness (XCTest/swift-testing are unavailable
/// in this Command Line Tools-only environment).
///
/// Run with: `swift run ZikrBreak --self-test`
@MainActor
enum SelfTests {

    private static var failures: [String] = []
    private static var checks = 0
    private static var passed = 0

    static func runAll() async -> Int {
        failures = []
        checks = 0
        passed = 0
        let started = Date()

        print("Zikr Break self-tests")
        print("=====================")

        print("\n• Scheduler")
        await test("start enters working") { schedulerStart() }
        await test("work deadline starts break once") { schedulerDeadline() }
        await test("auto-close resumes work") { schedulerAutoClose() }
        await test("auto-close off keeps break open") { schedulerAutoCloseOff() }
        await test("pause and resume") { schedulerPauseResume() }
        await test("break now skips work") { schedulerBreakNow() }
        await test("end break early") { schedulerEndBreakEarly() }
        await test("wake after sleep starts break") { schedulerWake() }
        await test("stop resets to idle") { schedulerStop() }
        await test("countdown formatting") { schedulerFormat() }

        print("\n• Zikr session")
        await test("tap increments counter and daily total") { zikrTap() }
        await test("reset keeps daily total") { zikrReset() }
        await test("re-roll changes phrase") { zikrReroll() }
        await test("new break prepares fresh session") { zikrBeginBreak() }
        await test("target progress") { zikrTargetProgress() }
        await test("daily total persists") { zikrPersistence() }
        await test("empty library falls back") { zikrFallback() }

        print("\n• Bundled content")
        await test("zikr library integrity") { bundledZikrIntegrity() }
        await test("wisdom card integrity") { bundledCardIntegrity() }

        print("\n• Provider mapping")
        await test("hadeeth mapping keeps verbatim text + attribution") { try hadeethMapping() }
        await test("incomplete hadeeth is rejected") { try hadeethRejection() }
        await test("quran mapping merges three editions") { try quranMapping() }

        print("\n• Repository & cache")
        await test("bundled cards work without providers") { await repositoryBundled() }
        await test("consecutive picks differ") { await repositoryNoRepeat() }
        await test("oversized fetched text is skipped") { await repositoryFiltersOversized() }
        await test("live fetch wins even with a fresh cache") { await repositoryNetworkFirst() }
        await test("card pool is capped at 50") { await repositoryPoolCap() }
        await test("cache is capped at 50") { try cacheCap() }
        await test("cache round-trip") { try cacheRoundTrip() }

        print("\n• Settings")
        await test("defaults are 20 / 3 / auto-close on") { settingsDefaults() }
        await test("demo overrides durations") { settingsDemo() }
        await test("values persist") { settingsPersistence() }
        await test("out-of-range values clamp") { settingsClamping() }
        await test("source display line") { sourceDisplayLine() }

        print("\n• Break window")
        await test("space key counts a zikr") { breakPanelSpace() }

        print("\n• Launch at login")
        await test("launch agent is written and removed") { try launchAgentRoundTrip() }

        let elapsed = String(format: "%.2fs", Date().timeIntervalSince(started))
        print("\n=====================")
        if failures.isEmpty {
            print("PASS — \(passed) tests, \(checks) checks in \(elapsed)")
        } else {
            print("FAIL — \(failures.count) failure(s), \(passed) tests passed, \(checks) checks")
            for failure in failures {
                print("  • \(failure)")
            }
        }
        return failures.count
    }

    // MARK: - Harness

    private static func test(_ name: String, _ body: () async throws -> Void) async {
        let before = failures.count
        do {
            try await body()
        } catch {
            failures.append("\(name): threw \(error)")
        }
        if failures.count == before {
            passed += 1
            print("  ✓ \(name)")
        } else {
            print("  ✗ \(name)")
        }
    }

    private static func expect(
        _ condition: Bool,
        _ message: @autoclosure () -> String = "",
        file: StaticString = #fileID,
        line: UInt = #line
    ) {
        checks += 1
        guard !condition else { return }
        failures.append("\(file):\(line) \(message())")
    }

    // MARK: - Fixtures

    private static func makeSettings() -> AppSettings {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return AppSettings(
            defaults: defaults,
            demo: DemoOverrides(workSeconds: 60, breakSeconds: 10, autoStart: false)
        )
    }

    private static func makeZikr(id: String, target: Int? = nil) -> Zikr {
        Zikr(
            id: id,
            arabic: "سُبْحَانَ اللَّهِ",
            transliteration: "Subhan Allah",
            englishMeaning: "Glory be to Allah.",
            banglaMeaning: "আল্লাহ পবিত্র।",
            targetCount: target,
            source: SourceRef(
                collection: "Sahih Muslim",
                reference: "Hadith 2698",
                url: URL(string: "https://sunnah.com/muslim:2698")!,
                grade: "Sahih",
                attribution: nil
            )
        )
    }

    private static func makeCard(id: String, kind: WisdomKind = .hadith) -> WisdomCard {
        WisdomCard(
            id: id,
            kind: kind,
            arabic: "سُبْحَانَ اللَّهِ",
            bangla: "আল্লাহ পবিত্র।",
            english: "Glory be to Allah.",
            source: SourceRef(
                collection: "Sahih Muslim",
                reference: "Hadith 2698",
                url: URL(string: "https://sunnah.com/muslim:2698")!,
                grade: "Sahih",
                attribution: kind == .hadith ? "HadeethEnc.com" : nil
            )
        )
    }

    private static func makeSession(library: ZikrLibrary? = nil) -> ZikrSession {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let lib = library ?? ZikrLibrary(zikrs: [makeZikr(id: "a"), makeZikr(id: "b", target: 2)])
        return ZikrSession(library: lib, defaults: defaults)
    }

    private static func tempCache() -> ContentCache {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("zikr-selftest-\(UUID().uuidString)", isDirectory: true)
        return ContentCache(directory: dir)
    }

    // MARK: - Scheduler tests

    private static func schedulerStart() {
        let scheduler = BreakScheduler(settings: makeSettings(), clock: TestClock())
        scheduler.startSession()
        expect(scheduler.phase == .working)
        expect(scheduler.remaining == 60)
        expect(scheduler.nextBreakAt != nil)
        scheduler.stopSession()
    }

    private static func schedulerDeadline() {
        let clock = TestClock()
        let s = BreakScheduler(settings: makeSettings(), clock: clock)
        var events: [SchedulerEvent] = []
        s.onEvent = { events.append($0) }

        s.startSession()
        clock.advance(59)
        s.advance()
        expect(s.phase == .working)

        clock.advance(2)
        s.advance()
        expect(s.phase == .onBreak, "break should start after deadline")
        expect(events == [.breakStarted], "exactly one breakStarted event")

        s.advance()
        expect(events == [.breakStarted], "no duplicate start event")
        s.stopSession()
    }

    private static func schedulerAutoClose() {
        let settings = makeSettings()
        settings.autoCloseBreaks = true
        let clock = TestClock()
        let s = BreakScheduler(settings: settings, clock: clock)
        var events: [SchedulerEvent] = []
        s.onEvent = { events.append($0) }

        s.startSession()
        clock.advance(61)
        s.advance()
        expect(s.phase == .onBreak)

        clock.advance(11)
        s.advance()
        expect(s.phase == .working, "auto-close returns to work")
        expect(events == [.breakStarted, .breakEnded(autoClosed: true)])
        expect(s.remaining == 60, "fresh work interval")
        s.stopSession()
    }

    private static func schedulerAutoCloseOff() {
        let settings = makeSettings()
        settings.autoCloseBreaks = false
        let clock = TestClock()
        let s = BreakScheduler(settings: settings, clock: clock)
        var events: [SchedulerEvent] = []
        s.onEvent = { events.append($0) }

        s.startSession()
        clock.advance(61)
        s.advance()
        clock.advance(20)
        s.advance()

        expect(s.phase == .onBreak)
        expect(s.remaining == 0)
        expect(events == [.breakStarted])

        s.endBreakEarly()
        expect(s.phase == .working)
        expect(events.last == .breakEnded(autoClosed: false))
        s.stopSession()
    }

    private static func schedulerPauseResume() {
        let clock = TestClock()
        let s = BreakScheduler(settings: makeSettings(), clock: clock)
        s.startSession()

        clock.advance(20)
        s.advance()
        expect(s.remaining == 40)

        s.pauseWork()
        expect(s.phase == .pausedWork)
        expect(s.remaining == 40)

        clock.advance(300)
        s.advance()
        expect(s.phase == .pausedWork, "paused state is stable")
        expect(s.remaining == 40, "remaining frozen while paused")

        s.resumeWork()
        clock.advance(39)
        s.advance()
        expect(s.phase == .working)

        clock.advance(2)
        s.advance()
        expect(s.phase == .onBreak)
        s.stopSession()
    }

    private static func schedulerBreakNow() {
        let s = BreakScheduler(settings: makeSettings(), clock: TestClock())
        s.startSession()
        s.startBreakNow()
        expect(s.phase == .onBreak)
        expect(s.remaining == 10)
        s.stopSession()
    }

    private static func schedulerEndBreakEarly() {
        let s = BreakScheduler(settings: makeSettings(), clock: TestClock())
        var events: [SchedulerEvent] = []
        s.onEvent = { events.append($0) }

        s.startSession()
        s.startBreakNow()
        s.endBreakEarly()

        expect(s.phase == .working)
        expect(events == [.breakStarted, .breakEnded(autoClosed: false)])
        s.stopSession()
    }

    private static func schedulerWake() {
        let clock = TestClock()
        let s = BreakScheduler(settings: makeSettings(), clock: clock)
        s.startSession()
        clock.advance(3600)
        s.handleSystemWake()
        expect(s.phase == .onBreak, "wake after deadline starts break")
        s.stopSession()
    }

    private static func schedulerStop() {
        let s = BreakScheduler(settings: makeSettings(), clock: TestClock())
        s.startSession()
        s.stopSession()
        expect(s.phase == .idle)
        expect(s.remaining == 0)
        expect(s.nextBreakAt == nil)
    }

    private static func schedulerFormat() {
        expect(BreakScheduler.format(seconds: 0) == "0:00")
        expect(BreakScheduler.format(seconds: 65) == "1:05")
        expect(BreakScheduler.format(seconds: 1200) == "20:00")
        expect(BreakScheduler.format(seconds: 3725) == "1:02:05")
        expect(BreakScheduler.format(seconds: -3) == "0:00")
    }

    // MARK: - Zikr tests

    private static func zikrTap() {
        let session = makeSession()
        session.tap()
        session.tap()
        expect(session.count == 2)
        expect(session.todayTotal == 2)
    }

    private static func zikrReset() {
        let session = makeSession()
        session.tap()
        session.tap()
        session.reset()
        expect(session.count == 0)
        expect(session.todayTotal == 2)
    }

    private static func zikrReroll() {
        let session = makeSession()
        let original = session.zikr.id
        session.tap()
        session.reroll()
        expect(session.zikr.id != original)
        expect(session.count == 0)
    }

    private static func zikrBeginBreak() {
        let session = makeSession()
        let original = session.zikr.id
        session.tap()
        session.beginBreak()
        expect(session.zikr.id != original)
        expect(session.count == 0)
    }

    private static func zikrTargetProgress() {
        let session = makeSession(library: ZikrLibrary(zikrs: [makeZikr(id: "solo", target: 2)]))
        expect(session.targetCount == 2)
        expect(session.progress == 0)
        expect(session.hasReachedTarget == false)
        session.tap()
        expect(session.progress == 0.5)
        session.tap()
        expect(session.progress == 1)
        expect(session.hasReachedTarget == true)
    }

    private static func zikrPersistence() {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let library = ZikrLibrary(zikrs: [makeZikr(id: "a"), makeZikr(id: "b")])

        let first = ZikrSession(library: library, defaults: defaults)
        first.tap()
        first.tap()

        let second = ZikrSession(library: library, defaults: defaults)
        expect(second.todayTotal == 2)
    }

    private static func zikrFallback() {
        let session = makeSession(library: ZikrLibrary(zikrs: []))
        expect(!session.zikr.arabic.isEmpty)
        expect(!session.zikr.banglaMeaning.isEmpty)
    }

    // MARK: - Bundled content tests

    private static func bundledZikrIntegrity() {
        let zikrs = BundledContent.zikrs
        expect(zikrs.count >= 8, "expected at least 8 zikr entries, got \(zikrs.count)")
        expect(Set(zikrs.map(\.id)).count == zikrs.count, "ids must be unique")

        for zikr in zikrs {
            expect(!zikr.arabic.isEmpty, "\(zikr.id): arabic")
            expect(!zikr.banglaMeaning.isEmpty, "\(zikr.id): bangla")
            expect(!zikr.englishMeaning.isEmpty, "\(zikr.id): english")
            expect(!zikr.transliteration.isEmpty, "\(zikr.id): transliteration")
            expect(zikr.source.url.scheme == "https", "\(zikr.id): source must be https")
            expect(zikr.source.url.host != nil, "\(zikr.id): source host")
            if let target = zikr.targetCount {
                expect(target > 0, "\(zikr.id): target count must be positive")
            }
        }
    }

    private static func bundledCardIntegrity() {
        let cards = BundledContent.wisdomCards
        expect(cards.count >= 20, "expected at least 20 cards, got \(cards.count)")
        expect(Set(cards.map(\.id)).count == cards.count, "ids must be unique")
        expect(cards.contains { $0.kind == .hadith }, "hadith cards present")
        expect(cards.contains { $0.kind == .quranVerse }, "quran cards present")

        for card in cards {
            expect(!card.arabic.isEmpty, "\(card.id): arabic")
            expect(!card.bangla.isEmpty, "\(card.id): bangla")
            expect(!card.english.isEmpty, "\(card.id): english")
            expect(card.source.url.scheme == "https", "\(card.id): source https")
            switch card.kind {
            case .hadith:
                expect(card.source.attribution == "HadeethEnc.com", "\(card.id): attribution")
                expect(card.source.url.host == "hadeethenc.com", "\(card.id): host")
            case .quranVerse:
                expect(card.source.url.host == "quran.com", "\(card.id): host")
                expect(card.source.reference.contains(":"), "\(card.id): reference")
            }

            expect(BreakSizing.fits(card), "\(card.id): bundled card must be break-sized")
        }
    }

    // MARK: - Provider mapping tests

    private static func hadeethMapping() throws {
        let bnJSON = """
        {"id":"66541","hadeeth":"তোমার জিহ্বা যেন সর্বদা আল্লাহর জিকিরে সিক্ত থাকে","hadeeth_ar":"عَنْ عَبْدِ اللهِ بْنِ بُسْرٍ قَالَ: «لَا يَزَالُ لِسَانُكَ رَطْبًا بِذِكْرِ اللهِ»","attribution":"সহীহ","grade":"সহীহ"}
        """
        let enJSON = """
        {"id":"66541","hadeeth":"Your tongue should remain moist with the remembrance of Allah","attribution":"Sahih","grade":"Sahih"}
        """
        let decoder = JSONDecoder()
        let bn = try decoder.decode(HadeethEncProvider.Detail.self, from: Data(bnJSON.utf8))
        let en = try decoder.decode(HadeethEncProvider.Detail.self, from: Data(enJSON.utf8))

        guard let card = HadeethEncProvider.makeCard(id: "66541", bn: bn, en: en) else {
            expect(false, "card should be created")
            return
        }

        expect(card.kind == .hadith)
        expect(card.arabic == bn.hadeethAr)
        expect(card.bangla == bn.hadeeth)
        expect(card.english == en.hadeeth)
        expect(card.source.attribution == "HadeethEnc.com")
        expect(card.source.url.absoluteString == "https://hadeethenc.com/bn/browse/hadith/66541")
        expect(card.source.grade == "সহীহ")
    }

    private static func hadeethRejection() throws {
        let bnJSON = """
        {"id":"1","hadeeth":"বাংলা","attribution":"সহীহ","grade":"সহীহ"}
        """
        let enJSON = """
        {"id":"1","hadeeth":"English","attribution":"Sahih","grade":"Sahih"}
        """
        let decoder = JSONDecoder()
        let bn = try decoder.decode(HadeethEncProvider.Detail.self, from: Data(bnJSON.utf8))
        let en = try decoder.decode(HadeethEncProvider.Detail.self, from: Data(enJSON.utf8))
        expect(HadeethEncProvider.makeCard(id: "1", bn: bn, en: en) == nil,
               "missing Arabic must not produce a card")
    }

    private static func quranMapping() throws {
        let json = """
        {"code":200,"status":"OK","data":[
          {"number":6095,"text":"فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا",
           "edition":{"identifier":"quran-uthmani","englishName":"Uthmani"},
           "surah":{"number":94,"englishName":"Ash-Sharh"},"numberInSurah":5},
          {"number":6095,"text":"নিশ্চয় কষ্টের সাথে স্বস্তি রয়েছে।",
           "edition":{"identifier":"bn.bengali","englishName":"Muhiuddin Khan"},
           "surah":{"number":94,"englishName":"Ash-Sharh"},"numberInSurah":5},
          {"number":6095,"text":"For indeed, with hardship [will be] ease.",
           "edition":{"identifier":"en.sahih","englishName":"Saheeh International"},
           "surah":{"number":94,"englishName":"Ash-Sharh"},"numberInSurah":5}
        ]}
        """
        let response = try JSONDecoder().decode(QuranCloudProvider.Response.self, from: Data(json.utf8))
        guard let card = QuranCloudProvider.makeCard(surah: 94, ayah: 5, response: response) else {
            expect(false, "quran card should be created")
            return
        }
        expect(card.kind == .quranVerse)
        expect(card.arabic.hasPrefix("فَإِنَّ"))
        expect(card.bangla == "নিশ্চয় কষ্টের সাথে স্বস্তি রয়েছে।")
        expect(card.english.hasPrefix("For indeed"))
        expect(card.source.url.absoluteString == "https://quran.com/94/5")
        expect(card.source.reference == "Ash-Sharh 94:5")
        expect(card.source.grade == nil)
    }

    // MARK: - Repository & cache tests

    private static func repositoryBundled() async {
        let cards = [makeCard(id: "1"), makeCard(id: "2", kind: .quranVerse)]
        let repo = ContentRepository(providers: [], cache: tempCache(), bundledCards: cards)
        await repo.bootstrap()
        expect(repo.count == 2)
        expect(repo.hadithCount == 1)
        expect(repo.quranCount == 1)
    }

    private static func repositoryNoRepeat() async {
        let cards = (1...3).map { makeCard(id: "\($0)") }
        let repo = ContentRepository(providers: [], cache: tempCache(), bundledCards: cards)
        await repo.bootstrap()
        let first = repo.nextCard()
        let second = repo.nextCard()
        expect(first != nil && second != nil)
        expect(first?.id != second?.id)
    }

    private static func repositoryFiltersOversized() async {
        let base = makeCard(id: "short")
        let long = WisdomCard(
            id: "long",
            kind: .hadith,
            arabic: String(repeating: "ا", count: 400),
            bangla: base.bangla,
            english: base.english,
            source: base.source
        )
        let provider = StubProvider(cards: [long, base])
        let repo = ContentRepository(
            providers: [provider],
            cache: tempCache(),
            bundledCards: []
        )
        await repo.bootstrap()

        expect(repo.cards.map(\.id) == ["short"],
               "oversized cards are skipped, never truncated")
    }

    private static func repositoryNetworkFirst() async {
        let cache = tempCache()
        try? cache.save(cards: [makeCard(id: "cached")])

        let provider = StubProvider(cards: [makeCard(id: "live")])
        let repo = ContentRepository(
            providers: [provider],
            cache: cache,
            bundledCards: []
        )
        await repo.bootstrap()

        expect(repo.cards.contains { $0.id == "live" },
               "a fresh cache must still be topped up from the API")
        expect(repo.cards.contains { $0.id == "cached" },
               "cached cards remain available when offline")
    }

    private static func repositoryPoolCap() async {
        let bundled = (1...60).map { makeCard(id: "card-\($0)") }
        let repo = ContentRepository(
            providers: [],
            cache: tempCache(),
            bundledCards: bundled
        )
        await repo.bootstrap()

        expect(repo.count == ContentRepository.maxCards,
               "pool must be capped at \(ContentRepository.maxCards)")
        expect(ContentRepository.maxCards == 50, "documented cache limit is 50")
    }

    private static func cacheCap() throws {
        let cache = tempCache()
        let cards = (1...60).map { makeCard(id: "card-\($0)") }
        try cache.save(cards: cards)

        guard let loaded = cache.load() else {
            expect(false, "cache should load")
            return
        }
        expect(loaded.cards.count == 50, "cache stores at most 50 cards")
        expect(loaded.cards.first?.id == "card-1", "oldest saved cards are kept")
    }

    private static func cacheRoundTrip() throws {
        let cache = tempCache()
        let cards = [makeCard(id: "a"), makeCard(id: "b", kind: .quranVerse)]
        expect(cache.load() == nil, "cache starts empty")
        try cache.save(cards: cards)
        guard let loaded = cache.load() else {
            expect(false, "cache should load")
            return
        }
        expect(loaded.cards.map(\.id).sorted() == ["a", "b"])
        expect(abs(loaded.savedAt.timeIntervalSinceNow) < 5)
    }

    // MARK: - Settings tests

    private static func settingsDefaults() {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = AppSettings(defaults: defaults)

        expect(settings.workMinutes == 20)
        expect(settings.breakMinutes == 3)
        expect(settings.autoCloseBreaks == true)
        expect(settings.playSound == true)
        expect(settings.showEnglish == true)
        expect(settings.startAtLaunch == true)
        expect(settings.workDuration == 1200)
        expect(settings.breakDuration == 180)
    }

    private static func settingsDemo() {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = AppSettings(
            defaults: defaults,
            demo: DemoOverrides(workSeconds: 6, breakSeconds: 15, autoStart: true)
        )
        expect(settings.workDuration == 6)
        expect(settings.breakDuration == 15)
        expect(settings.workMinutes == 20)
    }

    private static func settingsPersistence() {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        let first = AppSettings(defaults: defaults)
        first.workMinutes = 45
        first.breakMinutes = 5
        first.autoCloseBreaks = false

        let second = AppSettings(defaults: defaults)
        expect(second.workMinutes == 45)
        expect(second.breakMinutes == 5)
        expect(second.autoCloseBreaks == false)
    }

    private static func settingsClamping() {
        let suite = "zikr.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(999.0, forKey: AppSettings.Keys.workMinutes)
        defaults.set(0.5, forKey: AppSettings.Keys.breakMinutes)

        let settings = AppSettings(defaults: defaults)
        expect(settings.workMinutes == 120, "too-large work value clamps to max")
        expect(settings.breakMinutes == 1, "too-small break value clamps to min")

        let suite2 = "zikr.selftest.\(UUID().uuidString)"
        let defaults2 = UserDefaults(suiteName: suite2)!
        defaults2.removePersistentDomain(forName: suite2)
        defaults2.set(0.0, forKey: AppSettings.Keys.breakMinutes)
        let settings2 = AppSettings(defaults: defaults2)
        expect(settings2.breakMinutes == 3, "missing/zero value falls back to default")
    }

    private static func sourceDisplayLine() {
        let source = SourceRef(
            collection: "Sahih al-Bukhari",
            reference: "Hadith 6021",
            url: URL(string: "https://sunnah.com/bukhari:6021")!,
            grade: "Sahih",
            attribution: nil
        )
        expect(source.displayLine == "Sahih al-Bukhari · Hadith 6021 · Sahih")
    }

    /// The panel-level fallback for the Space shortcut; the local event
    /// monitor normally handles it before this point.
    private static func breakPanelSpace() {
        _ = NSApplication.shared
        let panel = FloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )

        var taps = 0
        panel.onSpace = { taps += 1 }

        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: " ",
            charactersIgnoringModifiers: " ",
            isARepeat: false,
            keyCode: 49
        ) else {
            expect(false, "could not create a space key event")
            return
        }

        panel.keyDown(with: event)
        expect(taps == 1, "Space triggers the counter action once")

        panel.onSpace = nil
    }

    private static func launchAgentRoundTrip() throws {
        let agents = FileManager.default.temporaryDirectory
            .appendingPathComponent("zikr-launch-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: agents, withIntermediateDirectories: true)

        let suite = "zikr.test.launch.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        let manager = LoginItemManager(defaults: defaults, agentsDirectory: agents)
        let plistURL = agents.appendingPathComponent("com.zikrbreak.app.plist")

        manager.setEnabled(true)
        expect(manager.isEnabled, "enabling reports success")
        expect(FileManager.default.fileExists(atPath: plistURL.path),
               "a LaunchAgent plist is written")

        let data = try Data(contentsOf: plistURL)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        expect(plist?["Label"] as? String == "com.zikrbreak.app",
               "agent label matches the bundle id")
        expect(plist?["RunAtLoad"] as? Bool == true,
               "agent runs when the user logs in")
        let arguments = plist?["ProgramArguments"] as? [String]
        expect(arguments?.first?.hasSuffix("ZikrBreak") == true,
               "agent points at the app executable")

        manager.setEnabled(false)
        expect(!manager.isEnabled, "disabling reports success")
        expect(!FileManager.default.fileExists(atPath: plistURL.path),
               "turning it off removes the plist")

        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: agents)
    }
}

/// Provider stub used to exercise repository filtering without the network.
private struct StubProvider: WisdomProvider {
    let name = "stub"
    let cards: [WisdomCard]

    func fetchCards(limit: Int) async throws -> [WisdomCard] {
        Array(cards.prefix(limit))
    }
}

/// Deterministic clock for self-tests.
final class TestClock: Clock, @unchecked Sendable {
    private(set) var current: Date

    init(_ start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.current = start
    }

    func now() -> Date { current }

    func advance(_ seconds: TimeInterval) {
        current = current.addingTimeInterval(seconds)
    }
}
#endif