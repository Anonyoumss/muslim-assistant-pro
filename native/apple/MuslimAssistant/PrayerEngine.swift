import Foundation
import CoreLocation

private final class LocationDelegate: NSObject, CLLocationManagerDelegate {
    var cont: CheckedContinuation<(latitude: Double, longitude: Double)?, Never>?
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        if let c = l.last?.coordinate { cont?.resume(returning: (c.latitude, c.longitude)) }
        else { cont?.resume(returning: nil) }
        cont = nil
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {
        cont?.resume(returning: nil); cont = nil
    }
}

@MainActor
final class PrayerEngine: ObservableObject {
    @Published var payload: WidgetPayload?
    @Published var loading = false
    @Published var error: String?

    private let session = URLSession.shared
    private let decoder = JSONDecoder()

    static let appGroup = "group.com.muslimassistant.pro"
    static let widgetFile = "widget-data.json"

    // Settings stored in shared UserDefaults suite so the widget can read them too
    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static let methods: [(Int, String)] = [
        (0,"Shia Ithna-Ashari"),(1,"Univ. Islamic Sciences Karachi"),(2,"ISNA"),
        (3,"Muslim World League"),(4,"Umm al-Qura"),(5,"Egypt"),
        (7,"Univ. Tehran"),(8,"Gulf Region"),(9,"Kuwait"),(10,"Qatar"),
        (11,"Singapore"),(12,"France"),(13,"Turkey"),(14,"Russia"),
        (16,"Dubai"),(17,"JAKIM"),(18,"Tunisia"),(19,"Algeria")
    ]

    // MARK: settings accessors
    var method: Int { Self.defaults.integer(forKey: "method") }
    var school: Int { Self.defaults.integer(forKey: "school") }
    var locationMode: String { Self.defaults.string(forKey: "locationMode") ?? "auto" }
    var manualLat: Double? { Self.defaults.object(forKey: "lat") as? Double }
    var manualLon: Double? { Self.defaults.object(forKey: "lon") as? Double }
    var manualTz: String? { Self.defaults.string(forKey: "tz") }
    var locationName: String { Self.defaults.string(forKey: "locationName") ?? "My Location" }
    var ramadan: Bool { Self.defaults.object(forKey: "ramadan") as? Bool ?? true }
    var weatherEnabled: Bool { Self.defaults.object(forKey: "weather") as? Bool ?? true }
    var unit: String { Self.defaults.string(forKey: "unit") ?? "celsius" }
    var hijriOffset: Int { Self.defaults.integer(forKey: "hijriOffset") }
    var volume: Int { Self.defaults.object(forKey: "volume") as? Int ?? 80 }
    var adhan: Bool { Self.defaults.object(forKey: "adhan") as? Bool ?? false }
    var notify: Bool { Self.defaults.object(forKey: "notify") as? Bool ?? false }
    var sound: String { Self.defaults.string(forKey: "sound") ?? "bell" }

    /// Open-Meteo city geocoding — returns (label, lat, lon) hits.
    func geocode(_ q: String) async -> [(String, Double, Double)] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: q), .init(name: "count", value: "6"),
                        .init(name: "language", value: "en"), .init(name: "format", value: "json")]
        guard let url = c.url,
              let r: GeoResponse = try? await get(url) else { return [] }
        return (r.results ?? []).map {
            let label = [$0.name, $0.admin1, $0.country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            return (label, $0.latitude, $0.longitude)
        }
    }
    private struct GeoResponse: Codable { var results: [GeoHit]? }
    private struct GeoHit: Codable { var name: String?; var admin1: String?; var country: String?; var latitude: Double; var longitude: Double }

    func refresh() async {
        loading = true; error = nil; defer { loading = false }
        do {
            let loc = try await resolveLocation()
            var comps = URLComponents(string: "https://api.aladhan.com/v1/timings")!
            let df = DateFormatter(); df.dateFormat = "dd-MM-yyyy"; df.locale = Locale(identifier: "en_US_POSIX")
            comps.path += "/" + df.string(from: Date())
            comps.queryItems = [
                .init(name: "latitude", value: "\(loc.lat)"), .init(name: "longitude", value: "\(loc.lon)"),
                .init(name: "method", value: "\(method)"), .init(name: "school", value: "\(school)")
            ]
            let resp: TimingsResponse = try await get(comps.url!)
            guard let data = resp.data, !data.timings.isEmpty else { throw EngineError.badResponse }

            let tzId = manualTz ?? data.meta?.timezone ?? TimeZone.current.identifier
            let tz = TimeZone(identifier: tzId) ?? .current
            let cal = Calendar.current
            let now = Date()
            let keys = ["Fajr","Sunrise","Dhuhr","Asr","Maghrib","Isha"]
            var instants: [(String, Date)] = []
            for k in keys {
                guard let raw = data.timings[k], let timeStr = raw.components(separatedBy: " ").first else { continue }
                let parts = timeStr.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { continue }
                var h = parts[0], m = parts[1]
                var off = Self.defaults.integer(forKey: "offset_\(k.lowercased())")
                if k == "Isha" && ramadan && (data.date?.hijri?.month?.number ?? 0) == 9 { off += 30 }
                let tot = ((h * 60 + m + off) % 1440 + 1440) % 1440
                h = tot / 60; m = tot % 60
                var dc = cal.dateComponents(in: tz, from: now)
                dc.hour = h; dc.minute = m; dc.second = 0
                if let d = cal.date(from: dc) { instants.append((k, d)) }
            }
            guard !instants.isEmpty else { throw EngineError.badResponse }

            let nextIdx = instants.firstIndex { $0.1 > now }
            let isTomorrow = nextIdx == nil
            let adjusted: [(String, Date)] = instants.enumerated().map { i, pair in
                (pair.0, (i == 0 && pair.0 == "Fajr" && isTomorrow) ? pair.1.addingTimeInterval(86400) : pair.1)
            }

            let prayers: [WidgetPayload.Prayer] = adjusted.enumerated().map { i, pair in
                let diff = pair.1.timeIntervalSince(now)
                let status: String; let rel: String
                if let ni = nextIdx {
                    if i == ni { status = "next"; rel = relText(diff) }
                    else if i == ni - 1 { status = "active"; rel = "Now" }
                    else if diff > 0 { status = "upcoming"; rel = relText(diff) }
                    else { status = "past"; rel = relText(diff) }
                } else {
                    if i == 0 { status = "next"; rel = relText(adjusted[0].1.timeIntervalSince(now)) }
                    else { status = "past"; rel = relText(diff) }
                }
                let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "en_US_POSIX")
                return WidgetPayload.Prayer(key: pair.0, time: f.string(from: pair.1), status: status, rel: rel)
            }

            let (nk, nd) = nextIdx != nil ? adjusted[nextIdx!] : adjusted[0]
            let f2 = DateFormatter(); f2.dateFormat = "HH:mm"; f2.locale = Locale(identifier: "en_US_POSIX")
            let next = WidgetPayload.NextPrayer(key: nk, time: f2.string(from: nd), secondsLeft: nd.timeIntervalSince(now))

            // hijri
            var hijriDay = Int(data.date?.hijri?.day ?? "1") ?? 1
            var hijriMonth = data.date?.hijri?.month?.number ?? 1
            var hijriYear = Int(data.date?.hijri?.year ?? "1447") ?? 1447
            let monthName = data.date?.hijri?.month?.en ?? ""
            var monthDays = data.date?.hijri?.month?.days ?? 30
            hijriDay += hijriOffset
            while hijriDay > monthDays { hijriDay -= monthDays; hijriMonth += 1; if hijriMonth > 12 { hijriMonth = 1; hijriYear += 1 }; monthDays = monthDays == 29 ? 30 : 29 }
            while hijriDay < 1 { hijriMonth -= 1; if hijriMonth < 1 { hijriMonth = 12; hijriYear -= 1 }; monthDays = monthDays == 29 ? 30 : 29; hijriDay += monthDays }

            // weather
            var wx = WidgetPayload.Weather(enabled: weatherEnabled, unit: unit)
            if weatherEnabled {
                var wc = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
                wc.queryItems = [
                    .init(name: "latitude", value: "\(loc.lat)"), .init(name: "longitude", value: "\(loc.lon)"),
                    .init(name: "current", value: "temperature_2m,apparent_temperature,weather_code"),
                    .init(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
                    .init(name: "temperature_unit", value: unit), .init(name: "timezone", value: "auto")
                ]
                if let fr: ForecastResponse = try? await get(wc.url!), let c = fr.current, let code = c.weather_code {
                    let (icon, label) = Self.wxLabel(code)
                    wx = WidgetPayload.Weather(enabled: true, code: code, label: label,
                        temp: c.temperature_2m, feels: c.apparent_temperature,
                        high: fr.daily?.temperature_2m_max?.first, low: fr.daily?.temperature_2m_min?.first, unit: unit)
                }
            }

            let methodName = Self.methods.first { $0.0 == method }?.1 ?? "Custom"
            let p = WidgetPayload(updatedAt: Date().timeIntervalSince1970 * 1000,
                location: .init(name: loc.name, lat: loc.lat, lon: loc.lon, timezone: tzId),
                hijri: .init(day: hijriDay, month: monthName, monthNum: hijriMonth, year: hijriYear, monthDays: monthDays),
                method: methodName, prayers: prayers, nextPrayer: next, weather: wx)
            self.payload = p
            try? writeWidgetFile(p)
        } catch {
            self.error = "Couldn't refresh — showing cached data"
            self.payload = readWidgetFile()
        }
    }

    // MARK: - networking
    private struct ResolvedLoc { let lat: Double; let lon: Double; let name: String }

    private func resolveLocation() async throws -> ResolvedLoc {
        if locationMode == "manual", let la = manualLat, let lo = manualLon {
            return ResolvedLoc(lat: la, lon: lo, name: locationName)
        }
        // GPS
        if let loc = await requestLocation() {
            let name = (try? await reverseGeocode(lat: loc.latitude, lon: loc.longitude)) ?? locationName
            return ResolvedLoc(lat: loc.latitude, lon: loc.longitude, name: name)
        }
        // (loc is a (latitude, longitude) tuple below)
        // IP fallback
        if let ip: IpLocate = try? await get(URL(string: "https://ipwho.is/")!),
           ip.success == true, let la = ip.latitude, let lo = ip.longitude {
            let name = [ip.city, ip.country].compactMap { $0 }.joined(separator: ", ")
            return ResolvedLoc(lat: la, lon: lo, name: name.isEmpty ? locationName : name)
        }
        return ResolvedLoc(lat: 21.4225, lon: 39.8262, name: "Makkah")
    }

    private var locationDelegate: LocationDelegate?

    private func requestLocation() async -> (latitude: Double, longitude: Double)? {
        await withCheckedContinuation { cont in
            let mgr = CLLocationManager()
            mgr.desiredAccuracy = kCLLocationAccuracyKilometer
            let d = LocationDelegate()
            d.cont = cont
            self.locationDelegate = d   // retain until callback
            mgr.delegate = d
            mgr.requestWhenInUseAuthorization()
            mgr.requestLocation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if d.cont != nil { d.cont?.resume(returning: nil); d.cont = nil; self.locationDelegate = nil }
            }
        }
    }

    private func reverseGeocode(lat: Double, lon: Double) async throws -> String {
        let url = URL(string: "https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=\(lat)&longitude=\(lon)&localityLanguage=en")!
        struct R: Codable { var city: String?; var locality: String?; var countryName: String? }
        let r: R = try await get(url)
        return [r.city ?? r.locality, r.countryName].compactMap { $0 }.joined(separator: ", ")
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        var req = URLRequest(url: url); req.timeoutInterval = 9
        let (data, _) = try await session.data(for: req)
        return try decoder.decode(T.self, from: data)
    }

    // MARK: - widget file (App Group)
    func writeWidgetFile(_ p: WidgetPayload) throws {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup) else { return }
        let url = dir.appendingPathComponent(Self.widgetFile)
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        try enc.encode(p).write(to: url, options: .atomic)
    }
    func readWidgetFile() -> WidgetPayload? {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup) else { return nil }
        let url = dir.appendingPathComponent(Self.widgetFile)
        return try? JSONDecoder().decode(WidgetPayload.self, from: Data(contentsOf: url))
    }

    private func relText(_ diff: TimeInterval) -> String {
        let a = abs(diff), m = Int(a / 60), h = m / 60
        if diff >= 0 { return h > 0 ? "in \(h)h \(m % 60)m" : "in \(max(m % 60, 1))m" }
        return h > 0 ? "\(h)h \(m % 60)m ago" : "\(max(m % 60, 1))m ago"
    }

    private static func wxLabel(_ code: Int) -> (String, String) {
        switch code {
        case 0: return ("Clear", "Clear")
        case 1: return ("Mainly clear", "Mainly clear")
        case 2: return ("Partly cloudy", "Partly cloudy")
        case 3: return ("Overcast", "Overcast")
        case 45, 48: return ("Fog", "Fog")
        case 51...57, 80...82: return ("Rain", "Rain")
        case 61...67, 95...99: return ("Storm", "Storm")
        case 71...77, 85, 86: return ("Snow", "Snow")
        default: return ("—", "—")
        }
    }

    enum EngineError: Error { case badResponse }
}
