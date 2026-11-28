import Foundation

// Shared between the app and the widget extension.
// Contract: docs/widget-data-schema.json
struct WidgetPayload: Codable {
    var schemaVersion: Int = 1
    var updatedAt: Double
    var location: Location
    var hijri: Hijri
    var method: String
    var prayers: [Prayer]
    var nextPrayer: NextPrayer
    var weather: Weather

    struct Location: Codable { var name: String; var lat: Double; var lon: Double; var timezone: String }
    struct Hijri: Codable { var day: Int; var month: String; var monthNum: Int; var year: Int; var monthDays: Int = 30 }
    struct Prayer: Codable { var key: String; var time: String; var status: String; var rel: String }
    struct NextPrayer: Codable { var key: String; var time: String; var secondsLeft: Double }
    struct Weather: Codable {
        var enabled: Bool = true; var code: Int = 0; var label: String = ""
        var temp: Double?; var feels: Double?; var high: Double?; var low: Double?; var unit: String = "celsius"
    }
}
