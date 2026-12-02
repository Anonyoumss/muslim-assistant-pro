import SwiftUI

struct ContentView: View {
    @EnvironmentObject var engine: PrayerEngine
    @State private var showSettings = false
    @State private var showQuran = false
    @State private var now = Date()
    @State private var ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    header
                    if let p = engine.payload {
                        hero(p)
                        ForEach(p.prayers, id: \.key) { prayer in row(prayer) }
                        HStack {
                            Text(p.method).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("↻ Refresh") { Task { await engine.refresh() } }
                        }
                    } else if engine.loading {
                        ProgressView().padding(.top, 60)
                    } else {
                        ContentUnavailableView("No prayer times", systemImage: "moon.stars",
                            description: Text(engine.error ?? "Pull to refresh"))
                        Button("Retry") { Task { await engine.refresh() } }
                    }
                }
                .padding()
            }
            .navigationTitle("Muslim Assistant Pro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Refresh now") { Task { await engine.refresh() } }
                        Button("Quran") { showQuran = true }
                        Button("Settings") { showSettings = true }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .refreshable { await engine.refresh() }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showQuran) { QuranView() }
        }
        .onReceive(ticker) { now = $0 }
        .preferredColorScheme(nil)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide).year())
                    .font(.headline)
                Spacer()
                if let w = engine.payload?.weather, w.enabled, let t = w.temp {
                    Label("\(Int(t.rounded()))°", systemImage: "thermometer.medium")
                        .font(.subheadline).padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }
            if let p = engine.payload {
                Text("\(p.hijri.day) \(p.hijri.month) \(p.hijri.year) AH · \(p.location.name)")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func hero(_ p: WidgetPayload) -> some View {
        let left = max(0, p.nextPrayer.secondsLeft - Date().timeIntervalSince1970 * 1000 + p.updatedAt) / 1000
        let h = Int(left) / 3600, m = (Int(left) % 3600) / 60, s = Int(left) % 60
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("NEXT PRAYER").font(.caption.bold()).tracking(1)
                Spacer()
                Text(String(format: "%d:%02d:%02d", h, m, s)).font(.body.monospacedDigit().bold())
            }
            HStack(alignment: .lastTextBaseline) {
                Text(p.nextPrayer.key).font(.system(size: 40, weight: .bold, design: .rounded))
                Spacer()
                VStack(alignment: .trailing) {
                    Text(p.nextPrayer.time).font(.title.bold().monospacedDigit())
                    Text("\(h)h \(m)m \(s)s left").font(.caption)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Liquid Glass on iOS 26+, material fallback below
        .background {
            if #available(iOS 26.0, macOS 26.0, *) {
                RoundedRectangle(cornerRadius: 28).fill(.clear).glassEffect(.regular, in: .rect(cornerRadius: 28))
            } else {
                RoundedRectangle(cornerRadius: 28).fill(Color.accentColor.opacity(0.85))
            }
        }
        .foregroundStyle(.white)
    }

    private func row(_ prayer: WidgetPayload.Prayer) -> some View {
        HStack(spacing: 12) {
            Text(prayer.key.prefix(1)).font(.headline).frame(width: 34, height: 34)
                .background(Circle().fill(Color.accentColor.opacity(prayer.status == "next" ? 0.9 : 0.15)))
                .foregroundStyle(prayer.status == "next" ? .white : Color.accentColor)
            Text(prayer.key).fontWeight(.semibold)
            Spacer()
            Text(prayer.rel).font(.caption).foregroundStyle(.secondary)
            Text(prayer.time).fontWeight(.bold).monospacedDigit()
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .opacity(prayer.status == "past" ? 0.65 : 1)
    }
}
