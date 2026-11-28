using System.Text.Json;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace MuslimAssistantPro;

public sealed partial class MainWindow : Window
{
    private readonly TextBlock _status;
    private readonly TextBlock _hijri;
    private readonly TextBlock _nextName;
    private readonly TextBlock _nextTime;
    private readonly TextBlock _countdown;
    private readonly StackPanel _rows;
    private readonly TextBlock _weather;
    private readonly TextBlock _location;
    private readonly DispatcherTimer _timer;

    private (string key, DateTimeOffset instant, string time)[] _prayers = [];
    private string _tz = "";

    public MainWindow()
    {
        var root = new Grid { Padding = new Thickness(20) };
        var col = new StackPanel { Spacing = 12 };

        var header = new StackPanel { Orientation = Orientation.Horizontal };
        var dates = new StackPanel();
        var dayRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        dayRow.Children.Add(new TextBlock { Text = DateTime.Now.ToString("dddd"), FontSize = 20, FontWeight = Microsoft.UI.Text.FontWeights.Bold });
        dayRow.Children.Add(new TextBlock { Text = DateTime.Now.ToString("d MMMM yyyy"), Opacity = 0.7 });
        dates.Children.Add(dayRow);
        _hijri = new TextBlock { Opacity = 0.7, FontSize = 12 };
        dates.Children.Add(_hijri);
        header.Children.Add(dates);

        var spacer = new Microsoft.UI.Xaml.Controls.Primitives.RelativePanel();
        _weather = new TextBlock { VerticalAlignment = VerticalAlignment.Top };
        _location = new TextBlock { VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(8, 0, 0, 0) };
        var refresh = new Button { Content = "↻", Padding = new Thickness(10) };
        refresh.Click += (_, _) => _ = RefreshAsync();
        var settings = new Button { Content = "⚙", Padding = new Thickness(10) };
        settings.Click += (_, _) => ShowSettings();
        header.Children.Add(_weather); header.Children.Add(_location);
        header.Children.Add(refresh); header.Children.Add(settings);
        col.Children.Add(header);

        _status = new TextBlock { Foreground = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Colors.Orange) };
        col.Children.Add(_status);

        // Hero card
        var hero = new Border
        {
            CornerRadius = new CornerRadius(28),
            Padding = new Thickness(18),
            Background = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Color.FromArgb(255, 79, 70, 229))
        };
        var heroPanel = new StackPanel { Spacing = 6 };
        var heroTop = new StackPanel { Orientation = Orientation.Horizontal };
        heroTop.Children.Add(new TextBlock { Text = "NEXT PRAYER", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 11 });
        heroTop.Children.Add(new Border { Width = 8 }); // spacer-ish
        _countdown = new TextBlock { FontFamily = new Microsoft.UI.Xaml.Media.FontFamily("Consolas"), FontSize = 18, FontWeight = Microsoft.UI.Text.FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Right };
        heroTop.Children.Add(_countdown);
        heroPanel.Children.Add(heroTop);
        var heroMain = new StackPanel { Orientation = Orientation.Horizontal };
        _nextName = new TextBlock { Text = "—", FontSize = 34, FontWeight = Microsoft.UI.Text.FontWeights.ExtraBold };
        var right = new StackPanel { HorizontalAlignment = HorizontalAlignment.Right };
        _nextTime = new TextBlock { Text = "--:--", FontSize = 20, FontWeight = Microsoft.UI.Text.FontWeights.Bold };
        var leftLbl = new TextBlock { Text = "", FontSize = 12, Opacity = 0.85 };
        right.Children.Add(_nextTime); right.Children.Add(leftLbl);
        heroMain.Children.Add(_nextName); heroMain.Children.Add(right);
        heroPanel.Children.Add(heroMain);
        hero.Child = heroPanel;
        col.Children.Add(hero);

        _rows = new StackPanel { Spacing = 8 };
        col.Children.Add(_rows);

        col.Children.Add(new TextBlock { Text = "", Opacity = 0.6, FontSize = 11 });

        root.Child = new ScrollViewer { Content = col };
        Content = root;
        ExtendsContentIntoTitleBar = true;

        _timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        _timer.Tick += (_, _) => Tick();
        _timer.Start();

        _ = RefreshAsync();
    }

    private async Task RefreshAsync()
    {
        _status.Text = "Loading…";
        var (lat, lon, name) = await LocateAsync();
        var r = await PrayerApi.GetTimingsAsync(lat, lon, 3, 0);
        if (r?.Data is not { } d || d.Timings.Count == 0) { _status.Text = "Offline — check connection"; return; }
        _status.Text = "";
        _location.Text = name;
        _tz = d.Meta?.Timezone ?? TimeZoneInfo.Local.Id;

        var zone = TimeZoneInfo.FindSystemTimeZoneById(_tz);
        var now = DateTimeOffset.Now;
        var list = new List<(string, DateTimeOffset, string)>();
        foreach (var k in PrayerApi.PrayerKeys)
        {
            if (!d.Timings.TryGetValue(k, out var raw)) continue;
            var t = raw.Split(' ')[0];
            var parts = t.Split(':');
            if (parts.Length < 2) continue;
            var h = int.Parse(parts[0]); var m = int.Parse(parts[1]);
            var local = now.ToOffset(zone.GetUtcOffset(now)).Date;
            var zdt = new DateTimeOffset(local.Year, local.Month, local.Day, h, m, 0, zone.GetUtcOffset(now));
            list.Add((k, zdt, t));
        }
        _prayers = list.ToArray();

        var hDate = d.Date?.Hijri;
        if (hDate != null)
            _hijri.Text = $"{hDate.Day} {hDate.Month?.En} {hDate.Year} AH";

        // weather
        var w = await PrayerApi.GetWeatherAsync(lat, lon, "celsius");
        if (w?.Current is { } c)
            _weather.Text = $"{c.Temp:F0}° {WxLabel(c.Code)}";

        Tick();
    }

    private void Tick()
    {
        var now = DateTimeOffset.Now;
        var nextIdx = Array.FindIndex(_prayers, p => p.instant > now);
        var tomorrow = nextIdx < 0;
        _rows.Children.Clear();
        for (var i = 0; i < _prayers.Length; i++)
        {
            var (key, zdt, t) = _prayers[i];
            var instant = zdt;
            if (tomorrow && key == "Fajr") instant = zdt.AddDays(1);
            var diff = instant - now;
            var status = nextIdx >= 0
                ? (i == nextIdx ? "next" : i == nextIdx - 1 ? "active" : diff > TimeSpan.Zero ? "upcoming" : "past")
                : (i == 0 ? "next" : "past");
            var rel = RelText(diff);
            var row = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12, Margin = new Thickness(0, 4, 0, 4) };
            row.Children.Add(new TextBlock { Text = key, Width = 80, FontWeight = status == "next" ? Microsoft.UI.Text.FontWeights.Bold : Microsoft.UI.Text.FontWeights.SemiBold });
            row.Children.Add(new TextBlock { Text = rel, Opacity = 0.6, HorizontalAlignment = HorizontalAlignment.Stretch });
            row.Children.Add(new TextBlock { Text = t, FontWeight = Microsoft.UI.Text.FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Right });
            _rows.Children.Add(row);
        }
        var ni = nextIdx >= 0 ? nextIdx : 0;
        var nk = _prayers[ni].key;
        var nt = _prayers[ni].time;
        var nInstant = _prayers[ni].instant;
        if (tomorrow && nk == "Fajr") nInstant = nInstant.AddDays(1);
        var left = nInstant - now;
        _nextName.Text = nk;
        _nextTime.Text = nt;
        _countdown.Text = $"{(int)left.TotalHours:D2}:{left.Minutes:D2}:{left.Seconds:D2}";
    }

    private static string RelText(TimeSpan d)
    {
        var a = d.Duration();
        var h = (int)a.TotalHours; var m = a.Minutes;
        return d >= TimeSpan.Zero
            ? (h > 0 ? $"in {h}h {m}m" : $"in {Math.Max(m, 1)}m")
            : (h > 0 ? $"{h}h {m}m ago" : $"{Math.Max(m, 1)}m ago");
    }

    private static string WxLabel(int code) => code switch
    {
        0 => "Clear", 1 => "Mainly clear", 2 => "Partly cloudy", 3 => "Overcast",
        >= 45 and <= 48 => "Fog",
        >= 51 and <= 57 or >= 80 and <= 82 => "Rain",
        >= 61 and <= 67 or >= 95 and <= 99 => "Storm",
        >= 71 and <= 77 or 85 or 86 => "Snow",
        _ => "—"
    };

    private static async Task<(double, double, string)> LocateAsync()
    {
        var ip = await PrayerApi.IpLocateAsync();
        if (ip.HasValue) return (ip.Value.lat, ip.Value.lon, "My Location");
        return (21.4225, 39.8262, "Makkah");
    }

    private void ShowSettings()
    {
        var dlg = new ContentDialog
        {
            Title = "Settings",
            Content = new TextBlock { Text = "Full settings UI lands in the next milestone — method, location, offsets.", TextWrapping = TextWrapping.Wrap },
            CloseButtonText = "OK",
            XamlRoot = Content.XamlRoot
        };
        _ = dlg.ShowAsync();
    }
}
