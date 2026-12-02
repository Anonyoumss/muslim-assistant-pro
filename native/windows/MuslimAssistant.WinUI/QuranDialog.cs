using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Media.Core;
using Windows.Media.Playback;

namespace MuslimAssistantPro;

/// <summary>
/// Quran player dialog — AlQuran Cloud API: 114 surahs, editions (reciters), ayah audio.
/// Surah picker → loads ayahs (Arabic or translated edition) → tap an ayah to play, or play whole surah.
/// </summary>
public sealed class QuranDialog
{
    private readonly Window _owner;
    private readonly ListView _list = new() { Height = 380, SelectionMode = ListViewSelectionMode.None };
    private readonly TextBlock _info = new() { TextWrapping = TextWrapping.Wrap, FontSize = 13, Opacity = 0.85 };
    private readonly TextBlock _status = new() { FontSize = 12, Opacity = 0.7 };
    private readonly ComboBox _surahBox = new() { PlaceholderText = "Surah…", HorizontalAlignment = HorizontalAlignment.Stretch };
    private readonly ComboBox _editionBox = new() { PlaceholderText = "Reciter…", HorizontalAlignment = HorizontalAlignment.Stretch };
    private readonly Button _playBtn = new() { Content = "▶ Play surah", HorizontalAlignment = HorizontalAlignment.Stretch };
    private readonly Button _stopBtn = new() { Content = "■ Stop", HorizontalAlignment = HorizontalAlignment.Stretch };
    private MediaPlayer? _player;
    private List<QuranApi.Surah>? _surahs;
    private List<QuranApi.AudioEdition>? _editions;
    private List<QuranApi.QuranAyah>? _ayahs;
    private int _surahNum = 1;

    public QuranDialog(Window owner) => _owner = owner;

    public async Task ShowAsync()
    {
        _ = LoadMetaAsync();

        var panel = new StackPanel { Spacing = 10, MinWidth = 460 };
        panel.Children.Add(new TextBlock { Text = "QURAN", FontWeight = Microsoft.UI.Text.FontWeights.Bold, FontSize = 12 });
        panel.Children.Add(_surahBox);
        panel.Children.Add(_editionBox);
        panel.Children.Add(new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _playBtn, _stopBtn } });
        panel.Children.Add(_status);
        panel.Children.Add(_info);
        panel.Children.Add(_list);

        _surahBox.SelectionChanged += async (_, _) => await LoadAyahsAsync();
        _editionBox.SelectionChanged += async (_, _) => await LoadAyahsAsync();
        _playBtn.Click += (_, _) => PlaySurah();
        _stopBtn.Click += (_, _) => StopPlayback();
        _list.ItemClick += (_, e) =>
        {
            if (e.ClickedItem is AyahItem item) PlayAyah(item.Ayah);
        };

        var dlg = new ContentDialog
        {
            Title = "Quran",
            Content = panel,
            CloseButtonText = "Close",
            XamlRoot = _owner.Content.XamlRoot
        };
        dlg.Closed += (_, _) => StopPlayback();
        await dlg.ShowAsync();
    }

    private async Task LoadMetaAsync()
    {
        _status.Text = "Loading…";
        _surahs = await QuranApi.GetSurahsAsync();
        if (_surahs != null)
            foreach (var s in _surahs)
                _surahBox.Items.Add(new ComboBoxItem { Content = $"{s.Number}. {s.EnglishName} — {s.Name}", Tag = s.Number });

        _editions = await QuranApi.GetRecitersAsync();
        if (_editions != null)
        {
            // prefer editions that have audio; default to first Arabic recitation
            foreach (var ed in _editions.Where(e => e.Format == "audio").Take(60))
                _editionBox.Items.Add(new ComboBoxItem { Content = $"{ed.EnglishName} ({ed.Identifier})", Tag = ed.Identifier });
        }
        _status.Text = "";
    }

    private async Task LoadAyahsAsync()
    {
        if (_surahBox.SelectedIndex < 0 || _surahs == null) return;
        var surah = _surahs[_surahBox.SelectedIndex];
        _surahNum = surah.Number;
        var edition = EditionId();
        _status.Text = $"Loading {surah.EnglishName}…";
        _ayahs = await QuranApi.GetAyahsAsync(surah.Number, 1, surah.NumberOfAyahs, edition);
        _list.ItemsSource = null;
        _list.Items.Clear();
        if (_ayahs == null) { _status.Text = "Could not load ayahs (offline?)"; return; }
        foreach (var a in _ayahs)
            _list.Items.Add(new AyahItem(a));
        _info.Text = $"{surah.Name} — {surah.EnglishName} ({surah.NumberOfAyahs} ayahs) · tap an ayah to play";
        _status.Text = "";
    }

    private int EditionId()
    {
        if (_editionBox.SelectedIndex >= 0 &&
            _editionBox.SelectedItem is ComboBoxItem ci && ci.Tag is int id) return id;
        return 1; // Mishary Rashid Alafasy
    }

    private void PlaySurah()
    {
        var url = QuranApi.SurahAudioUrl(EditionId(), _surahNum);
        _status.Text = $"Playing surah {_surahNum}…";
        Play(url);
    }

    private void PlayAyah(QuranApi.QuranAyah ayah)
    {
        var url = QuranApi.AudioUrl(EditionId(), ayah.Number);
        _status.Text = $"Playing ayah {ayah.NumberInSurah}…";
        Play(url);
    }

    private void Play(string url)
    {
        StopPlayback();
        _player = new MediaPlayer();
        _player.Source = MediaSource.CreateFromUri(new Uri(url));
        _player.Volume = Math.Clamp(AppSettings.Volume / 100.0, 0, 1);
        _player.Play();
        _status.Text = "▶ Playing — tap Stop to end";
    }

    private void StopPlayback()
    {
        try { _player?.Pause(); _player?.Dispose(); } catch { }
        _player = null;
    }

    private sealed class AyahItem(QuranApi.QuranAyah a)
    {
        public string Text => $"{a.NumberInSurah}. {a.Text}";
        public QuranApi.QuranAyah Ayah => a;
    }

}
