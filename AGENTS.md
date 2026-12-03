# AGENTS.md — Muslim Assistant Pro

*Read this first. It is the operating context for any AI agent working on this repo.*

## What this project is

**Muslim Assistant Pro** — a multi-platform Islamic prayer-times companion with a
Quran audio player. Monorepo at
https://github.com/Anonyoumss/muslim-assistant-pro (public, Unlicense).

The user wants **true native apps** — explicitly rejected Flutter as the
primary experience ("Flutter ain't really doing Material 3 Expressive or Liquid
Glass"). Flutter is kept only as a fallback build. Do not suggest replacing
native code with Flutter or Capacitor/webview wrappers.

## Repository layout

| Path | What |
|---|---|
| `site/` | Landing page — deployed at Pages root. StudySlice-style design |
| `web/` | PWA (vanilla JS, Material 3 Expressive) — deployed at `/app/` |
| `flutter_app/` | Flutter fallback app (all platforms) |
| `native/android/` | Kotlin + Compose + Glance widget + WorkManager |
| `native/apple/` | SwiftUI + WidgetKit (XcodeGen `project.yml`, App Group) |
| `native/windows/` | WinUI 3, C#, Windows App SDK 2.7 |
| `native/linux/` | GTK4 + libadwaita, Vala + Meson |
| `docs/API.md` | Shared keyless API contract — all platforms must match it |
| `PROJECT_STATE.md` | Detailed architecture/features/bugs/next-steps |
| `DESCRIPTION.md` | Full history of user prompts/decisions |
| `widgets/` | Widget reference + sync contract |

## Design language

- **Material 3 Expressive** for Android/Web/Windows/Linux
- **Liquid Glass** for iOS/macOS (`glassEffect`, `.containerBackground`)
- Landing page: warm paper palette, Fraunces serif + IBM Plex fonts,
  pill CTAs, sticky blurred nav (sampled from user's StudySlice repo)
- Reference apps the user admires: prayer-time-kde-widget (KDE plasmoid),
  salaatprayertime, prayertimes, mihrab (themes like Misty Sage/Warm Linen)

## Hard rules from the user

1. **No API keys** — everything must work keyless (AlAdhan, Open-Meteo,
   ipwho.is, BigDataCloud, AlQuran Cloud, islamic.network CDN)
2. **Native only** for flagship apps — Kotlin/SwiftUI/WinUI/GTK, not wrappers
3. **Mega-settings everywhere** — location (GPS/IP/city-search/coords),
   volume, adhan sounds, per-prayer offsets, accent/theme customization
4. **Quran player everywhere** — surah/juz/ayah, reciters, synced playback
5. **Transparency is opt-in only** — never default (user explicitly rejected it)
6. **Unlicense** — user removed MIT deliberately; do not re-add restrictions
7. GitHub Discussions + issue templates (bug/feature/review) exist — use them

## Verification workflow

- **No local toolchains** on the dev machine — no Android SDK/JDK, no valac,
  no Xcode. Everything is verified via GitHub Actions only.
- CI: `gh workflow run release.yml` (dispatch) or push tag `v*` → builds all
  platforms, uploads artifacts + GitHub Release.
- Pages: `pages.yml` auto-deploys on push to master when `site/` or `web/`
  change.
- `node --check web/app.js web/quran.js` works locally for JS sanity.
- Headless Chrome is available for DOM/JS verification of the web app.

## CI gotchas (learned the hard way — check before editing)

- **Vala**: `Process.spawn_command_line_async/sync` (statics, not `new`);
  `Json.Array` → `get_length()`/`get_element(i)`; `KeyFile` getters throw →
  guard with `has_key()` + try/catch; `Gtk.StringList(new string[0])` and
  `Gtk.DropDown(null, null)` need explicit args; `get_selected()` returns
  `uint` → cast to `int`; no array generics in `Gee`; `DateTime.now_local()`;
  signal syntax is `button.clicked.connect(...)`, not `connect("clicked")`.
- **Kotlin**: `Int.ifEmpty` doesn't exist; `FlowRow` needs
  `@OptIn(ExperimentalLayoutApi::class)`; `LocalContext.current` must be
  captured in composition, not inside `LaunchedEffect`.
- **WinUI**: needs `using Windows.Foundation.Collections;` (IPropertySet) and
  `using System.Text.Json;`; SDK pinned to 8 via `global.json`; declare
  forward-referenced locals (`ContentDialog? dlg = null`) before lambdas.
- **Swift**: `async let` with throwing calls needs `try?`/`try`.
- **Actions**: artifact-upload timeouts are transient — re-run the job.

## Current state

- Latest release: **v1.2.0** — all 11 CI jobs green, 15 artifacts
- Everything compile-verified; **nothing runtime-tested** — user tests on
  real devices and reports bugs
- Known gaps are listed in `PROJECT_STATE.md` § Known bugs
