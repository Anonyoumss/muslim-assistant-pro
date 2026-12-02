import SwiftUI
import AVFoundation

/// Quran player — AlQuran Cloud API: surahs, reciters (audio editions), ayah audio via AVPlayer.
struct QuranView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var surahs: [Surah] = []
    @State private var reciters: [Edition] = []
    @State private var ayahs: [Ayah] = []
    @State private var surahIdx = 0
    @State private var reciterIdx = 0
    @State private var status = "Loading…"
    @State private var player: AVPlayer?

    private let session = URLSession.shared
    private let decoder = JSONDecoder()

    struct Surah: Codable, Identifiable { var number: Int; var name: String; var englishName: String; var englishNameTranslation: String; var numberOfAyahs: Int; var id: Int { number } }
    struct Edition: Codable, Identifiable { var identifier: Int; var language: String; var name: String; var englishName: String; var format: String; var type: String; var id: Int { identifier } }
    struct Ayah: Codable, Identifiable { var number: Int; var numberInSurah: Int; var text: String; var id: Int { number } }
    private struct Wrap<T: Codable>: Codable { var data: T }

    var body: some View {
        NavigationStack {
            List {
                Section("Recitation") {
                    Picker("Surah", selection: surahBinding) {
                        ForEach(Array(surahs.enumerated()), id: \.offset) { i, s in
                            Text("\(s.number). \(s.englishName)").tag(i)
                        }
                    }
                    Picker("Reciter", selection: $reciterIdx) {
                        ForEach(Array(reciters.enumerated()), id: \.offset) { i, r in
                            Text(r.englishName).tag(i)
                        }
                    }
                    Button("▶ Play surah") { playSurah() }
                    Button("■ Stop", role: .destructive) { stop() }
                }
                Section {
                    ForEach(ayahs) { a in
                        Button { playAyah(a) } label: {
                            VStack(alignment: .leading) {
                                Text("\(a.numberInSurah). \(a.text)").font(.callout).lineLimit(3)
                            }
                        }
                    }
                } header: { Text(status) }
            }
            .navigationTitle("Quran")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { stop(); dismiss() } } }
            .task { await load() }
        }
    }

    private func load() async {
        async let s: Wrap<[Surah]>? = get("https://api.alquran.cloud/v1/surah")
        async let e: Wrap<[Edition]>? = get("https://api.alquran.cloud/v1/edition?format=audio&type=recitation")
        surahs = (await s)?.data ?? []
        reciters = ((await e)?.data ?? []).filter { $0.format == "audio" }.prefix(60).map { $0 }
        status = reciters.isEmpty ? "Offline — check connection" : "Pick a surah and reciter"
    }

    private func loadAyahs() async {
        guard surahIdx < surahs.count else { return }
        let s = surahs[surahIdx]
        status = "Loading \(s.englishName)…"
        struct AWrap: Codable { var data: AyahWrap }
        struct AyahWrap: Codable { var ayahs: [Ayah] }
        if let r: AWrap = try? await get("https://api.alquran.cloud/v1/quran-uthmani/\(s.number)") {
            ayahs = r.data.ayahs
            status = "\(s.name) — tap an ayah to play"
        } else { status = "Could not load ayahs" }
    }

    private func playSurah() {
        guard surahIdx < surahs.count, reciterIdx < reciters.count else { return }
        let url = "https://cdn.islamic.network/quran/audio-surah/\(reciters[reciterIdx].identifier)/\(surahs[surahIdx].number).mp3"
        play(url)
    }
    private func playAyah(_ a: Ayah) {
        guard reciterIdx < reciters.count else { return }
        let url = "https://cdn.islamic.network/quran/audio/\(reciters[reciterIdx].identifier)/\(String(format: "%03d", a.number)).mp3"
        play(url)
    }
    private func play(_ urlStr: String) {
        stop()
        guard let url = URL(string: urlStr) else { return }
        player = AVPlayer(url: url)
        player?.volume = Float(min(max(PrayerEngine.defaults.integer(forKey: "volume") , 0), 100)) / 100
        player?.play()
        status = "▶ Playing"
    }
    private func stop() { player?.pause(); player = nil }

    private func get<T: Decodable>(_ urlStr: String) async throws -> T {
        var req = URLRequest(url: URL(string: urlStr)!); req.timeoutInterval = 12
        let (data, _) = try await session.data(for: req)
        return try decoder.decode(T.self, from: data)
    }

    // reload ayahs when surah changes
    private var surahBinding: Binding<Int> {
        Binding(get: { surahIdx }, set: { surahIdx = $0; Task { await loadAyahs() } })
    }
}
