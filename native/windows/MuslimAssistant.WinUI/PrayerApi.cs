using System.Net.Http;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace MuslimAssistantPro;

/// <summary>
/// Keyless API layer — contract in docs/API.md.
/// </summary>
public static class PrayerApi
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(9) };
    private static readonly JsonSerializerOptions JsonOpts = new() { PropertyNameCaseInsensitive = true };

    public static readonly string[] PrayerKeys = ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"];
    public static readonly (int Id, string Name)[] Methods =
    [
        (0,"Shia Ithna-Ashari"),(1,"Univ. Islamic Sciences Karachi"),(2,"ISNA"),
        (3,"Muslim World League"),(4,"Umm al-Qura"),(5,"Egypt"),
        (7,"Univ. Tehran"),(8,"Gulf Region"),(9,"Kuwait"),(10,"Qatar"),
        (11,"Singapore"),(12,"France"),(13,"Turkey"),(14,"Russia"),
        (16,"Dubai"),(17,"JAKIM"),(18,"Tunisia"),(19,"Algeria")
    ];

    public sealed record TimingsResponse(
        [property: JsonPropertyName("data")] DataPayload? Data);
    public sealed record DataPayload(
        [property: JsonPropertyName("timings")] Dictionary<string, string> Timings,
        [property: JsonPropertyName("meta")] Meta? Meta,
        [property: JsonPropertyName("date")] DatePayload? Date);
    public sealed record Meta([property: JsonPropertyName("timezone")] string? Timezone);
    public sealed record DatePayload([property: JsonPropertyName("hijri")] Hijri? Hijri);
    public sealed record Hijri(
        [property: JsonPropertyName("day")] string? Day,
        [property: JsonPropertyName("year")] string? Year,
        [property: JsonPropertyName("month")] HijriMonth? Month);
    public sealed record HijriMonth(
        [property: JsonPropertyName("number")] int? Number,
        [property: JsonPropertyName("en")] string? En,
        [property: JsonPropertyName("days")] int? Days);

    public static async Task<TimingsResponse?> GetTimingsAsync(double lat, double lon, int method, int school)
    {
        var date = DateTime.Now.ToString("dd-MM-yyyy");
        var url = $"https://api.aladhan.com/v1/timings/{date}?latitude={lat}&longitude={lon}&method={method}&school={school}";
        try { return await Http.GetFromJsonAsync<TimingsResponse>(url, JsonOpts); }
        catch { return null; }
    }

    public sealed record WeatherResponse(
        [property: JsonPropertyName("current")] WxCurrent? Current,
        [property: JsonPropertyName("daily")] WxDaily? Daily);
    public sealed record WxCurrent(
        [property: JsonPropertyName("temperature_2m")] double Temp,
        [property: JsonPropertyName("apparent_temperature")] double Feels,
        [property: JsonPropertyName("weather_code")] int Code);
    public sealed record WxDaily(
        [property: JsonPropertyName("temperature_2m_max")] double[]? Max,
        [property: JsonPropertyName("temperature_2m_min")] double[]? Min);

    public static async Task<WeatherResponse?> GetWeatherAsync(double lat, double lon, string unit)
    {
        var u = unit == "fahrenheit" ? "fahrenheit" : "celsius";
        var url = $"https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}" +
                  $"&current=temperature_2m,apparent_temperature,weather_code" +
                  $"&daily=temperature_2m_max,temperature_2m_min&temperature_unit={u}&timezone=auto";
        try { return await Http.GetFromJsonAsync<WeatherResponse>(url, JsonOpts); }
        catch { return null; }
    }

    public sealed record IpLocate(
        [property: JsonPropertyName("success")] bool Success,
        [property: JsonPropertyName("city")] string? City,
        [property: JsonPropertyName("country")] string? Country,
        [property: JsonPropertyName("latitude")] double? Lat,
        [property: JsonPropertyName("longitude")] double? Lon);

    public static async Task<(double lat, double lon, string? city)?> IpLocateAsync()
    {
        try {
            var r = await Http.GetFromJsonAsync<IpLocate>("https://ipwho.is/", JsonOpts);
            if (r is { Success: true, Lat: { } la, Lon: { } lo }) return (la, lo, r.City);
        } catch { }
        return null;
    }

    public sealed record GeocodeResponse([property: JsonPropertyName("results")] List<GeoHit>? Results);
    public sealed record GeoHit([property: JsonPropertyName("name")] string? Name,
        [property: JsonPropertyName("country")] string? Country,
        [property: JsonPropertyName("admin1")] string? Admin1,
        [property: JsonPropertyName("latitude")] double Latitude,
        [property: JsonPropertyName("longitude")] double Longitude,
        [property: JsonPropertyName("timezone")] string? Timezone);

    public static async Task<List<GeoHit>?> GeocodeAsync(string q)
    {
        try {
            var url = $"https://geocoding-api.open-meteo.com/v1/search?name={Uri.EscapeDataString(q)}&count=6&language=en&format=json";
            var r = await Http.GetFromJsonAsync<GeocodeResponse>(url, JsonOpts);
            return r?.Results;
        } catch { return null; }
    }

    /// <summary>Windows location API — needs Location capability in manifest.</summary>
    public static async Task<(double lat, double lon)?> GpsLocateAsync()
    {
        try {
            var access = await Windows.Devices.Geolocation.Geolocator.RequestAccessAsync();
            if (access != Windows.Devices.Geolocation.GeolocationAccessStatus.Allowed) return null;
            var g = new Windows.Devices.Geolocation.Geolocator { DesiredAccuracyInMeters = 500 };
            var pos = await g.GetGeopositionAsync(TimeSpan.FromSeconds(8), TimeSpan.FromSeconds(10));
            return (pos.Coordinate.Point.Position.Latitude, pos.Coordinate.Point.Position.Longitude);
        } catch { return null; }
    }
}
