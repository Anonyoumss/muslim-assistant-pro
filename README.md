# Prayer Clock — Prayer Times & Adhan

A modern, open-source prayer-times app suite: **web PWA**, **Android**, **iOS**,
**macOS**, **Windows**, and **Linux** — with home-screen/desktop widgets and a
Material 3 Expressive design language.

> Live prayer times (AlAdhan API), live weather (Open-Meteo), Hijri + Gregorian
> dates, next-prayer countdown, per-prayer notifications and adhan audio.
> All APIs are keyless — works out of the box.

## Repository layout

```
web/                 Static PWA (Material 3 Expressive) — deploy anywhere
flutter_app/         Flutter app: Android, iOS, macOS, Windows, Linux
widgets/
  ios/               SwiftUI WidgetKit extension (iOS + iOS-on-macOS)
  macos/             SwiftUI WidgetKit extension (macOS)
  android/           Kotlin RemoteViews home-screen widget
.github/workflows/   Release CI (web + Android APK/AAB)
scripts/             Helper build scripts
```

## Quick start

### Web app (works today, zero build)

```bash
cd web
python3 -m http.server 8080
# open http://localhost:8080
```

Or just open `web/index.html`. It's installable as a PWA.

### Flutter app

```bash
cd flutter_app
flutter pub get
flutter run            # pick a device/desktop target
```

See `flutter_app/README.md` for per-platform build instructions.

## Features

- All 6 prayers (Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha) with live
  `in 2h 14m` / `Now` / `ago` statuses and a ticking next-prayer countdown
- 18 AlAdhan calculation methods, Shafi'i/Hanafi Asr, high-latitude adjustment,
  per-prayer offsets, Hijri ±2 days, Ramadan Isha +30
- GPS (where available) + IP geolocation + manual city/lat-lon/timezone
- Weather: temp, feels-like, high/low, condition (Open-Meteo, keyless)
- Adhan & desktop notifications with pre-prayer reminders
- Material 3 Expressive UI; dark/light themes

## Widgets

- **iOS / macOS**: SwiftUI WidgetKit code in `widgets/ios` and `widgets/macos` —
  drop into your Xcode widget extension target (see `widgets/README.md`).
- **Android**: Kotlin `RemoteViews` widget in `widgets/android` — add to your
  app module or build standalone (see `widgets/README.md`).
- **Windows / Linux**: use the Flutter desktop app's tray/panel presence or
  pin the PWA; native widgets are planned.

## Releases

GitHub Actions (`.github/workflows/release.yml`) builds:

- Web app → GitHub Pages / release artifact (zip)
- Android → APK + AAB

Tag a release (`git tag v1.0.0 && git push --tags`) to trigger builds.
iOS/macOS/Windows/Linux artifacts require signing certs — see workflow comments.

## License

MIT
