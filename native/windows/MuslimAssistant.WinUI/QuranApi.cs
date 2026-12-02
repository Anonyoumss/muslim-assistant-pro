using System.Net.Http;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace MuslimAssistantPro;

/// <summary>AlQuran Cloud API — surahs, editions (reciters), ayah text, audio URLs.</summary>
public static class QuranApi
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(12) };
    private static readonly JsonSerializerOptions JsonOpts = new() { PropertyNameCaseInsensitive = true };
    private const string Base = "https://api.alquran.cloud/v1";

    public sealed record Surah(int Number, string Name, string EnglishName, string EnglishNameTranslation,
        int NumberOfAyahs, string RevelationType);
    public sealed record Edition(int Identifier, string Language, string Name, string EnglishName,
        string Format, string Type);
    public sealed record AudioEdition(int Identifier, string Language, string Name, string EnglishName,
        string Format, string Type);

    public sealed record SurahsResponse([property: JsonPropertyName("data")] List<Surah>? Data);
    public sealed record EditionsResponse([property: JsonPropertyName("data")] List<AudioEdition>? Data);
    public sealed record AyahsResponse([property: JsonPropertyName("data")] AyahData? Data);
    public sealed record AyahData([property: JsonPropertyName("ayahs")] List<QuranAyah>? Ayahs);
    public sealed record QuranAyah([property: JsonPropertyName("number")] int Number,
        [property: JsonPropertyName("numberInSurah")] int NumberInSurah,
        [property: JsonPropertyName("text")] string Text);

    public static async Task<List<Surah>?> GetSurahsAsync()
    {
        try { return (await Http.GetFromJsonAsync<SurahsResponse>($"{Base}/surah", JsonOpts))?.Data; }
        catch { return null; }
    }

    public static async Task<List<AudioEdition>?> GetRecitersAsync()
    {
        try
        {
            var all = await Http.GetFromJsonAsync<EditionsResponse>($"{Base}/edition?format=audio&type=recitation", JsonOpts);
            return all?.Data?.Where(e => e.Language == "ar" || e.Language == "en").ToList();
        }
        catch { return null; }
    }

    /// <summary>Arabic text edition (quran-uthmani) for a surah range, with edition for translation if needed.</summary>
    public static async Task<List<QuranAyah>?> GetAyahsAsync(int surah, int from, int to, string edition = "quran-uthmani")
    {
        try
        {
            var r = await Http.GetFromJsonAsync<AyahsResponse>($"{Base}/{edition}/{surah}?offset={from - 1}&limit={to - from + 1}", JsonOpts);
            return r?.Data?.Ayahs;
        }
        catch { return null; }
    }

    public static string AudioUrl(int edition, int surah, int ayah) =>
        $"https://cdn.islamic.network/quran/audio/{edition}/{ayah:D3}.mp3";

    public static string SurahAudioUrl(int edition, int surah) =>
        $"https://cdn.islamic.network/quran/audio-surah/{edition}/{surah}.mp3";
}
