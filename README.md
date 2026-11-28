# 🕌 Prayer Clock

**Live Islamic prayer times, countdown & weather — one codebase for every platform.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Web%20%7C%20Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-brightgreen)](#)
[![API](https://img.shields.io/badge/API-keyless-orange)](#)
[![Flutter](https://img.shields.io/badge/Flutter-3.4%2B-02569B?logo=flutter)](https://flutter.dev)

<p align="center">
  <img src="web/icons/icon.svg" width="96" alt="Prayer Clock icon"/>
</p>

> A modern, open-source prayer-times suite inspired by *My Prayer* and *Al-Moslay* — rebuilt with a **Material 3 Expressive** design, true transparency, live weather, and home-screen widgets on every platform.

---

## ✨ Features

| | |
|---|---|
| 🕋 **All 6 prayers** | Fajr · Sunrise · Dhuhr · Asr · Maghrib · Isha — always visible |
| ⏱️ **Live countdown** | Ticking `HH:MM:SS` to the next prayer, every second |
| 📿 **Hijri + Gregorian** | Both calendars, ±2 day adjustment |
| 🧮 **18 calculation methods** | MWL, ISNA, Umm al-Qura, Karachi, Gulf, Diyanet… |
| 🌙 **Ramadan Isha +30** | Automatic with Umm al-Qura, toggleable elsewhere |
| 📍 **Smart location** | GPS → IP fallback → manual city / lat-lon / timezone |
| 🌦️ **Live weather** | Temp, feels-like, high/low, condition icon |
| 🔔 **Adhan & notifications** | Per-prayer alerts, X-minutes-before reminders, custom audio |
| 🎨 **Material 3 Expressive** | Pill badges, surface hierarchy, tabular numerals |
| 🧩 **Widgets everywhere** | iOS · macOS · Android · (Web/Win/Linux via PWA) |

---

## 📱 Screenshots

<!-- TODO: drop real screenshots into docs/screenshots/ and update these paths -->

| Web / Desktop | Mobile |
|---|---|
| ![Web app](docs/screenshots/web.png) | ![Flutter app](docs/screenshots/mobile.png) |
| *Material 3 Expressive PWA* | *Flutter — Android / iOS* |

| Widget — iOS / macOS | Widget — Android |
|---|---|
| ![iOS widget](docs/screenshots/widget-ios.png) | ![Android widget](docs/screenshots/widget-android.png) |

---

## 🚀 Quick start

### Web app — zero build, works today

```bash
cd web
python3 -m http.server 8080
# → http://localhost:8080
```

Or open `web/index.html` directly. Installable as a PWA (Add to Home Screen).

### Flutter app — Android · iOS · macOS · Windows · Linux

```bash
cd flutter_app
flutter pub get
flutter run
```

---

## 🗂️ Repository layout

```
web/                  Static PWA — Material 3 Expressive (deploy anywhere)
flutter_app/          Flutter app — all mobile + desktop platforms
widgets/
  ios/                SwiftUI WidgetKit extension (iOS + iOS-on-macOS)
  macos/              SwiftUI WidgetKit extension (macOS, liquid-glass materials)
  android/            Kotlin RemoteViews home-screen widget
.github/workflows/    Release CI — web + Android APK/AAB on version tags
```

## 🧩 Widgets

- **iOS / macOS** — SwiftUI WidgetKit, App-Group shared data, `.containerBackground` materials for the liquid-glass look → `widgets/`
- **Android** — `RemoteViews` + `AppWidgetProvider`, synced via `home_widget` → `widgets/android/`
- **Windows / Linux** — pin the PWA or use the Flutter tray icon

See [`widgets/README.md`](widgets/README.md) for drop-in instructions.

## 🔌 APIs (all keyless, no signup)

| Data | Provider |
|---|---|
| Prayer times + Hijri + date converter | [AlAdhan API](https://aladhan.com/prayer-times-api) |
| Weather + city geocoding | [Open-Meteo](https://open-meteo.com) |
| IP geolocation | ipwho.is → ipapi.co fallback |
| Reverse geocoding | BigDataCloud |

Offline: the last schedule + weather are cached locally.

## 📦 Releases

Tag a version to trigger CI:

```bash
git tag v1.0.0 && git push --tags
```

GitHub Actions produces:

- `prayer-clock-web-x.y.z.zip` — deploy to any static host
- `app-*.apk` (per-ABI) + `app-release.aab` — Android

iOS/macOS/Windows/Linux signed builds need certificates — scaffolded in the workflow.

## ⚙️ Settings parity

Calculation method · Asr school · high-latitude adjustment · Ramadan Isha ·
DST mode · 12/24-h · Hijri ±2 · per-prayer offsets · notifications + adhan ·
weather unit/interval · theme/accent · compact mode.

## 📄 License

[MIT](LICENSE)
