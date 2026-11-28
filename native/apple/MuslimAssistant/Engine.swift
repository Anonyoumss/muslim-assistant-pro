import Foundation

// MARK: - AlAdhan
struct TimingsResponse: Codable {
    struct Data: Codable {
        var timings: [String: String] = [:]
        var meta: Meta?; var date: DateInfo?
        struct Meta: Codable { var timezone: String? }
        struct DateInfo: Codable { var hijri: HijriDate? }
        struct HijriDate: Codable {
            var day: String?; var year: String?
            var month: HijriMonth?
            struct HijriMonth: Codable { var number: Int?; var en: String?; var days: Int? }
        }
    }
    var code: Int?; var data: Data?
}

struct ForecastResponse: Codable {
    struct Current: Codable { var temperature_2m: Double?; var apparent_temperature: Double?; var weather_code: Int? }
    struct Daily: Codable { var temperature_2m_max: [Double]?; var temperature_2m_min: [Double]? }
    var current: Current?; var daily: Daily?
}

struct GeocodeResponse: Codable {
    struct Result: Codable { var name: String; var admin1: String?; var country: String?; var latitude: Double; var longitude: Double; var timezone: String? }
    var results: [Result]?
}

struct IpLocate: Codable { var success: Bool?; var city: String?; var country: String?; var latitude: Double?; var longitude: Double? }
