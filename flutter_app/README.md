# Muslim Assistant Pro — Flutter app

Cross-platform app (Android, iOS, macOS, Windows, Linux) sharing the same
keyless APIs as the web app: AlAdhan prayer times + Hijri, Open-Meteo weather,
IP geolocation.

## Run

```bash
flutter pub get
flutter run            # pick device/desktop target
```

## Build

```bash
flutter build apk --release                 # Android
flutter build appbundle --release           # Android store
flutter build ios --release                 # iOS (needs macOS + signing)
flutter build macos --release               # macOS (needs macOS + signing)
flutter build windows --release             # Windows (needs Windows)
flutter build linux --release               # Linux (needs Linux)
```

## Home-screen widget (Android)

The app uses `home_widget` to push `nextPrayer`, `nextTime`, `countdown`,
`location`, `weather` into `HomeWidgetPreferences`. Add the native receiver +
layout from `../widgets/android/` to the generated `android/` module.

## iOS/macOS widgets

See `../widgets/` — SwiftUI WidgetKit extension reading the same keys from the
App Group suite. Write them from Dart with `home_widget.saveWidgetData()`.

## Settings

Persisted via `shared_preferences`. City search, method, school, high-latitude,
Ramadan Isha +30, DST, per-prayer offsets, Hijri adjust, notifications, adhan.
