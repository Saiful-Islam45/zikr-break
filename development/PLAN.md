# Zikr Break — Development Plan

**Product:** A native macOS menu-bar app that reminds you to pause work every 20 minutes for a 3-minute zikr (dhikr) break, with a tap counter, a random zikr, and a rotating "wisdom card" (authentic hadith or Qur'an verse) shown with Arabic + Bangla + English and a clickable source link.

**Target:** macOS 13+, SwiftUI + AppKit (menu-bar agent app, no Dock icon)
**Toolchain:** Swift 6.3 / Swift Package Manager (no Xcode on this machine — the `.app` bundle is assembled by `Scripts/build_app.sh`)
**Status tracking legend:** `[ ]` todo · `[~]` in progress · `[x]` done · `[!]` blocked

---

## 1. Screen Flow / User Journey

```
┌────────────────────────────────────────────────────────────────────────┐
│ USER JOURNEY                                                            │
│                                                                         │
│ [App Launch] → timer starts (20:00) → status item counts down           │
│        │                                                                │
│        ▼  after 20 min (or "Open break now")                            │
│ [Break Window opens + gentle chime]                                     │
│        │                                                                │
│        ├─ Zikr section: tap counter (Arabic + translit + EN + BN)        │
│        │     • target count ring (33/100 when narrated)                │
│        │     • Space counts too · Reset · "New zikr" (re-roll)         │
│        │                                                                │
│        ├─ Wisdom card: random hadith OR Qur'an verse                     │
│        │     • Arabic + Bangla + English                                │
│        │     • "Source: <collection> <ref>" + Open-source link button   │
│        │                                                                │
│        ├─ Break countdown ring (3:00)                                   │
│        │                                                                │
│        ├─ auto-close ON (default) → window closes at 0:00 → work resumes│
│        └─ auto-close OFF → user clicks "Back to work" → work resumes    │
│        │                                                                │
│        ▼                                                                │
│ [Menu Bar] status: 🌙 18:32 · Start/Pause · Break now · Settings · Quit │
└────────────────────────────────────────────────────────────────────────┘

SCREEN INVENTORY
┌──────────────────────┐  ┌───────────────────────────┐  ┌──────────────────┐
│ S1 Menu Bar (always) │  │ S2 Break Window (per break)│  │ S3 Settings       │
│ • countdown label   │  │ • header + break ring      │  │ • work/break mins │
│ • Start/Pause        │  │ • ZikrCounterView         │  │ • auto-close      │
│ • Open break now    │  │ • WisdomCardView           │  │ • sound toggle    │
│ • End break early    │  │ • source link (opens web) │  │ • English toggle  │
│ • Settings…          │  │ • Back to work / End      │  │ • refresh content │
│ • Quit               │  │ • auto-close indicator    │  │ • About + sources │
└──────────────────────┘  └───────────────────────────┘  └──────────────────┘

CONTENT PIPELINE
 bundled fallback JSON ─┐
 disk cache ────────────┼→ ContentRepository → random card per break
 HadeethEnc API (bn) ───┤   (no network → cached → bundled, always sourced)
 AlQuran Cloud API ─────┘
```

## 2. Sprints

| Sprint | Goal | Deliverable |
|---|---|---|
| **S1** | Foundation | Package, models, settings store, theme, bundled content |
| **S2** | Scheduling engine | Deadline-based timer with pause/resume/skip/wake handling + unit tests |
| **S3** | Break experience UI | Break window, zikr counter, wisdom card, auto-close |
| **S4** | Content pipeline | API providers, disk cache, fallback merge, source links |
| **S5** | Menu bar + settings UI | Status item, menu, settings window, about/attribution |
| **S6** | Ship | Tests green, `.app` bundle build, demo-mode journey validation, handoff |

## 3. Tasks

### Sprint 1 — Foundation
- [x] T1.1 Package.swift (macOS 13+, executable target) + folder structure — no SwiftPM test target: CLT ships neither XCTest nor swift-testing, so tests live in the in-app harness (T6.1)
- [x] T1.2 Domain models: `Zikr`, `WisdomCard`, `SourceRef`, `WisdomKind`
- [x] T1.3 `AppSettings` (UserDefaults-backed, published, testable)
- [x] T1.4 Theme (Islamic palette: deep emerald + cream + gold, Arabic/Bangla typography rules)
- [x] T1.5 Bundled content: `zikr.json` (10 entries, source refs), `wisdom_fallback.json` (hadith + Qur'an, all with source URLs)

### Sprint 2 — Scheduling engine
- [x] T2.1 `Clock` abstraction (injectable `now()`)
- [x] T2.2 `BreakScheduler` state machine: idle → working → break → working (deadline-based, not tick-based)
- [x] T2.3 Pause / resume / skip / end-break-early transitions
- [x] T2.4 Sleep–wake handling (NSWorkspace.didWake) + relaunch behavior
- [x] T2.5 Unit tests: transitions, deadline math, pause, auto-close trigger

### Sprint 3 — Break experience UI
- [x] T3.1 `BreakWindowController` (NSPanel, centered, floating, focusable)
- [x] T3.2 `BreakView`: header, break countdown ring, End-break button
- [x] T3.3 `ZikrCounterView`: big tap button, target ring, reset, re-roll, daily total
- [x] T3.4 `WisdomCardView`: Arabic (RTL) + Bangla + English + source link button
- [x] T3.5 Auto-close behavior wired to scheduler + settings toggle
- [x] T3.6 Keyboard counting: Space increments the counter (local key monitor + panel fallback; key repeat ignored)

### Sprint 4 — Content pipeline
- [x] T4.1 `ContentCache` (JSON disk cache under Application Support)
- [x] T4.2 `HadeethEncProvider` (bn + en hadith, verbatim text, attribution)
- [x] T4.3 `QuranCloudProvider` (curated ayah list: Uthmani + bn.bengali + en.sahih)
- [x] T4.4 `ContentRepository` merge policy: cache → bundled, refresh async, random pick w/o repeat
- [x] T4.5 Decoding/mapping unit tests + API shape verification
- [x] T4.6 Network-first policy: always bootstrap from API when online, fall back to cache, then bundled; pool and disk cache capped at 50 cards

### Sprint 5 — Menu bar + settings UI
- [x] T5.1 Status item with live countdown label + Start/Pause/Break-now/Quit menu
- [x] T5.2 `SettingsView` (work/break duration, auto-close, sound, English toggle, refresh, about)
- [x] T5.3 App entry point (`@main`), delegate, LSUIElement agent behavior
- [x] T5.4 Gentle chime on break start (NSSound) behind settings toggle
- [x] T5.5 Instant break: "Open break now" menu action in every non-break phase (starts a session when idle) + header button in Settings
- [x] T5.6 System integration: launch at login via a per-user LaunchAgent (default on for `/Applications`; `SMAppService` explicitly avoided because ad-hoc bundles are silently dropped), clean stop/close on quit, logout and power off
- [x] T5.7 Stable menu-bar label: fixed-width monospaced countdown slot + menu snapshot so the open menu does not rebuild every tick

### Sprint 6 — Ship
- [x] T6.1 Full test pass via the in-app harness (`swift run ZikrBreak --self-test` — XCTest/swift-testing are not shipped with Command Line Tools)
- [x] T6.2 `Scripts/build_app.sh` → `dist/ZikrBreak.app` (Info.plist, icon, ad-hoc code sign) + zip
- [x] T6.3 Journey validation in demo mode (`--demo`: 6s work / 15s break, auto-close), offscreen PNG review, live window-size check, warning sweep
- [x] T6.4 Handoff: build file path + run instructions (`README.md`)
- [x] T6.5 Universal build (`UNIVERSAL=1`): arm64 + x86_64 slices joined with `lipo`, arch-named zips, sharing/Gatekeeper notes

---

## 4. Content & Source Integrity Rules

1. Hadith text used **verbatim** from source (HadeethEnc terms: no modification, credit shown).
2. Every wisdom card carries: Arabic, Bangla, English, collection+reference, **clickable source URL**.
3. Fallback content is hand-verified against sunnah.com / quran.com before bundling.
4. Zikr target counts (33/100) only where the narration states them.
5. Network failure never shows a fabricated card — degrade to cache → bundled.

## 5. Progress Log

- 2026-11-15 — Plan drafted. Starting Sprint 1.
- 2026-11-15 — Sprints 1–5 implemented: models, settings, clock, deadline scheduler, content cache + both providers, repository merge policy, zikr session, theme, all views, menu bar, window controllers, coordinator, app entry.
- 2026-11-15 — Toolchain finding: this machine has Command Line Tools only. `xcodebuild` fails, and neither `XCTest` nor `Testing` is available. Tests therefore ship as a debug-only harness: `swift run ZikrBreak --self-test` → **31 tests / 326 checks, all pass**.
- 2026-11-15 — Screen capture is blocked (no Screen Recording permission). Visual validation uses offscreen SwiftUI rendering (`--render-break`, `--render-settings`) plus `CGWindowList` to confirm the real window frame.
- 2026-11-15 — UI review changes: break panel redesigned as two columns (counter left, wisdom right) so both are visible at once; the wisdom card adapts (natural height for short verses, pinned source + scrolling text for long hadiths) so provenance/link never scrolls away; overly long hadiths are excluded instead of truncated (`BreakSizing`); settings panel switched to a two-column layout with − / + value steppers.
- 2026-11-15 — Live journey verified from the built bundle: `--demo` logs `started → break started (card=…) → break ended autoClosed=true → break started …`; the break panel is exactly 780×680 at screen centre; content cache written to `~/Library/Application Support/ZikrBreak/wisdom-cache.json`.
- 2026-11-15 — Clean release build (`swift package clean` + `build_app.sh`): zero warnings/errors. Ad-hoc signature verifies (`codesign --verify --deep --strict`); Gatekeeper rejects it as expected for an unsigned/not-notarized build. The zip was extracted to a temp folder and launched successfully (780×680 break panel), proving the artifact is self-contained.
- 2026-11-15 — Handoff artifacts: `dist/ZikrBreak.app`, `dist/ZikrBreak-1.0.0.zip` (632 KB), instructions in `README.md`.
- 2026-11-15 — Feature: network-first content. Bootstrap now always attempts a live fetch (cache is loaded first so a break never waits, then topped up), refresh interval 30 min; `ContentCache.maxCards` / `ContentRepository.maxCards` = **50** with newest-first merge. New tests: "live fetch wins even with a fresh cache", "card pool is capped at 50", "cache is capped at 50" → **34 tests / 332 checks**.
- 2026-11-15 — Feature: instant break. `AppCoordinator.openBreakNow()` (starts a session when idle, no-op during a break), menu item "Open break now" in every non-break phase, Settings header button **বিরতি কার্ড খুলুন**, `--open-break` debug flag. Verified from the built bundle: `started · open break from idle` → `break started · card=…` with the panel at 780×680.
- 2026-11-15 — Universal build: `UNIVERSAL=1 ./Scripts/build_app.sh` produces a fat **x86_64 + arm64** app (both minos 13.0) via two SwiftPM builds + `lipo`, ad-hoc signed, packaged as `dist/ZikrBreak-1.0.0-universal.zip`; `dist/ZikrBreak-1.0.0-arm64.zip` kept as the verified fallback. The Intel slice could not be run here — Rosetta is not installed (`arch -x86_64 /usr/bin/true` → "Bad CPU type in executable").
- 2026-11-15 — Live check of the shipped bundle after a clean prefs/cache reset: fetched 32 cards (18 hadith + 14 Qur'an) and wrote the capped cache; README updated with the network-first policy, 50-card cap, menu/Settings instant-break entry points, universal artifacts, and Gatekeeper/sharing instructions.
- 2026-11-18 — Menu-bar hover fix: the countdown now lives in a fixed-width, monospaced slot sized from the longest configured interval, so the status item no longer changes width while ticking (`20:00` → `3:00`, `10:00` → `9:59`). The open menu takes a snapshot on appearance and only refreshes on phase changes instead of rebuilding on every scheduler tick, which was resetting the hover highlight. Settings window grew to 780×560 for the new System card; offscreen render confirms no clipping.
- 2026-11-18 — Keyboard counting: Space anywhere in the break card calls the counter (local `NSEvent` monitor for focus independence, `FloatingPanel.keyDown` fallback, key repeat ignored); the tap button and Space share the sound setting. New harness test `space key counts a zikr` → **35 tests / 333 checks**.
- 2026-11-18 — System integration: first launch from `/Applications` installs `~/Library/LaunchAgents/com.zikrbreak.app.plist` (default on) so the app starts at login; Settings → সিস্টেম has the toggle, path hint and Login Items shortcut, and re-reads status when the app becomes active. A LaunchAgent is used instead of `SMAppService` because the app is ad-hoc signed and macOS silently refuses to persist ad-hoc `SMAppService` records. Quit/logout/shutdown are observed synchronously (`willTerminate`, `willPowerOff`): timer stops, break/settings windows close. Verified `--show-break --quit-after 2` logs `terminating · timer stopped, windows closed` and exits 0. Added `launch agent is written and removed` test → **36 tests / 340 checks**.- 2026-11-26 — Layout pass: break window widened to **920×680** (Settings **920×560**) because the two columns felt squeezed. `SectionCard` gained `fillHeight`; `BreakView` lets the column row take all remaining height; `ZikrCounterView` and `WisdomCardView` now share the same skeleton — pinned header, a centre-aligned text region that scrolls only when needed, and a pinned footer (counter/actions or ornament + source). Result verified with offscreen renders of the longest hadith and the shortest Qur'an card: both cards span y 90–616, headers align at y 116, and no control or source link is pushed below the fold. The unused gradient scroll hint was removed (it rendered as a dark band in offscreen captures).
