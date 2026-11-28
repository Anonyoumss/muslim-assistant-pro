import WidgetKit
import SwiftUI

// Reads widget-data.json written by the app into the shared App Group.
struct PrayerEntry: TimelineEntry {
    let date: Date
    let payload: WidgetPayload?
}

struct PrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerEntry {
        PrayerEntry(date: .now, payload: nil)
    }
    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(PrayerEntry(date: .now, payload: load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let p = load()
        // refresh at next prayer boundary or every 30 min, whichever sooner
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: .now)!
        completion(Timeline(entries: [PrayerEntry(date: .now, payload: p)], policy: .after(next)))
    }

    private func load() -> WidgetPayload? {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.muslimassistant.pro") else { return nil }
        let url = dir.appendingPathComponent("widget-data.json")
        return try? JSONDecoder().decode(WidgetPayload.self, from: Data(contentsOf: url))
    }
}

struct PrayerWidgetView: View {
    let entry: PrayerEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        if let p = entry.payload {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(p.location.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Text("\(p.hijri.day) \(p.hijri.month) \(p.hijri.year) AH").font(.caption2).foregroundStyle(.secondary)
                }
                Text(p.nextPrayer.key).font(.headline)
                Text(p.nextPrayer.time).font(.title2.bold().monospacedDigit())
                Text(countdown(p)).font(.caption).foregroundStyle(.secondary)
                if family != .systemSmall {
                    Divider()
                    ForEach(p.prayers.prefix(6), id: \.key) { pr in
                        HStack {
                            Text(pr.key).font(.caption)
                            Spacer()
                            Text(pr.rel).font(.caption2).foregroundStyle(.secondary)
                            Text(pr.time).font(.caption.bold().monospacedDigit())
                        }
                    }
                }
            }
            .padding(12)
            .containerBackground(for: .widget) {
                // Liquid Glass material background on iOS 17+/26
                Color(.secondarySystemBackground)
            }
        } else {
            Text("Open Muslim Assistant Pro")
                .containerBackground(for: .widget) { Color(.secondarySystemBackground) }
        }
    }

    private func countdown(_ p: WidgetPayload) -> String {
        let elapsed = Date().timeIntervalSince1970 * 1000 - p.updatedAt
        let left = max(0, p.nextPrayer.secondsLeft - elapsed / 1000)
        let h = Int(left) / 3600, m = (Int(left) % 3600) / 60, s = Int(left) % 60
        return String(format: "%d:%02d:%02d", h, m, s)
    }
}

struct PrayerWidget: Widget {
    let kind = "MuslimAssistantPrayerWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Prayer Times")
        .description("Next prayer, countdown and today's schedule.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct MuslimAssistantBundle: WidgetBundle {
    var body: some Widget {
        PrayerWidget()
    }
}
