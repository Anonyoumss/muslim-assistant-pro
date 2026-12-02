using System.Linq;
using System.Text.Json;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Media.Core;
using Windows.Media.Playback;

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
        InitializeComponent();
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

        _weather = new TextBlock { VerticalAlignment = VerticalAlignment.Top };
        _location = new TextBlock { VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(8, 0, 0, 0) };
        var refresh = new Button { Content = "↻", Padding = new Thickness(10) };
        refresh.Click += (_, _) => _ = RefreshAsync();
        var quran = new Button { Content = "📖", Padding = new Thickness(10), ToolTipService.ToolTip = "Quran" };
        quran.Click += (_, _) => { _ = new QuranDialog(this).ShowAsync(); };
        var settings = new Button { Content = "⚙", Padding = new Thickness(10) };
        settings.Click += (_, _) => ShowSettings();
        header.Children.Add(_weather); header.Children.Add(_location);
        header.Children.Add(refresh); header.Children.Add(quran); header.Children.Add(settings);
        col.Children.Add(header);

        _status = new TextBlock { Foreground = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Colors.Orange) };
        col.Children.Add(_status);

        // Hero card
        var hero = new Border
        {
            CornerRadius = new CornerRadius(28),
            Padding = new Thickness(18),
            Background = new Microsoft.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(255, 79, 70, 229))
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

        root.Children.Add(new ScrollViewer { Content = col });
        Content = root;
        ExtendsContentIntoTitleBar = true;
        try { SystemBackdrop = new Microsoft.UI.Xaml.Media.MicaBackdrop(); } catch { }

        _timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
        _timer.Tick += (_, _) => Tick();
        _timer.Start();

        _ = RefreshAsync();
    }

    private async Task RefreshAsync()
    {
        _status.Text = "Loading…";
        var (lat, lon, name) = await LocateAsync();
        var r = await PrayerApi.GetTimingsAsync(lat, lon, AppSettings.Method, AppSettings.School);
        if (r?.Data is not { } d || d.Timings.Count == 0) { _status.Text = "Offline — check connection"; return; }
        _status.Text = "";
        _location.Text = name;
        _tz = !string.IsNullOrEmpty(AppSettings.TimezoneOverride) ? AppSettings.TimezoneOverride : (d.Meta?.Timezone ?? TimeZoneInfo.Local.Id);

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
        if (AppSettings.WeatherEnabled)
        {
            var w = await PrayerApi.GetWeatherAsync(lat, lon, "celsius");
            if (w?.Current is { } c)
                _weather.Text = $"{c.Temp:F0}° {WxLabel(c.Code)}";
        }
        else _weather.Text = "";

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
            var inner = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12 };
            inner.Children.Add(new TextBlock { Text = key, Width = 80, FontWeight = status == "next" ? Microsoft.UI.Text.FontWeights.Bold : Microsoft.UI.Text.FontWeights.SemiBold });
            inner.Children.Add(new TextBlock { Text = rel, Opacity = status == "past" ? 0.6 : 0.85, HorizontalAlignment = HorizontalAlignment.Stretch });
            inner.Children.Add(new TextBlock { Text = t, FontWeight = Microsoft.UI.Text.FontWeights.Bold, HorizontalAlignment = HorizontalAlignment.Right });
            var card = new Border
            {
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(14, 10, 14, 10),
                Margin = new Thickness(0, 3, 0, 3),
                Background = status == "next"
                    ? new Microsoft.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(255, 79, 70, 229))
                    : new Microsoft.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(30, 128, 128, 128)),
                Child = inner
            };
            if (status == "next")
                foreach (var tb in inner.Children.OfType<TextBlock>()) tb.Foreground = new Microsoft.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(255, 255, 255, 255));
            _rows.Children.Add(card);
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
        if (AppSettings.ManualLocation)
            return (AppSettings.Lat, AppSettings.Lon,
                string.IsNullOrEmpty(AppSettings.LocName) ? "Custom location" : AppSettings.LocName);
        var ip = await PrayerApi.IpLocateAsync();
        if (ip.HasValue) return (ip.Value.lat, ip.Value.lon, $"{ip.Value.city ?? "My Location"}");
        return (21.4225, 39.8262, "Makkah");
    }

    private async void ShowSettings()
    {
        ContentDialog? dlg = null;
        var panel = new StackPanel { Spacing = 12, MinWidth = 420 };

        // ── Location ──
        panel.Children.Add(new TextBlock { Text = "LOCATION", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 12 });
        var modeBox = new ComboBox { HorizontalAlignment = HorizontalAlignment.Stretch };
        foreach (var (id, label) in new[] { ("auto","Auto (GPS → IP)"), ("gps","GPS only"), ("ip","IP only"), ("manual","Manual") })
            modeBox.Items.Add(new ComboBoxItem { Content = label, Tag = id });
        modeBox.SelectedIndex = Math.Max(0, Array.FindIndex(new[] {"auto","gps","ip","manual"}, m => m == AppSettings.LocationMode));
        panel.Children.Add(modeBox);

        var cityBox = new TextBox { PlaceholderText = "Search city…", HorizontalAlignment = HorizontalAlignment.Stretch };
        var cityResults = new StackPanel { Spacing = 2 };
        panel.Children.Add(cityBox); panel.Children.Add(cityResults);
        cityBox.KeyDown += async (_, e) =>
        {
            if (e.Key != Windows.System.VirtualKey.Enter || cityBox.Text.Trim().Length < 2) return;
            cityResults.Children.Clear();
            var hits = await PrayerApi.GeocodeAsync(cityBox.Text.Trim());
            if (hits == null) return;
            foreach (var h in hits.Take(6))
            {
                var btn = new Button
                {
                    Content = $"{h.Name}{(string.IsNullOrEmpty(h.Admin1) ? "" : ", " + h.Admin1)}{(string.IsNullOrEmpty(h.Country) ? "" : " — " + h.Country)}",
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    HorizontalContentAlignment = HorizontalAlignment.Left,
                    Padding = new Thickness(10, 6, 10, 6)
                };
                btn.Click += (_, _) =>
                {
                    AppSettings.Lat = h.Latitude; AppSettings.Lon = h.Longitude;
                    AppSettings.LocName = h.Name ?? ""; AppSettings.ManualLocation = true;
                    AppSettings.LocationMode = "manual";
                    locInfo.Text = $"Saved: {h.Name}";
                    _ = RefreshAsync();
                    dlg?.Hide();
                };
                cityResults.Children.Add(btn);
            }
        };

        var locInfo = new TextBox { PlaceholderText = "Location name (optional)", Text = AppSettings.LocName,
            HorizontalAlignment = HorizontalAlignment.Stretch };
        var coordRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        var latBox = new TextBox { PlaceholderText = "Latitude", Text = AppSettings.ManualLocation ? AppSettings.Lat.ToString("0.####") : "", Width = 140 };
        var lonBox = new TextBox { PlaceholderText = "Longitude", Text = AppSettings.ManualLocation ? AppSettings.Lon.ToString("0.####") : "", Width = 140 };
        coordRow.Children.Add(latBox); coordRow.Children.Add(lonBox);
        panel.Children.Add(locInfo); panel.Children.Add(coordRow);

        var gpsBtn = new Button { Content = "◎ Use GPS now", HorizontalAlignment = HorizontalAlignment.Left };
        gpsBtn.Click += async (_, _) =>
        {
            var g = await PrayerApi.GpsLocateAsync();
            if (g.HasValue) { AppSettings.Lat = g.Value.lat; AppSettings.Lon = g.Value.lon; AppSettings.LocationMode = "gps"; AppSettings.ManualLocation = false; _ = RefreshAsync(); dlg?.Hide(); }
        };
        var ipBtn = new Button { Content = "◎ Use IP location", HorizontalAlignment = HorizontalAlignment.Left };
        ipBtn.Click += async (_, _) =>
        {
            var ip = await PrayerApi.IpLocateAsync();
            if (ip.HasValue) { AppSettings.Lat = ip.Value.lat; AppSettings.Lon = ip.Value.lon; AppSettings.LocationMode = "ip"; AppSettings.ManualLocation = false; _ = RefreshAsync(); dlg?.Hide(); }
        };
        var detectRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        detectRow.Children.Add(gpsBtn); detectRow.Children.Add(ipBtn);
        panel.Children.Add(detectRow);

        // ── Prayer calculation ──
        panel.Children.Add(new TextBlock { Text = "PRAYER CALCULATION", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 12, Margin = new Thickness(0, 8, 0, 0) });
        var methodBox = new ComboBox { HorizontalAlignment = HorizontalAlignment.Stretch };
        foreach (var m in PrayerApi.Methods) methodBox.Items.Add(new ComboBoxItem { Content = m.Name });
        methodBox.SelectedIndex = Math.Max(0, Array.FindIndex(PrayerApi.Methods, m => m.Id == AppSettings.Method));
        panel.Children.Add(methodBox);
        var schoolBox = new ComboBox { HorizontalAlignment = HorizontalAlignment.Stretch };
        schoolBox.Items.Add(new ComboBoxItem { Content = "Standard (Shafi, Maliki, Hanbali)" });
        schoolBox.Items.Add(new ComboBoxItem { Content = "Hanafi" });
        schoolBox.SelectedIndex = AppSettings.School;
        panel.Children.Add(schoolBox);
        var tzBox = new TextBox { PlaceholderText = "Timezone override (e.g. Asia/Riyadh, blank = auto)", Text = AppSettings.TimezoneOverride,
            HorizontalAlignment = HorizontalAlignment.Stretch };
        panel.Children.Add(tzBox);

        // ── Adhan & alerts ──
        panel.Children.Add(new TextBlock { Text = "ADHAN & ALERTS", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 12, Margin = new Thickness(0, 8, 0, 0) });
        var volSlider = new Slider { Minimum = 0, Maximum = 100, Value = AppSettings.Volume, Width = 320 };
        var volLbl = new TextBlock { Text = $"Volume: {AppSettings.Volume}%", FontSize = 12 };
        volSlider.ValueChanged += (_, _) => { volLbl.Text = $"Volume: {(int)volSlider.Value}%"; };
        panel.Children.Add(volLbl); panel.Children.Add(volSlider);
        var soundBox = new ComboBox { HorizontalAlignment = HorizontalAlignment.Stretch };
        soundBox.Items.Add(new ComboBoxItem { Content = "Default system sound", Tag = "bell" });
        soundBox.Items.Add(new ComboBoxItem { Content = "Chime", Tag = "chime" });
        soundBox.Items.Add(new ComboBoxItem { Content = "Bells", Tag = "bells" });
        var si = Math.Max(0, soundBox.Items.IndexOf(soundBox.Items.FirstOrDefault(i => (i as ComboBoxItem)?.Tag as string == AppSettings.Sound) ?? soundBox.Items[0]));
        soundBox.SelectedIndex = si;
        panel.Children.Add(soundBox);
        var testBtn = new Button { Content = "🔊 Test sound", HorizontalAlignment = HorizontalAlignment.Left };
        testBtn.Click += (_, _) =>
        {
            try {
                var player = new MediaPlayer();
                player.Volume = volSlider.Value / 100.0;
                // pick a bundled Windows notification sound by name
                var snd = soundBox.SelectedIndex switch { 1 => "chimes", 2 => "notify", _ => "notify" };
                player.Source = MediaSource.CreateFromUri(new Uri($"ms-winsoundevent:Notification.{snd}"));
                player.Play();
            } catch { }
        };
        panel.Children.Add(testBtn);
        var adhanToggle = new ToggleSwitch { Header = "Play sound at prayer times", IsOn = AppSettings.Adhan };
        var notifyToggle = new ToggleSwitch { Header = "Show notifications", IsOn = AppSettings.Notify };
        panel.Children.Add(adhanToggle); panel.Children.Add(notifyToggle);

        // ── Weather ──
        panel.Children.Add(new TextBlock { Text = "WEATHER", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 12, Margin = new Thickness(0, 8, 0, 0) });
        var wxToggle = new ToggleSwitch { Header = "Show weather", IsOn = AppSettings.WeatherEnabled };
        panel.Children.Add(wxToggle);

        dlg = new ContentDialog
        {
            Title = "Settings",
            Content = new ScrollViewer { Content = panel, MaxHeight = 560 },
            PrimaryButtonText = "Save",
            CloseButtonText = "Cancel",
            XamlRoot = Content.XamlRoot
        };
        dlg.PrimaryButtonClick += (_, _) =>
        {
            if (methodBox.SelectedIndex >= 0) AppSettings.Method = PrayerApi.Methods[methodBox.SelectedIndex].Id;
            AppSettings.School = schoolBox.SelectedIndex;
            AppSettings.WeatherEnabled = wxToggle.IsOn;
            AppSettings.TimezoneOverride = tzBox.Text.Trim();
            AppSettings.Volume = (int)volSlider.Value;
            AppSettings.Adhan = adhanToggle.IsOn;
            AppSettings.Notify = notifyToggle.IsOn;
            AppSettings.Sound = (soundBox.SelectedItem as ComboBoxItem)?.Tag as string ?? "bell";
            if (double.TryParse(latBox.Text, out var la) && double.TryParse(lonBox.Text, out var lo))
            {
                AppSettings.ManualLocation = true;
                AppSettings.Lat = la; AppSettings.Lon = lo; AppSettings.LocName = locInfo.Text.Trim();
                AppSettings.LocationMode = "manual";
            }
            _ = RefreshAsync();
        };
        await dlg.ShowAsync();
    }

}
