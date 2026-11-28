# Muslim Assistant Pro — Shared Data Contract

Every native app and widget in this repo MUST produce/consume the same logical
data. This file is the single source of truth. All APIs are **keyless** — no
accounts, no API keys, no tracking.

## Upstream APIs

| Data | Endpoint | Notes |
|---|---|---|
| Prayer times | `GET https://api.aladhan.com/v1/timings/{DD-MM-YYYY}?latitude={lat}&longitude={lon}&method={m}&school={s}` | `meta.timezone` = IANA tz of location; `date.hijri` included |
| High-lat adjust | append `&latitudeAdjustmentMethod={1\|2\|3}` | skip when method=4 (Umm al-Qura) |
| Hijri↔Gregorian | `/v1/gToH/{DD-MM-YYYY}`, `/v1/hToG/{D-M-YYYY}` | |
| Weather | `GET https://api.open-meteo.com/v1/forecast?latitude=&longitude=&current=temperature_2m,apparent_temperature,weather_code&daily=temperature_2m_max,temperature_2m_min&temperature_unit={celsius\|fahrenheit}&timezone=auto` | |
| City geocode | `GET https://geocoding-api.open-meteo.com/v1/search?name={q}&count=8&language=en&format=json` | |
| IP geolocation | `https://ipwho.is/` → fallback `https://ipapi.co/json/` | |
| Reverse geocode | `https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=&longitude=&localityLanguage=en` | |
| GPS | platform geolocation API | prefer when permission granted; IP fallback |

## Calculation rules (identical on every platform)

- Methods (AlAdhan IDs): 0 Shia, 1 Karachi, 2 ISNA, 3 MWL, 4 Umm al-Qura, 5 Egypt,
  7 Tehran, 8 Gulf, 9 Kuwait, 10 Qatar, 11 Singapore, 12 France, 13 Turkey,
  14 Russia, 16 Dubai, 17 JAKIM, 18 Tunisia, 19 Algeria
- Asr school: 0 = Shafi'i/Maliki/Hanbali, 1 = Hanafi
- Ramadan Isha +30min when method=4 AND Hijri month=9 (or user toggle)
- Per-prayer offsets ±60min: fajr, sunrise, dhuhr, asr, maghrib, isha
- DST modes: auto / off / +1h / −1h
- Hijri display offset −2..+2 days
- **Timezone**: prayer times are wall-clock in `meta.timezone` — convert to
  instants using that IANA zone, never the device zone
- Display order: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha
- Status per prayer: `past` / `active` (last passed) / `next` (first upcoming) /
  `upcoming`; after Isha, next = tomorrow's Fajr

## Widget payload (`widget-data.json`)

Written by the app, read by the widget. Atomic write (tmp + rename).

```json
{
  "schemaVersion": 1,
  "updatedAt": 1732800000000,
  "location": {"name": "Jeddah, Saudi Arabia", "lat": 21.4858, "lon": 39.1925, "timezone": "Asia/Riyadh"},
  "hijri": {"day": 18, "month": "Jumādá al-ākhirah", "monthNum": 6, "year": 1448, "monthDays": 29},
  "method": "Muslim World League",
  "prayers": [
    {"key": "Fajr", "time": "05:12", "status": "past",    "rel": "7h 02m ago"},
    {"key": "Sunrise","time": "06:35", "status": "past",    "rel": "5h 39m ago"},
    {"key": "Dhuhr",  "time": "11:58", "status": "past",    "rel": "16m ago"},
    {"key": "Asr",    "time": "15:14", "status": "active",  "rel": "Now"},
    {"key": "Maghrib","time": "17:21", "status": "next",    "rel": "in 2h 07m"},
    {"key": "Isha",   "time": "18:51", "status": "upcoming","rel": "in 3h 37m"}
  ],
  "nextPrayer": {"key": "Maghrib", "time": "17:21", "secondsLeft": 7620},
  "weather": {"enabled": true, "code": 2, "label": "Partly cloudy", "temp": 33, "feels": 36, "high": 35, "low": 24, "unit": "celsius"}
}
```

Weather `code` is the WMO/Open-Meteo code — map to icon+label per platform.
`secondsLeft` lets widgets tick a countdown without refetching.
