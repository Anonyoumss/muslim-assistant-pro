# DESCRIPTION.md — Full Prompt History & Decisions

*Every user request for Muslim Assistant Pro, in order, with what was decided/done.*
*Purpose: context carry-over for any AI agent continuing this project.*

---

## Phase 1 — Initial build ("Muslim Assistant Pro")

**User asked:** Make a web app better than Al-Moslay + "My Prayer" combined.
Public GitHub repo with releases for Android, Windows, Linux, Mac Intel +
Silicon, and widgets for all. Native Swift/Kotlin/Flutter. Material 3
Expressive on web/Windows/Linux/Android, Liquid Glass on iOS/macOS. Name:
"Muslim Assistant Pro". Logo, README like FocusReader-style with screenshots,
CONTRIBUTING.md.

**What happened:**
- Built `web/` PWA (vanilla JS) + `flutter_app/` + widget source dirs
- Created logo (gold crescent + clock hands, M3 gradient)
- Rewrote README, added CONTRIBUTING.md
- Created repo `Anonyoumss/muslim-assistant-pro` (renamed from prayer-clock)
- `release.yml` matrix: Android APK/AAB, Windows zip, Linux tar.gz+deb,
  macOS dmg+zip, iOS unsigned app, web zip — all on `v*` tags
- v1.0.0 shipped; fixed deb version format, macOS .app naming, tarball paths

**Decisions:** GitHub Pages for web; unsigned builds (no certs available).

---

## Phase 2 — Web bug fixes + native pivot

**User reported:** Website "can't get past the first menu", can't detect
location/timezone. Wants everything automatic from system. Asked whether apps
are really native — "I don't want Capacitor, I want native apps for each
system… completely bug free."

**Bugs found & fixed:**
- `.menu{display:flex}`/`.modal{display:flex}` CSS overrode `hidden` attribute
  → modals permanently visible. Added `[hidden]{display:none!important}`.
- `fetch()` had no timeout → hung requests stalled app. Added 9s abort.
- GPS prompted every load even when denied → added `navigator.permissions` check.
- **Timezone collected but never used** — prayer instants computed in browser
  tz instead of location tz. Now uses AlAdhan `meta.timezone` + Intl math.
- Settings modal didn't populate method dropdown; city search didn't refresh.
- Service worker cache bumped v2 + precached assets.

**Native rewrite decision:** User chose full native rewrite over Flutter:
"I want truly native platform apps like SwiftUI for Apple, Kotlin/Compose for
Android, WinUI for Windows, GTK for Linux… Flutter is just working on all of
them, which didn't give me the best experience."

**v1.1.0 shipped:**
- `native/android` — Kotlin/Compose Material 3 + Glance widget + WorkManager
- `native/apple` — SwiftUI + WidgetKit (XcodeGen), App Group sync
- `native/windows` — WinUI 3, Windows App SDK 2.7
- `native/linux` — GTK4/libadwaita Vala + Meson
- All 11 CI jobs green
- Linux/WinUI settings UIs upgraded from stubs to real settings
- Transparency default → opaque everywhere (user: "I don't want transparency
the default… it's only an option in the widget")
- License MIT → **Unlicense** (user: "remove license that limits people")
- GitHub Discussions + issue templates (bug/feature/review) added

---

## Phase 3 — Feature mega-request (4 reference apps)

**User gave 4 repos:** prayer-time-kde-widget, salaatprayertime, prayertimes,
mihrab. Wants combined features:

- **Quran player** — surah/juz/ayah, reciters, sync
- **Mega-settings** — "same exact settings and a whole lot more": location
  (GPS/IP/city-search/coords), volume, adhan sounds, transparency, element
  visibility/order, accent/theme customization
- **Landing page** styled like user's StudySlice repo (`Anonyoumss/studyslicer`)
  — warm paper palette, Fraunces + IBM Plex, pill CTAs, sticky blurred nav
- **Remove Flutter web build entirely**
- Native apps for every OS except iOS already exists; fix/test/publish all
- Mihrab README themes: Misty Sage, Warm Linen, Twilight Mist; Iqama alerts;
  Quran radio coordination

**What was built:**
- `site/index.html` — landing page (~23KB, StudySlice style), screenshots
- `web/app.js` + `index.html` — mega-settings modal: GPS/IP buttons, city
  geocode search, lat/lon/tz, method/school/hlam/ramadan/timeformat/hijri,
  per-prayer offsets, volume slider, sound picker incl. custom file
  (base64 localStorage), test-sound, weather/unit, theme, bg mode/opacity,
  cards style, element visibility toggles, accent incl. custom hex
- `web/quran.js` — Quran player via AlQuran Cloud (176 reciters confirmed)
- Pages workflow: `site/` → root, `web/` → `/app/` (Flutter web removed)
- **Android port:** `data/Quran.kt`, `ui/QuranScreen.kt`, `data/Adhan.kt`
  (MediaPlayer, volume, custom sound file), SettingsRepository +volume/sound,
  SettingsScreen location modes + volume + sound picker, MainActivity
  Quran nav, MainScreen adhan trigger on prayer instant
- **WinUI port:** `QuranApi.cs` + `QuranDialog.cs` (MediaPlayer),
  AppSettings +volume/sound/adhan/notify/locationMode, PrayerApi +geocode
  +GpsLocateAsync (Geolocator), settings dialog rewritten with location
  modes/city search/GPS/IP buttons/volume/sound/test/adhan toggles,
  `location` capability in app.manifest
- **GTK port:** engine +locationMode/volume/sound/adhan/notify, geocode
  (Open-Meteo), gps_locate stub (GeoClue has no Vala bindings → IP fallback),
  Quran via mpv/paplay subprocess streaming, settings page +city search/
  mode dropdown/GPS-IP buttons/adhan section, Quran page in stack
- **Apple port:** `QuranView.swift` (AVPlayer), SettingsView mega-settings
  (location modes, city search, volume, adhan, notify, sound), engine
  +geocode +volume/adhan/notify/sound accessors, ContentView Quran sheet

**v1.2.0 shipped** — all 11 CI jobs green, 15 artifacts.

**CI battle scars (documented in AGENTS.md):**
- Android: `QuranAyah` import, `Int.ifEmpty` → `isEmpty()` guard,
  `LocalContext` in composition, `FlowRow` opt-in
- WinUI: missing `Windows.Foundation.Collections` + `System.Text.Json`
  usings, `ToolTipService.ToolTip` invalid in initializer, forward-declared
  `ContentDialog?`, `AudioUrl` arity, `GetAyahsAsync` edition param type
- Apple: `async let` throwing calls → `try?`
- Linux Vala: `geoclue-2.0` dep not usable → dropped; `GLib.Process` not a
  type → `Process.spawn_command_line_async/sync`; `Json.Array`
  `get_n_elements`/`get_object` → `get_length`/`get_element`; `KeyFile`
  getters throw → `has_key` + try/catch; `Gtk.StringList`/`DropDown` ctor
  args; `get_selected()` uint→int casts; `Gee` no array generics → GeoHit
  class; `save_to_stream` → replaced download with direct mpv URL streaming
- Transient GitHub artifact-upload timeout on native-apple → re-run passed

---

## Standing user preferences (apply to ALL future work)

1. True native per-platform — Kotlin/Compose, SwiftUI, WinUI, GTK. Flutter is
   fallback only, never the flagship.
2. Material 3 Expressive everywhere except Apple (Liquid Glass).
3. Mega-settings on every platform — location modes, volume, sounds,
   customization. No stub settings pages.
4. Quran player on every platform.
5. Transparency opt-in, never default.
6. Unlicense — public domain, no restrictions.
7. Keyless APIs only.
8. GitHub Discussions + issue templates for reviews/feedback.
9. User tests on real devices and reports bugs — agent cannot runtime-test
   (no toolchains/devices on this machine).
10. Wants honest reporting — no "bug-free" promises without verification.

## Open threads / next steps

- User to install v1.2.0 artifacts and report runtime bugs
- GTK: wire adhan trigger on prayer arrival; Quran ayah-tap playback
- Signed releases (Apple certs, Android keystore, Windows signing)
- MSI/AppImage scaffolds; widget deep-links; localization/RTL; Qibla opt-in
