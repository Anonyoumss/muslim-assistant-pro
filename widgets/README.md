# Native Widgets

Drop-in widget code for each platform. The Flutter app also syncs data to the
Android home-screen widget via the `home_widget` plugin.

## iOS / iOS-on-macOS (`ios/PrayerWidget.swift`)

1. In Xcode: File → New → Target → **Widget Extension** (SwiftUI).
2. Replace the generated widget code with `PrayerWidget.swift`.
3. Add an App Group (`group.com.muslimassistant.pro`) to both the app and the
   widget extension; the widget reads `nextPrayer`, `countdown`, `location`
   from shared `UserDefaults`.
4. In the app, write the same keys via `home_widget` / `UserDefaults(suiteName:)`.

## macOS (`macos/PrayerWidget.swift`)

Same as iOS — WidgetKit on macOS uses the identical SwiftUI API. Add the file
to a macOS Widget Extension target. For the "liquid glass" look, use
`.glassEffect()` / materials on macOS 26+ or `NSVisualEffectView`-style
materials via `ContainerRelativeShape` + `.ultraThinMaterial` backgrounds.

## Android (`android/PrayerWidget.kt` + `PrayerWidgetProvider.kt`)

Add to your app module (or a standalone widget app):

- `PrayerWidget.kt` — `RemoteViews` layout inflated from `res/layout/widget_prayer.xml`
- `PrayerWidgetProvider.kt` — `AppWidgetProvider` that reads prayer data from
  `SharedPreferences` (written by the Flutter app through `home_widget`) and
  refreshes every 30 min via `WorkManager`/`AlarmManager`.
- Register the receiver + `appwidget-provider` XML in `AndroidManifest.xml`
  (see `widgets/README.md`).

## Windows / Linux

No native widget API is used here. Options:

- Pin the **PWA** (`web/`) to the taskbar/start menu — it installs standalone.
- The Flutter desktop app can register a tray icon (add `tray_manager` plugin)
  showing next prayer + countdown.
- Windows: a WinUI 3 / UWP widget is possible but out of scope for v1.

## Keeping widgets in sync

The apps write a small JSON blob to shared storage on each refresh:

```json
{ "nextPrayer": "Asr", "nextTime": "15:58", "countdown": "02:14:10",
  "location": "Riyadh, Saudi Arabia", "weather": "24°C ☀" }
```

Widgets render this and schedule their own refresh timers.
