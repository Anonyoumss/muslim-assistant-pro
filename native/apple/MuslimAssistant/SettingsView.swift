import SwiftUI
import AudioToolbox

struct SettingsView: View {
    @EnvironmentObject var engine: PrayerEngine
    @Environment(\.dismiss) private var dismiss
    @State private var method: Int
    @State private var locationMode: String
    @State private var ramadan: Bool
    @State private var weather: Bool
    @State private var unit: String
    @State private var lat: String
    @State private var lon: String
    @State private var tz: String
    @State private var cityQuery = ""
    @State private var cityHits: [(String, Double, Double)] = []
    @State private var volume: Double
    @State private var adhan: Bool
    @State private var notify: Bool
    @State private var sound: String

    init() {
        let d = PrayerEngine.defaults
        _method = State(initialValue: d.integer(forKey: "method"))
        _locationMode = State(initialValue: d.string(forKey: "locationMode") ?? "auto")
        _ramadan = State(initialValue: d.object(forKey: "ramadan") as? Bool ?? true)
        _weather = State(initialValue: d.object(forKey: "weather") as? Bool ?? true)
        _unit = State(initialValue: d.string(forKey: "unit") ?? "celsius")
        _lat = State(initialValue: "\(d.double(forKey: "lat"))")
        _lon = State(initialValue: "\(d.double(forKey: "lon"))")
        _tz = State(initialValue: d.string(forKey: "tz") ?? "")
        _volume = State(initialValue: Double(d.object(forKey: "volume") as? Int ?? 80))
        _adhan = State(initialValue: d.object(forKey: "adhan") as? Bool ?? false)
        _notify = State(initialValue: d.object(forKey: "notify") as? Bool ?? false)
        _sound = State(initialValue: d.string(forKey: "sound") ?? "bell")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Location") {
                    Picker("Mode", selection: $locationMode) {
                        Text("Auto (GPS → IP)").tag("auto"); Text("GPS only").tag("gps")
                        Text("IP only").tag("ip"); Text("Manual").tag("manual")
                    }
                    HStack {
                        TextField("Search city…", text: $cityQuery)
                            .textInputAutocapitalization(.never)
                        Button("Go") { Task { cityHits = await engine.geocode(cityQuery) } }
                    }
                    ForEach(Array(cityHits.enumerated()), id: \.offset) { _, h in
                        Button(h.0) {
                            lat = "\(h.1)"; lon = "\(h.2)"
                            PrayerEngine.defaults.set(h.0.components(separatedBy: ",").first ?? "", forKey: "locationName")
                            locationMode = "manual"; cityHits = []
                        }.font(.caption)
                    }
                    if locationMode == "manual" {
                        TextField("Latitude", text: $lat).keyboardType(.numbersAndPunctuation)
                        TextField("Longitude", text: $lon).keyboardType(.numbersAndPunctuation)
                        TextField("Timezone (e.g. Asia/Riyadh)", text: $tz)
                    }
                    Button("Detect my location") {
                        Task {
                            // triggers permission + refresh; result lands in settings via next refresh
                            await engine.refresh()
                        }
                    }
                }
                Section("Adhan & alerts") {
                    Toggle("Play adhan sound", isOn: $adhan)
                    Toggle("Notifications", isOn: $notify)
                    VStack(alignment: .leading) {
                        Text("Volume: \(Int(volume))%").font(.caption)
                        Slider(value: $volume, in: 0...100, step: 5)
                    }
                    Picker("Sound", selection: $sound) {
                        Text("Default").tag("bell"); Text("Chime").tag("chime"); Text("Bell").tag("bong")
                    }
                    Button("🔊 Test sound") {
                        let vol = Float(volume / 100)
                        AudioServicesPlaySystemSoundWithCompletion(1004) { }
                        _ = vol
                    }
                }
                Section("Prayer times") {
                    Picker("Calculation method", selection: $method) {
                        ForEach(PrayerEngine.methods, id: \.0) { Text($0.1).tag($0.0) }
                    }
                    Toggle("Isha +30 min in Ramadan", isOn: $ramadan)
                }
                Section("Weather") {
                    Toggle("Show weather", isOn: $weather)
                    Picker("Unit", selection: $unit) {
                        Text("°C").tag("celsius"); Text("°F").tag("fahrenheit")
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    let d = PrayerEngine.defaults
                    d.set(locationMode, forKey: "locationMode")
                    d.set(Double(lat) ?? 0, forKey: "lat"); d.set(Double(lon) ?? 0, forKey: "lon")
                    d.set(tz, forKey: "tz")
                    d.set(method, forKey: "method"); d.set(ramadan, forKey: "ramadan")
                    d.set(weather, forKey: "weather"); d.set(unit, forKey: "unit")
                    d.set(Int(volume), forKey: "volume"); d.set(adhan, forKey: "adhan")
                    d.set(notify, forKey: "notify"); d.set(sound, forKey: "sound")
                    dismiss()
                    Task { await engine.refresh() }
                }
            } }
        }
    }
}
