import SwiftUI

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
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Location") {
                    Picker("Mode", selection: $locationMode) {
                        Text("Auto (GPS/IP)").tag("auto"); Text("Manual").tag("manual")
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
                    dismiss()
                    Task { await engine.refresh() }
                }
            } }
        }
    }
}
