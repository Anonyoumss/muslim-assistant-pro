<div align="center">

<img src="assets/logo.svg" width="120" alt="Muslim Assistant Pro logo"/>

# Muslim Assistant Pro

**Live Islamic prayer times, countdowns, Hijri calendar & weather — one codebase for every platform.**

[![License: Unlicense](https://img.shields.io/badge/License-Unlicense-blue.svg)](LICENSE)
[![Site](https://img.shields.io/badge/site-Landing%20%C2%B7%20GitHub%20Pages-4285F4?logo=githubpages&logoColor=white)](https://anonyoumss.github.io/muslim-assistant-pro/)
[![Web app](https://img.shields.io/badge/web-PWA%20%C2%B7%20Material%203-4285F4?logo=googlechrome&logoColor=white)](https://anonyoumss.github.io/muslim-assistant-pro/app/)
[![Flutter](https://img.shields.io/badge/app-Flutter%203-02569B?logo=flutter&logoColor=white)](flutter_app/)
[![Android](https://img.shields.io/badge/Android-APK%20%2B%20AAB-3DDC84?logo=android&logoColor=white)](#releases)
[![Apple](https://img.shields.io/badge/iOS%20%26%20macOS-WidgetKit-black?logo=apple)](widgets/)
[![Release](https://img.shields.io/github/v/release/Anonyoumss/muslim-assistant-pro?include_prereleases)](https://github.com/Anonyoumss/muslim-assistant-pro/releases)

*Free • Open source • No API keys • Works offline*

</div>

---

## 🎯 What it does

Muslim Assistant Pro is a prayer-times companion built to out-feature the popular
*My Prayer* and *Al-Moslay* apps — accurate calculation across **18 scholarly
methods**, a live ticking countdown, Hijri + Gregorian dates, real-time weather,
adhan notifications, and **native home-screen widgets on every platform**.

| | Feature | Details |
|---|---|---|
| 🕋 | **All 5 prayers** | Fajr · Sunrise · Dhuhr · Asr · Maghrib · Isha — always visible, never just Fajr |
| ⏱️ | **Live countdown** | Per-second `HH:MM:SS` to next prayer + "in 2h 14m" / "Now" / "ago" per row |
| 📿 | **Hijri calendar** | AlAdhan Hijri date, ±2-day adjustment, Hijri↔Gregorian converter |
| 🧮 | **18 methods** | MWL, ISNA, Umm al-Qura, Karachi, Egypt, France, Kuwait, Gulf, Diyanet… |
| 🌙 | **Smart adjustments** | Ramadan Isha +30 (Umm al-Qura), Asr school (Shafi'i/Hanafi), high-latitude rules, DST modes |
| 🎚️ | **Manual offsets** | Per-prayer ±60 min for any calculation drift or local convention |
| 📍 | **Smart location** | GPS → IP → city search → manual lat/lon, per-mode override (GPS-only / IP-only / saved) |
| 📖 | **Quran player** | Surah/juz browsing, 176 reciters, synced ayah audio (AlQuran Cloud) on every platform |
| 🎚️ | **Mega-settings** | Volume slider, adhan sound picker (incl. custom file on web/Android), notification toggles, accent color + background styling |
| 🌦️ | **Live weather** | Temp, feels-like, high/low, condition icon (Open-Meteo) |
| 🔔 | **Adhan & alerts** | Per-prayer notifications, X-minutes-before reminders, custom audio |
| 🎨 | **Material 3 Expressive** | Pill badges, surface hierarchy, tabular numerals, dark/light themes |
| 🧊 | **Liquid Glass** | Native SwiftUI WidgetKit widgets with `.containerBackground` materials on iOS/macOS |
| 🧩 | **Widgets everywhere** | iOS · macOS · Android home screen · Web/Windows/Linux via PWA |
| 📶 | **Works offline** | Last schedule + weather cached locally |

---

## 📸 Screenshots

> Drop captures into `docs/screenshots/` — paths below match the convention.

| Web / Desktop | Mobile |
|---|---|
| ![Web](docs/screenshots/web.png) | ![Flutter](docs/screenshots/mobile.png) |

*Widget screenshots coming soon — see [`widgets/`](widgets/).

---

## 🚀 Get it

### 🌐 Web app — instant, no install

The **landing page** is at the repo root; the **PWA** lives at `/app/` — both
on **GitHub Pages**:

- **Landing page:** https://anonyoumss.github.io/muslim-assistant-pro/
- **Web app (PWA, Material 3 Expressive):** https://anonyoumss.github.io/muslim-assistant-pro/app/

Or run the PWA locally:

```bash
cd web && python3 -m http.server 8080
```

Installable PWA — "Add to Home Screen" gives you an app icon + offline support.

### 📱 Android

Download `muslim-assistant-pro-*-release.apk` (per-ABI) or the `.aab` from
[Releases](https://github.com/Anonyoumss/muslim-assistant-pro/releases).

### 🖥️ Native desktop & mobile apps

Each platform also ships a **true native app** (not a webview):

| Platform | App | UI toolkit |
|---|---|---|
| Android | Kotlin + Jetpack Compose + Glance widget | Material 3 Expressive |
| iOS / macOS | SwiftUI + WidgetKit | Liquid Glass |
| Windows | WinUI 3 (C#) | Windows App SDK |
| Linux | GTK4 + libadwaita (Vala) | GNOME HIG |

Plus the original **Flutter** build as an alternative on every platform.

Download from [Releases](https://github.com/Anonyoumss/muslim-assistant-pro/releases) —
`.zip`/`.dmg` (macOS), `.tar.gz` (Linux), `.zip` (Windows), unsigned
`.zip` (iOS `.app`). Signed builds require maintainer certificates — see
[CONTRIBUTING.md](CONTRIBUTING.md).

### 🧩 Widgets

- **iOS & macOS** — SwiftUI WidgetKit extension, App-Group shared data,
  liquid-glass materials → [`widgets/ios`](widgets/ios), [`widgets/macos`](widgets/macos)
- **Android** — Kotlin `RemoteViews` + `AppWidgetProvider`, synced via `home_widget`
  → [`widgets/android`](widgets/android)

---

## 🛠️ Tech stack

| Layer | Tech |
|---|---|
| Web app | Vanilla HTML/CSS/JS PWA, Material 3 Expressive, service worker |
| Mobile/desktop app | Flutter 3 (Material 3), `http`, `shared_preferences` |
| Native Android | Kotlin + Jetpack Compose (Material 3) + Glance widget + WorkManager |
| Native Apple | SwiftUI + WidgetKit, App Group shared storage |
| Native Windows | WinUI 3 / Windows App SDK 2.7 |
| Native Linux | Vala + GTK4 + libadwaita, libsoup-3.0 |
| Apple widgets | SwiftUI + WidgetKit, `.containerBackground` liquid glass |
| Android widget | Kotlin `AppWidgetProvider` + `RemoteViews` |
| APIs | AlAdhan (prayer/Hijri), Open-Meteo (weather/geocoding), ipwho.is/ipapi.co, BigDataCloud |
| CI | GitHub Actions — builds every platform on version tags |

## 🔌 APIs — all keyless

No accounts, no API keys, no tracking. Prayer times & Hijri from
[AlAdhan](https://aladhan.com/prayer-times-api), weather & city search from
[Open-Meteo](https://open-meteo.com), location from GPS/IP fallback.

## 🤝 Contributing

PRs welcome — see **[CONTRIBUTING.md](CONTRIBUTING.md)** for setup, code style,
API rules, and the release process.

**Reviews & ideas:** open a [Discussion](https://github.com/Anonyoumss/muslim-assistant-pro/discussions)
or use the **Review / feedback** issue template — bug reports and feature
requests have their own templates too.

Roadmap: Windows/Linux desktop widgets, localization/RTL, Qibla (opt-in),
per-prayer custom ringtones, signed store releases.

This project is dedicated to the public domain — fork it, ship it, modify it,
no strings attached.

## 📄 License

[Unlicense](LICENSE) © Muslim Assistant Pro contributors
