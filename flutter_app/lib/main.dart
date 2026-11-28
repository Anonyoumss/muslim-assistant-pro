import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_service.dart';

void main() => runApp(const MuslimAssistantApp());

class MuslimAssistantApp extends StatelessWidget {
  const MuslimAssistantApp({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return MaterialApp(
      title: 'Muslim Assistant Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: dark ? Brightness.dark : Brightness.light,
        colorSchemeSeed: const Color(0xFF6750A4),
        fontFamily: 'Roboto',
      ),
      home: const HomePage(),
    );
  }
}

class Prayer {
  final String key, name, time;
  DateTime? dateObj;
  String status = 'past', rel = '';
  Prayer(this.key, this.name, this.time);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Prayer> prayers = [];
  Map<String, dynamic>? hijri, weather, loc;
  Prayer? next, active;
  String countdown = '--:--:--', countdownLong = '', statusText = '';
  String locName = 'Locating…';
  Timer? ticker, refresher;
  // settings
  int method = 3, school = 0, hlam = 0;
  bool ramadan = true, notify = false, adhan = false, weatherOn = true;
  String unit = 'celsius', fmt = 'system', locMode = 'auto';
  double lat = 0, lon = 0; String tz = '', locationName = '';
  final Map<String, int> offsets = {};
  int hijriOffset = 0; String dstMode = 'auto';

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _refresh();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    refresher = Timer.periodic(const Duration(minutes: 30), (_) => _refresh());
  }

  @override
  void dispose() { ticker?.cancel(); refresher?.cancel(); super.dispose(); }

  Future<void> _loadSettings() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      method = p.getInt('method') ?? 3;
      school = p.getInt('school') ?? 0;
      hlam = p.getInt('hlam') ?? 0;
      ramadan = p.getBool('ramadan') ?? true;
      notify = p.getBool('notify') ?? false;
      adhan = p.getBool('adhan') ?? false;
      weatherOn = p.getBool('weather') ?? true;
      unit = p.getString('unit') ?? 'celsius';
      fmt = p.getString('fmt') ?? 'system';
      locMode = p.getString('locMode') ?? 'auto';
      lat = p.getDouble('lat') ?? 0;
      lon = p.getDouble('lon') ?? 0;
      tz = p.getString('tz') ?? '';
      locationName = p.getString('locationName') ?? '';
      hijriOffset = p.getInt('hijriOffset') ?? 0;
      dstMode = p.getString('dstMode') ?? 'auto';
      for (final k in ['fajr','sunrise','dhuhr','asr','maghrib','isha']) {
        offsets[k] = p.getInt('off_$k') ?? 0;
      }
    });
  }

  int get _dst => dstMode == 'plus' ? 60 : (dstMode == 'minus' || dstMode == 'off') ? -60 : 0;

  Future<void> _refresh() async {
    try {
      Map<String, dynamic>? l;
      if (locMode == 'manual' && lat != 0 && lon != 0) {
        l = {'lat': lat, 'lon': lon, 'name': locationName.isEmpty ? 'Custom' : locationName};
      } else {
        l = await PrayerService.detectIpLocation();
        if (l != null) {
          final rn = await PrayerService.reverseGeocode(l['lat'], l['lon']);
          if (rn.isNotEmpty) l['name'] = rn;
        }
      }
      l ??= {'lat': 21.4225, 'lon': 39.8262, 'name': 'Makkah'};
      loc = l;
      final r = await PrayerService.fetchPrayers(
        lat: (l['lat'] as num).toDouble(), lon: (l['lon'] as num).toDouble(),
        method: method, school: school, hlam: hlam,
        offsets: offsets, dstOffset: _dst, ramadanBoost: ramadan);
      if (!mounted) return;
      setState(() {
        prayers
          ..clear()
          ..addAll((r['prayers'] as List).map((p) =>
              Prayer(p['key'], p['name'], p['time'])));
        hijri = r['hijri'] as Map<String, dynamic>;
        locName = l!['name'] as String;
        statusText = '';
      });
      _compute();
      if (weatherOn) {
        final w = await PrayerService.fetchWeather(
            (l['lat'] as num).toDouble(), (l['lon'] as num).toDouble(), unit);
        if (mounted && w != null) setState(() => weather = w);
      }
    } catch (_) {
      if (mounted) setState(() => statusText = 'Offline — cached times');
    }
  }

  String _fmt(String hhmm) {
    if (hhmm.isEmpty) return '--:--';
    final p = hhmm.split(':').map(int.parse).toList();
    final d = DateTime.now().copyWith(hour: p[0], minute: p[1]);
    if (fmt == 'h24') return '${p[0].toString().padLeft(2, '0')}:${p[1].toString().padLeft(2, '0')}';
    if (fmt == 'h12') {
      final ap = p[0] >= 12 ? 'PM' : 'AM';
      final h = p[0] % 12 == 0 ? 12 : p[0] % 12;
      return '$h:${p[1].toString().padLeft(2, '0')} $ap';
    }
    return DateFormat.jm().format(d);
  }

  String _rel(Duration diff) {
    final neg = diff.isNegative;
    var m = diff.inMinutes.abs(), h = m ~/ 60; m %= 60;
    if (!neg) return h > 0 ? 'in ${h}h ${m}m' : 'in ${m > 0 ? m : 1}m';
    return h > 0 ? '${h}h ${m}m ago' : '${m > 0 ? m : 1}m ago';
  }

  void _compute() {
    final now = DateTime.now();
    var nextIdx = -1, activeIdx = -1;
    for (var i = 0; i < prayers.length; i++) {
      final p = prayers[i];
      final t = p.time.split(':').map(int.parse).toList();
      p.dateObj = DateTime(now.year, now.month, now.day, t[0], t[1]);
      final diff = p.dateObj!.difference(now);
      if (diff.isNegative) {
        p.status = 'past'; p.rel = _rel(diff); activeIdx = i;
      } else {
        p.status = 'upcoming'; p.rel = _rel(diff);
        if (nextIdx == -1) nextIdx = i;
      }
    }
    if (nextIdx == -1 && prayers.isNotEmpty) {
      final f = prayers.firstWhere((p) => p.key == 'Fajr', orElse: () => prayers.first);
      f.dateObj = f.dateObj!.add(const Duration(days: 1));
      f.rel = _rel(f.dateObj!.difference(now));
      nextIdx = prayers.indexOf(f);
    } else if (nextIdx > 0) {
      prayers[nextIdx - 1].status = 'active';
      prayers[nextIdx - 1].rel = 'Now';
    }
    if (nextIdx != -1) prayers[nextIdx].status = 'next';
    next = nextIdx != -1 ? prayers[nextIdx] : null;
    active = activeIdx != -1 ? prayers[activeIdx] : null;
  }

  void _tick() {
    if (!mounted || prayers.isEmpty) return;
    _compute();
    final np = next;
    if (np?.dateObj == null) { countdown = '--:--:--'; countdownLong = ''; }
    else {
      var diff = np!.dateObj!.difference(DateTime.now());
      if (diff.isNegative) { _compute(); return; }
      final h = diff.inHours, m = diff.inMinutes % 60, s = diff.inSeconds % 60;
      countdown = '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
      countdownLong = '${h}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s left';
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final hijriStr = hijri == null ? '' : (() {
      var d = hijri!['day'] as int, m = hijri!['monthNum'] as int,
          days = hijri!['days'] as int, y = hijri!['year'] as String;
      d += hijriOffset;
      while (d > days) { d -= days; m++; if (m > 12) { m = 1; y = '${int.parse(y) + 1}'; } days = days == 29 ? 30 : 29; }
      while (d < 1) { m--; if (m < 1) { m = 12; y = '${int.parse(y) - 1}'; } days = days == 29 ? 30 : 29; d += days; }
      return '$d ${hijri!['month']} $y AH';
    })();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(DateFormat('EEEE').format(now),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text(DateFormat('d MMMM y').format(now),
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                if (hijriStr.isNotEmpty)
                  Text(hijriStr, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              ])),
              if (weatherOn && weather != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip(avatar: Text(_wxIcon(weather!['code'])),
                      label: Text('${weather!['temp']}°')),
                ),
              IconButton(icon: const Icon(Icons.my_location),
                  tooltip: 'Use my location', onPressed: _refresh),
              IconButton(icon: const Icon(Icons.settings_outlined),
                  onPressed: _showSettings),
            ]),
            if (statusText.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 4),
                  child: Text(statusText,
                      style: const TextStyle(color: Colors.orange, fontSize: 12))),
            const SizedBox(height: 8),
            // Hero
            Card(
              color: cs.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    _chip(active != null ? 'ACTIVE · ${active!.name.toUpperCase()}' : 'NEXT PRAYER'),
                    const Spacer(),
                    _chip(countdown, timer: true),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: Text(next?.name ?? '—',
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800,
                            color: cs.onPrimary))),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(next != null ? _fmt(next!.time) : '',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                              color: cs.onPrimary)),
                      Text(countdownLong, style: TextStyle(fontSize: 12, color: cs.onPrimary.withValues(alpha: .85))),
                    ]),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            // Schedule
            ...prayers.map((p) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: p.status == 'next' ? cs.primary
                  : p.status == 'active' ? cs.primary.withValues(alpha: .3)
                  : p.status == 'past' ? Colors.transparent : cs.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: p.status == 'active' ? BorderSide(color: cs.primary) : BorderSide.none,
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: p.status == 'next' ? Colors.white24 : cs.primary.withValues(alpha: .18),
                  child: Text(p.name[0],
                      style: TextStyle(color: p.status == 'next' ? cs.onPrimary : cs.primary,
                          fontWeight: FontWeight.w700)),
                ),
                title: Text(p.name,
                    style: TextStyle(fontWeight: p.status == 'next' || p.status == 'active'
                        ? FontWeight.w700 : FontWeight.w500,
                        color: p.status == 'next' ? cs.onPrimary : null)),
                subtitle: Text(p.rel, style: TextStyle(
                    fontSize: 12, color: p.status == 'next' ? cs.onPrimary.withValues(alpha: .85)
                        : cs.onSurfaceVariant)),
                trailing: Text(_fmt(p.time),
                    style: TextStyle(fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: p.status == 'next' ? cs.onPrimary : null)),
              ),
            )),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(PrayerService.methods[method] ?? '',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              TextButton.icon(onPressed: _refresh,
                  icon: const Icon(Icons.refresh, size: 16), label: const Text('Refresh')),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, {bool timer = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8,
            fontFamily: timer ? 'monospace' : null)),
      );

  String _wxIcon(int code) {
    const m = {0:'☀️',1:'🌤️',2:'⛅',3:'☁️',45:'🌫️',48:'🌫️',51:'🌦️',53:'🌦️',55:'🌧️',
      61:'🌧️',63:'🌧️',65:'🌧️',71:'🌨️',73:'🌨️',75:'❄️',80:'🌦️',81:'🌧️',82:'⛈️',
      85:'🌨️',95:'⛈️',96:'⛈️',99:'⛈️'};
    return m[code] ?? '🌡️';
  }

  void _showSettings() {
    showModalBottomSheet(context: context, isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      Widget dd<T>(String label, T val, List<DropdownMenuItem<T>> items, void Function(T?) onC) =>
          DropdownButtonFormField<T>(initialValue: val, decoration: InputDecoration(labelText: label),
              items: items, onChanged: onC);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ListView(padding: const EdgeInsets.all(20), shrinkWrap: true, children: [
          const Text('Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          dd<String>('Location mode', locMode, const [
            DropdownMenuItem(value: 'auto', child: Text('Auto (GPS/IP)')),
            DropdownMenuItem(value: 'manual', child: Text('Manual'))],
            (v) => setS(() => locMode = v!)),
          TextField(decoration: const InputDecoration(labelText: 'Latitude'),
              keyboardType: TextInputType.number,
              onChanged: (v) => lat = double.tryParse(v) ?? 0),
          TextField(decoration: const InputDecoration(labelText: 'Longitude'),
              keyboardType: TextInputType.number,
              onChanged: (v) => lon = double.tryParse(v) ?? 0),
          TextField(decoration: const InputDecoration(labelText: 'Location name'),
              onChanged: (v) => locationName = v),
          const SizedBox(height: 8),
          dd<int>('Calculation method', method,
              PrayerService.methods.entries.map((e) =>
                  DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              (v) => setS(() => method = v!)),
          dd<int>('Asr school', school, const [
            DropdownMenuItem(value: 0, child: Text("Shafi'i/Maliki/Hanbali")),
            DropdownMenuItem(value: 1, child: Text('Hanafi'))],
            (v) => setS(() => school = v!)),
          dd<String>('Time format', fmt, const [
            DropdownMenuItem(value: 'system', child: Text('System')),
            DropdownMenuItem(value: 'h12', child: Text('12-hour')),
            DropdownMenuItem(value: 'h24', child: Text('24-hour'))],
            (v) => setS(() => fmt = v!)),
          SwitchListTile(title: const Text('Isha +30 min in Ramadan'),
              value: ramadan, onChanged: (v) => setS(() => ramadan = v)),
          SwitchListTile(title: const Text('Weather'),
              value: weatherOn, onChanged: (v) => setS(() => weatherOn = v)),
          SwitchListTile(title: const Text('Notify at prayer times'),
              value: notify, onChanged: (v) => setS(() => notify = v)),
          SwitchListTile(title: const Text('Play adhan sound'),
              value: adhan, onChanged: (v) => setS(() => adhan = v)),
          FilledButton(onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.setInt('method', method); await p.setInt('school', school);
            await p.setInt('hlam', hlam); await p.setBool('ramadan', ramadan);
            await p.setBool('notify', notify); await p.setBool('adhan', adhan);
            await p.setBool('weather', weatherOn);
            await p.setString('unit', unit); await p.setString('fmt', fmt);
            await p.setString('locMode', locMode); await p.setString('tz', tz);
            await p.setString('locationName', locationName);
            await p.setDouble('lat', lat); await p.setDouble('lon', lon);
            await p.setInt('hijriOffset', hijriOffset);
            await p.setString('dstMode', dstMode);
            for (final e in offsets.entries) await p.setInt('off_${e.key}', e.value);
            if (ctx.mounted) Navigator.pop(ctx);
            _refresh();
          }, child: const Text('Save')),
        ]),
      );
    }));
  }
}
