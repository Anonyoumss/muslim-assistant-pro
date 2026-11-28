using Windows.Storage;

namespace MuslimAssistantPro;

/// <summary>Persisted user settings (method, school, manual location, weather).</summary>
public static class AppSettings
{
    private static IPropertySet Values => ApplicationData.Current.LocalSettings.Values;

    public static int Method { get => GetInt("method", 3); set => Values["method"] = value; }
    public static int School { get => GetInt("school", 0); set => Values["school"] = value; }
    public static bool ManualLocation { get => Values.ContainsKey("manual") && (bool)Values["manual"]!; set => Values["manual"] = value; }
    public static double Lat { get => GetDouble("lat", 21.4225); set => Values["lat"] = value; }
    public static double Lon { get => GetDouble("lon", 39.8262); set => Values["lon"] = value; }
    public static string LocName { get => Values.ContainsKey("locname") ? (string)Values["locname"]! : ""; set => Values["locname"] = value; }
    public static bool WeatherEnabled { get => !Values.ContainsKey("weather") || (bool)Values["weather"]!; set => Values["weather"] = value; }
    public static string TimezoneOverride { get => Values.ContainsKey("tz") ? (string)Values["tz"]! : ""; set => Values["tz"] = value; }

    private static int GetInt(string k, int d) =>
        Values.ContainsKey(k) ? (int)Values[k]! : d;
    private static double GetDouble(string k, double d) =>
        Values.ContainsKey(k) ? Convert.ToDouble(Values[k]) : d;
}
