import SwiftUI

@main
struct MuslimAssistantApp: App {
    @StateObject private var engine = PrayerEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .task { await engine.refresh() }
        }
    }
}
