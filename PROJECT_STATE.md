# Muslim Assistant Pro — Project State

*Last updated: 2026-12-03 · Latest release: v1.2.0*

## Overview

Prayer-times companion app with a Quran audio player, built as a multi-platform
monorepo. Every platform is a **true native implementation** (no webviews,
no Capacitor) plus a Flutter fallback codebase and a vanilla-JS PWA.

- **Repo:** https://github.com/Anonyoumss/muslim-assistant-pro
- **License:** Unlicense (public domain)
- **Live site:** https://anonyoumss.github.io/muslim-assistant-pro/ (landing)
  and https://anonyoumss.github.io/muslim-assistant-pro/app/ (PWA)

## Repository layout

```
site/            Landing page (StudySlice-style: paper palette, Fraunces +
                 IBM Plex, pill CTAs, sticky blurred nav). Deployed at Pages root.
web/             PWA — vanilla HTML/CSS/JS, Material 3 Expressive, service
                 worker (cache v3). Deployed at /app/.
flutter_app/     Flutter 3 app (fallback build for all platforms).
native/
  android/       Kotlin + Jetpack Compose (Material 3) + Glance widget +
                 WorkManager refresh + DataStore settings.
  apple/         SwiftUI app + WidgetKit extension (XcodeGen project.yml,
                 App Group shared storage, liquid-glass materials).
  windows/       WinUI 3 (C#, Windows App SDK 2.7, net8.0-windows, Mica).
  linux/         GTK4 + libadwaita (Vala + Meson, libsoup-3.0).
docs/            API contract (docs/API.md), widget schema, screenshots.
widgets/         Widget source reference + sync contract.
.github/workflows/
  pages.yml      Deploys site/ → Pages root, web/ → /app/ on push to master.
  release.yml    Tag-triggered matrix build for every platform.
```

## Architecture

### Shared API contract (`docs/API.md`)

All platforms implement the same keyless backend stack:

| Service | Used for |
|---|---|
| `api.aladhan.com/v1` | Prayer timings + Hijri date |
| `api.open-meteo.com` | Weather + city geocoding |
| `ipwho.is` / `ipapi.co` | IP geolocation fallback |
| `api.bigdatacloud.net` | Reverse geocoding |
| `api.alquran.cloud/v1` | Quran metadata (surahs, editions) |
| `cdn.islamic.network/quran/audio*` | Quran audio streaming |

No API keys, no accounts, no tracking. Each app caches last-good payload and
shows it when offline.

### Data flow

- Apps fetch timings → compute prayer instants in the **location's timezone**
  (not the device's) → derive per-prayer status (next/active/upcoming/past) +
  relative times → render hero card + prayer rows + live countdown.
- Widget data flows through a shared payload: Android via Glance/DataStore +
  WorkManager; Apple via `WidgetPayload.swift` → App Group JSON file.

### Settings model (all platforms)

- Calculation method (18 AlAdhan methods), Asr school, per-prayer minute
  offsets, Hijri ±N, Ramadan Isha +30, DST mode, timezone override
- Location modes: `auto` (GPS→IP), `gps`, `ip`, `manual` (saved lat/lon/name)
  + city search
- Adhan & alerts: notify toggle, adhan toggle, volume 0–100, sound picker
  (bell/chime/bong + custom file on web/Android)
- Appearance: dark/light theme, accent color (incl. custom hex on web),
  background opacity/cards/visibility toggles (web)

## Completed features

- [x] Landing page (StudySlice-inspired design) at Pages root
- [x] PWA at `/app/` — mega-settings modal, Quran player modal, M3 Expressive
- [x] Quran player on all platforms: surah picker (114), ~60 reciters,
      per-ayah playback + whole-surah playback, text editions
      (quran-uthmani / en.sahih / fr.hamidullah)
- [x] Android: full Compose UI, Glance home-screen widget, WorkManager
      refresh, adhan `MediaPlayer` with volume + custom sound file
- [x] Apple: SwiftUI app + WidgetKit extension, `AVPlayer` Quran, CLLocation
      GPS, city geocoding, App-Group widget sync
- [x] Windows: WinUI 3 app, `MediaPlayer` Quran dialog, `Geolocator` GPS
      (location capability declared), IP fallback, city search, Mica backdrop
- [x] Linux: GTK4/libadwaita app, Quran via `mpv`/`paplay` subprocess,
      city search, IP/manual location, settings.conf persistence
- [x] CI: `pages.yml` + `release.yml` — all 11 jobs green on v1.2.0
      (native-android/apple/windows/linux, Flutter android/ios/macos/
      windows/linux, web, widgets-check)
- [x] v1.2.0 release published with 15 artifacts

## Known bugs / limitations

1. **No runtime verification** — everything is compile-verified in CI only.
   No device/simulator testing has been done. Expect a fix round.
2. **GTK GPS** — GeoClue has no usable Vala bindings on the CI image;
   "GPS only" mode falls back to IP. Desktops rarely have GPS anyway.
3. **GTK Quran audio** — requires `mpv` or `pulseaudio-utils` installed;
   otherwise shows "No audio player" message.
4. **GTK adhan** — `play_test_sound` exists but prayer-time adhan firing is
   not wired (unlike Android/WinUI/Apple/web which trigger on countdown).
5. **Apple iOS** — unsigned `.app` only (needs Apple Developer certs for
   store/TestFlight). macOS same.
6. **Windows MSI / Linux AppImage** — commented scaffolds only; ships zip
   and tarball+deb.
7. **Widgets** — compile-verified but not runtime-verified; Android widget
   sync uses WorkManager+DataStore, Apple uses App Group file.
8. **Flutter app** — still the older single-screen core; kept as fallback,
   not feature-parity with native apps.
9. **Timezone edge cases** — apps use AlAdhan `meta.timezone` with manual
   override; unusual tz strings fall back to device tz.
10. **Quran surah audio on GTK** — plays whole surah via mpv; per-ayah
    list exists but ayah-tap playback not wired in the GTK UI.

## Next steps

- [ ] **User device testing** — install v1.2.0 artifacts (Android APK, Linux
      tarball, Windows zip, macOS dmg) and report bugs
- [ ] Wire GTK adhan trigger on prayer-time arrival (needs a tick timer +
      notification daemon or sound playback hook)
- [ ] GTK Quran ayah-tap playback (engine method exists: `quran_play_ayah`)
- [ ] Signed releases: Apple certs, Android upload keystore, Windows signing
- [ ] MSI installer (WiX) + AppImage scaffolds
- [ ] Localization/RTL, Qibla (opt-in), per-prayer custom ringtones
- [ ] Consider dropping `flutter_app/` Flutter-web remnants if PWA suffices
- [ ] Widget deep-links (tap widget → open app at next prayer)

## CI notes / gotchas learned

- Vala: no `GLib.Process` type — use `Process.spawn_command_line_async/sync`
  (static); `Json.Array` uses `get_length()`/`get_element(i)`; `KeyFile`
  getters throw — guard with `has_key()` + try/catch; `Gtk.StringList`/
  `DropDown` constructors need explicit args (`new string[0]`, `null, null`);
  `get_selected()` returns `uint` — cast to `int`; no array generics in Gee.
- Kotlin: `Int.ifEmpty` doesn't exist — guard with `isEmpty()` first;
  `FlowRow` needs `ExperimentalLayoutApi` opt-in.
- WinUI: `Windows.Foundation.Collections.IPropertySet` needs explicit using;
  `System.Text.Json` needs explicit using; SDK pinned to 8 via `global.json`.
- Swift: `async let` with throwing calls needs `try?`/`try` handling.
- GitHub Actions: artifact-upload timeouts are transient — just re-run.
