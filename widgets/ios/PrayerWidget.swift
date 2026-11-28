// PrayerWidget.swift — iOS + macOS WidgetKit extension (SwiftUI)
// Drop this into a Widget Extension target (iOS or macOS). The host app must
// write the shared keys below into the App Group UserDefaults.
//
// Keys written by the app:
//   nextPrayer (String), nextTime (String), countdown (String),
//   location (String), weather (String), updatedAt (Double, epoch seconds)

import WidgetKit
import SwiftUI

struct PrayerEntry: TimelineEntry {
    let date: Date
    let nextPrayer: String
    let nextTime: String
    let countdown: String
    let location: String
    let weather: String
}

struct PrayerProvider: TimelineProvider {
    private let suite = "group.com.muslimassistant.pro"

    func placeholder(in context: Context) -> PrayerEntry {
        PrayerEntry(date: .now, nextPrayer: "Asr", nextTime: "15:58",
                    countdown: "02:14:10", location: "Riyadh", weather: "24°C ☀")
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        // Refresh every 30 min; widget recomputes countdown locally each minute
        let entries = (0..<30).map { i in
            var e = entry()
            e = PrayerEntry(date: Calendar.current.date(byAdding: .minute, value: i, to: .now)!,
                            nextPrayer: e.nextPrayer, nextTime: e.nextTime,
                            countdown: e.countdown, location: e.location, weather: e.weather)
            return e
        }
        completion(Timeline(entries: entries, policy: .after(Date().addingTimeInterval(1800)))
    }

    private func entry() -> PrayerEntry {
        let d = UserDefaults(suiteName: suite)
        return PrayerEntry(
            date: .now,
            nextPrayer: d?.string(forKey: "nextPrayer") ?? "—",
            nextTime: d?.string(forKey: "nextTime") ?? "--:--",
            countdown: d?.string(forKey: "countdown") ?? "--:--:--",
            location: d?.string(forKey: "location") ?? "",
            weather: d?.string(forKey: "weather") ?? "")
    }
}

struct PrayerWidgetView: View {
    let entry: PrayerEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NEXT PRAYER").font(.system(size: 10, weight: .bold)).tracking(1)
                Spacer()
                Text(entry.weather).font(.caption)
            }
            .foregroundStyle(.secondary)
            Text(entry.nextPrayer).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(entry.countdown).font(.system(.title3, design: .monospaced)).bold()
            HStack {
                Text("at \(entry.nextTime)").font(.caption)
                Spacer()
                Text(entry.location).font(.caption2).lineLimit(1)
            }
            .foregroundStyle(.secondary)
        }
        .padding()
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct PrayerWidget: Widget {
    let kind = "MuslimAssistantWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Muslim Assistant Pro")
        .description("Next prayer countdown and weather.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct MuslimAssistantBundle: WidgetBundle {
    var body: some Widget {
        PrayerWidget()
    }
}
