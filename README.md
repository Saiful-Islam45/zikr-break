# Zikr Break

A native macOS menu-bar app that turns every work interval into a small act of remembrance.

Every **20 minutes** it opens a **3-minute** break card with:

- a **dhikr counter** — random phrase, Arabic + transliteration + Bangla/English meaning, tap to count, reset or re-roll, today's total;
- a **wisdom card** — an authentic hadith or Qur'an verse in Arabic + Bangla + English, with a **clickable source link** and attribution;
- a live break countdown; the card closes by itself when the break ends (configurable).

No Electron, no web view, no account, no tracking. Built with SwiftUI + AppKit.

---

## Install & run (end users)

1. Unzip `ZikrBreak-1.0.0-universal.zip` (Apple silicon **and** Intel) — or the smaller `ZikrBreak-1.0.0-arm64.zip` on Apple silicon — or use `ZikrBreak.app` directly.
2. Drag **Zikr Break.app** into `/Applications`.
3. Open it. There is **no Dock icon** — look for the **crescent moon in the menu bar**.
4. The work cycle starts automatically; the countdown appears next to the crescent. Use the menu to pause, open the break card, or stop.
5. After 20 minutes the break card opens. Count with a click or the **Space** key, read, then either close it or wait for auto-close.
6. Need a break right now? Choose **Open break now** in the menu (available in every phase except during a break) or press **বিরতি কার্ড খুলুন** at the top of Settings.
7. **Settings…** changes work/break length, auto-close, sound, English translation, refreshes content, and controls **launch at login**.
8. The app registers itself to **launch at login** on first run from `/Applications` using a per-user LaunchAgent; the toggle is in **Settings → সিস্টেম**. macOS may list it under **System Settings → General → Login Items** — leave it enabled. Quitting, logging out or shutting down stops the timer and closes the windows cleanly.

> The build is ad-hoc signed (no Apple Developer ID). If macOS blocks a downloaded copy,
> right-click the app → **Open**, or run `xattr -dr com.apple.quarantine /Applications/ZikrBreak.app`.

### Menu-bar actions

| Phase | Actions |
|---|---|
| Idle | Start session · **Open break now** |
| Working | Pause · **Open break now** · Stop session |
| Paused | Resume · **Open break now** · Stop session |
| On break | End break |
| Always | Settings… · Quit |

**Open break now** starts a session if the app was idle, then shows the break card immediately — so a break is one click away at any moment.

---

## Behaviour details

- **Auto-start.** The 20-minute cycle begins when the app launches (including when macOS launches it at login). Turn off *চালু হলে টাইমার শুরু* in Settings to start sessions manually.
- **Launch at login.** Registration is on by default for an app in `/Applications`; toggle it in **Settings → সিস্টেম**. A per-user LaunchAgent (`~/Library/LaunchAgents/com.zikrbreak.app.plist`) is used instead of `SMAppService` because the build is ad-hoc signed — `SMAppService` reports success for ad-hoc bundles but macOS silently drops the record. The plist is rewritten on launch, so moving the app updates the path.
- **Clean shutdown.** On quit, logout, restart or power off the timer is cancelled and all windows are closed; the next launch starts a fresh interval.
- **Menu bar.** The countdown uses a fixed-width, monospaced slot so the status item never changes size while it ticks — the hover highlight and hit area stay aligned with the label.
- **Deadline-based timer.** The remaining time is derived from wall-clock deadlines, not tick counts, so it stays correct through UI stalls. Waking from sleep re-evaluates the deadline instead of drifting.
- **Keyboard.** Press **Space** anywhere in the break card to count one dhikr (key repeat is ignored). The on-screen counter button does the same.
- **Balanced layout.** The break window is 920×680. The dhikr and wisdom cards stretch to the same height, their headers align, and the source row is pinned to the bottom of each card; long texts scroll between them so the controls and provenance never move. Settings matches at 920×560.
- **Auto-close on by default.** At 0:00 the break card closes and the next work interval starts. Turn it off in Settings to keep the card until you press **কাজে ফিরুন**.
- **Pause freezes** the remaining work time; resume continues from the same point.
- **Per-break zikr.** Each break starts a different phrase with a fresh counter; the day's total accumulates in `UserDefaults`.
- **Target ring** only appears for phrases whose narration specifies a count (e.g. 100×).

## Content & sources

| Content | Source | Notes |
|---|---|---|
| Hadith | [HadeethEnc.com](https://hadeethenc.com/bn/home) API v1 | Bangla + English, text shown **verbatim**, `HadeethEnc.com` credited on every card, link to the original hadith page |
| Qur'an | [AlQuran Cloud](https://alquran.cloud) | `quran-uthmani`, `bn.bengali` (Muhiuddin Khan), `en.sahih` (Saheeh International); link to quran.com |
| Dhikr references | [Sunnah.com](https://sunnah.com) | each phrase carries its hadith reference and grade |

The app ships with **10 dhikr** and **23 verified cards** (10 hadith + 13 Qur'an verses) as an always-available bundled fallback.

**Content policy — network first, cache second, bundle last:**

1. **Online:** every launch (and every 30 minutes during a long session) fetches fresh hadith and verses from the two APIs.
2. **Offline:** the last successful fetch is served from disk, so the card pool keeps working with no network.
3. **First run, no network:** the bundled cards are used.

The offline cache holds **at most 50 cards** (new cards replace the oldest), and the in-memory pool is capped at the same 50, so the app stays fast and API usage stays polite. A failed refresh never removes content and never fabricates a card. Very long hadith narrations are skipped rather than truncated, so the text always stays verbatim.

Cache: `~/Library/Application Support/ZikrBreak/wisdom-cache.json` (max 50 cards)
Settings: `defaults read com.zikrbreak.app`

## Privacy

No analytics, no accounts, no identifiers. The only network requests are the public HadeethEnc and AlQuran Cloud endpoints described above; settings and the counter stay on your Mac.

---

## Build from source (macOS 13+)

Requires Xcode **or** Command Line Tools with Swift 6 (this project was built with Swift 6.3.3 CLT only).

```bash
swift build                       # debug binary
./Scripts/build_app.sh            # release app bundle + arm64 zip in dist/
UNIVERSAL=1 ./Scripts/build_app.sh  # universal (arm64 + x86_64) app + zip
```

`build_app.sh` assembles a real `.app` (Info.plist, icns, JSON resources), ad-hoc signs it, and packages a zip in `dist/`:

| Command | App | Zip |
|---|---|---|
| `./Scripts/build_app.sh` | `dist/ZikrBreak.app` (arm64) | `dist/ZikrBreak-1.0.0-arm64.zip` |
| `UNIVERSAL=1 ./Scripts/build_app.sh` | `dist/ZikrBreak.app` (x86_64 + arm64) | `dist/ZikrBreak-1.0.0-universal.zip` |

The universal build runs two SwiftPM builds (one per architecture) and joins them with `lipo`, because a single multi-`--arch` invocation is not supported by the Command Line Tools toolchain. Verify with:

```bash
lipo -info dist/ZikrBreak.app/Contents/MacOS/ZikrBreak
# Architectures in the fat file: … are: x86_64 arm64
codesign --verify --deep --strict dist/ZikrBreak.app
```

### Tests

XCTest / swift-testing are not available with Command Line Tools only, so the test suite ships inside the debug binary:

```bash
swift run ZikrBreak --self-test
# PASS — 36 tests, 340 checks
```

Covers scheduler transitions and deadline math, pause/resume/wake, auto-close on/off, zikr counting and persistence, the Space shortcut, launch-agent writing/removal, content integrity (every card sourced, attribution preserved), provider payload mapping, network-first refresh, 50-card pool/cache caps, cache round-trip, oversize filtering, settings defaults/clamping.

### Developer flags

| Flag | Purpose |
|---|---|
| `--demo` | 6 s work / 15 s break cycle, auto-start (fast journey check) |
| `--show-break` | Open the break card immediately |
| `--open-break` | Open the break card from idle (exercises the instant-break action) |
| `--show-settings` | Open the settings window immediately |
| `--render-break <png> [--card <id>]` | Render the break screen offscreen for design review |
| `--render-settings <png>` | Render the settings screen offscreen |
| `--quit-after <seconds>` | Quit automatically after the given delay (debug only; exercises shutdown cleanup) |
| `--self-test` | Run the test suite and exit |

Demo run logs go to stderr (`[ZikrBreak] started … / break started … / break ended …`).

## Sharing the build

Send **one file**: `dist/ZikrBreak-1.0.0-universal.zip` (~1 MB, x86_64 + arm64, macOS 13+).

1. The recipient unzips it and drags **Zikr Break.app** to `/Applications`.
2. First launch is blocked by Gatekeeper because the app is **ad-hoc signed, not notarized** (no Apple Developer ID here). The recipient either:
   - right-clicks **Zikr Break.app** → **Open** → **Open** again, or
   - runs `xattr -dr com.apple.quarantine /Applications/ZikrBreak.app` once, then opens normally.
3. Afterwards it launches with a double-click and shows the crescent in the menu bar. On that first `/Applications` launch it also installs its login item, so the next login starts it automatically; turn that off in **Settings → সিস্টেম** if unwanted.

For distribution without that warning, the app must be signed with a Developer ID certificate and notarized (`codesign --deep --options runtime --sign "Developer ID Application: …"`, `xcrun notarytool submit`, `xcrun stapler staple`). The bundle already contains everything else needed.

## Project layout

```
Sources/ZikrBreak/
  App/            entry point, coordinator, window controllers
  Core/
    Models/       Zikr, WisdomCard, SourceRef
    Settings/     UserDefaults-backed settings
    Scheduling/   Clock + BreakScheduler state machine
    Content/      cache, HadeethEnc/AlQuran providers, repository, bundled JSON loading
    System/       launch-at-login LaunchAgent management
    Zikr/         zikr library + counter session
  UI/             theme, views, menu bar
  Resources/      zikr.json, wisdom_fallback.json
  Dev/            self-tests + offscreen renderer (debug builds only)
Scripts/          build_app.sh, make_icon.sh
Support/          Info.plist, AppIcon.icns
development/      PLAN.md (sprints, tasks, progress log), API data snapshots
```
