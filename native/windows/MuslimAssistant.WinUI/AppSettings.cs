using Windows.Storage;
using Windows.Foundation.Collections;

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
    public static int Volume { get => GetInt("volume", 80); set => Values["volume"] = value; }
    public static string Sound { get => Values.ContainsKey("sound") ? (string)Values["sound"]! : "bell"; set => Values["sound"] = value; }
    public static bool Adhan { get => !Values.ContainsKey("adhan") || (bool)Values["adhan"]!; set => Values["adhan"] = value; }
    public static bool Notify { get => !Values.ContainsKey("notify") || (bool)Values["notify"]!; set => Values["notify"] = value; }
    public static string LocationMode { get => Values.ContainsKey("locmode") ? (string)Values["locmode"]! : "auto"; set => Values["locmode"] = value; }

    private static int GetInt(string k, int d) =>
        Values.ContainsKey(k) ? (int)Values[k]! : d;
    private static double GetDouble(string k, double d) =>
        Values.ContainsKey(k) ? Convert.ToDouble(Values[k]) : d;
}
