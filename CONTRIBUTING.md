# Contributing to Muslim Assistant Pro

Thanks for helping build **Muslim Assistant Pro** — a free, open-source prayer-times
suite with widgets for every platform. This guide gets you from zero to a merged PR.

## Project layout

```
web/            Static PWA (Material 3 Expressive) — deploys to GitHub Pages
flutter_app/    Flutter app → Android, iOS, macOS, Windows, Linux
widgets/        Native widget sources (SwiftUI/WidgetKit, Kotlin/RemoteViews)
.github/        CI: release builds for every platform + Pages deploy
assets/         Logo and shared brand assets
```

## Development setup

### Web app (easiest)

```bash
cd web
python3 -m http.server 8080   # → http://localhost:8080
```

Vanilla HTML/CSS/JS, no build step. Open `web/index.html` directly also works.

### Flutter app

```bash
cd flutter_app
flutter create --org com.muslimassistant --project-name muslim_assistant_pro \
  --platforms android,ios,macos,windows,linux .
flutter pub get
flutter run
```

### Widgets

- iOS/macOS: open the generated Xcode project, add a WidgetKit extension target,
  drop in `widgets/{ios,macos}/PrayerWidget.swift`.
- Android: merge `widgets/android/` into `flutter_app/android/` (see its README).

## Code style

- Web: ES2020+, Material 3 Expressive tokens, no external dependencies.
- Flutter: `flutter_lints`, Material 3, state via `setState`/providers — keep it simple.
- Widgets: match platform conventions (SwiftUI for Apple, RemoteViews for Android).

## APIs we use (all keyless — do NOT add API keys)

| Data | Endpoint |
|---|---|
| Prayer times, Hijri, date conversion | `api.aladhan.com` |
| Weather + geocoding | `api.open-meteo.com`, `geocoding-api.open-meteo.com` |
| IP geolocation | `ipwho.is` → `ipapi.co` |
| Reverse geocoding | BigDataCloud |

If you add a provider, keep it keyless and document it here.

## Releasing

Maintainers cut releases by tagging:

```bash
git tag v1.2.0 && git push origin v1.2.0
```

CI builds web zip, APK/AAB, Windows zip, Linux tarball/deb, macOS DMG, iOS unsigned
.zip and attaches them to the GitHub Release. Signed builds need secrets — see the
comments in `.github/workflows/release.yml`.

## Submitting changes

1. Fork, branch (`feat/…`, `fix/…`), commit with clear messages.
2. Keep PRs focused; describe the *why*.
3. For UI changes, include a screenshot.
4. Ensure the web app still loads offline-capable (service worker in `sw.js`).

## Ideas / roadmap

- Widgets for Windows (WinUI) and Linux (KDE plasmoid — see `~/Downloads/Devin/prayerclock`)
- Prayer notifications on all platforms
- Qibla direction (opt-in, mobile only)
- Localization (RTL-first design)
- Signed/notarized releases (needs maintainer certs)
