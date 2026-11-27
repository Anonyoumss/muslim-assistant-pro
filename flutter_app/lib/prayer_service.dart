import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Keyless API client: AlAdhan (prayer times + Hijri + date conversion),
/// Open-Meteo (weather + geocoding), ipwho.is/ipapi.co (IP geolocation),
/// BigDataCloud (reverse geocode).
class PrayerService {
  static const methods = {
    0: 'Shia Ithna-Ashari', 1: 'Univ. Islamic Sciences Karachi', 2: 'ISNA',
    3: 'Muslim World League', 4: 'Umm al-Qura', 5: 'Egypt', 7: 'Univ. Tehran',
    8: 'Gulf Region', 9: 'Kuwait', 10: 'Qatar', 11: 'Singapore',
    12: 'France', 13: 'Turkey', 14: 'Russia', 16: 'Dubai', 17: 'JAKIM',
    18: 'Tunisia', 19: 'Algeria',
  };
  static const prayerKeys = ['Fajr','Sunrise','Dhuhr','Asr','Maghrib','Isha'];

  static Future<dynamic> _get(String url) async {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body);
  }

  static String _p2(int n) => n.toString().padLeft(2, '0');

  /// Returns {prayers:[{key,name,time}], hijri:{day,monthNum,month,year,days}}
  static Future<Map<String, dynamic>> fetchPrayers({
    required double lat, required double lon,
    int method = 3, int school = 0, int hlam = 0,
    Map<String, int> offsets = const {}, int dstOffset = 0,
    bool ramadanBoost = true, DateTime? date,
  }) async {
    final d = date ?? DateTime.now();
    final ds = '${_p2(d.day)}-${_p2(d.month)}-${d.year}';
    var url = 'https://api.aladhan.com/v1/timings/$ds'
        '?latitude=$lat&longitude=$lon&method=$method&school=$school';
    if (hlam >= 1 && hlam <= 3 && method != 4) {
      url += '&latitudeAdjustmentMethod=$hlam';
    }
    final res = await _get(url);
    final data = res['data'];
    final timings = data['timings'] as Map;
    final prayers = <Map<String, dynamic>>[];
    final h = data['date']['hijri'];
    for (final k in prayerKeys) {
      final raw = (timings[k] as String? ?? '').split(' ').first;
      var mins = (offsets[k.toLowerCase()] ?? 0) + dstOffset;
      if (k == 'Isha' && ramadanBoost && h['month']['number'] == 9) mins += 30;
      String time = raw;
      if (raw.contains(':') && mins != 0) {
        final parts = raw.split(':').map(int.parse).toList();
        final tot = ((parts[0] * 60 + parts[1] + mins) % 1440 + 1440) % 1440;
        time = '${_p2(tot ~/ 60)}:${_p2(tot % 60)}';
      }
      prayers.add({'key': k, 'name': k, 'time': time});
    }
    return {
      'prayers': prayers,
      'hijri': {
        'day': h['day'], 'monthNum': h['month']['number'],
        'month': h['month']['en'], 'year': h['year'], 'days': h['month']['days'],
      },
    };
  }

  static Future<Map<String, dynamic>?> detectIpLocation() async {
    try {
      final d = await _get('https://ipwho.is/');
      if (d is Map && d['success'] == true) {
        return {
          'lat': d['latitude'], 'lon': d['longitude'],
          'name': '${d['city'] ?? 'Detected'}${d['country'] != null ? ', ${d['country']}' : ''}',
          'src': 'ip',
        };
      }
    } catch (_) {}
    try {
      final d = await _get('https://ipapi.co/json/');
      if (d is Map && d['latitude'] != null) {
        return {
          'lat': d['latitude'], 'lon': d['longitude'],
          'name': '${d['city'] ?? 'Detected'}${d['country_name'] != null ? ', ${d['country_name']}' : ''}',
          'src': 'ip',
        };
      }
    } catch (_) {}
    return null;
  }

  static Future<String> reverseGeocode(double lat, double lon) async {
    try {
      final d = await _get('https://api.bigdatacloud.net/data/reverse-geocode-client'
          '?latitude=$lat&longitude=$lon&localityLanguage=en');
      if (d is Map) {
        return [d['city'] ?? d['locality'], d['countryName']]
            .whereType<String>().where((s) => s.isNotEmpty).join(', ');
      }
    } catch (_) {}
    return '';
  }

  static Future<List<Map<String, dynamic>>> searchCities(String q) async {
    try {
      final d = await _get('https://geocoding-api.open-meteo.com/v1/search'
          '?name=${Uri.encodeComponent(q)}&count=12&language=en&format=json');
      return ((d['results'] as List?) ?? [])
          .map((r) => {
                'name': r['name'], 'country': r['country'],
                'admin1': r['admin1'], 'lat': r['latitude'], 'lon': r['longitude'],
                'timezone': r['timezone'],
              })
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>?> fetchWeather(
      double lat, double lon, String unit) async {
    try {
      final d = await _get('https://api.open-meteo.com/v1/forecast'
          '?latitude=$lat&longitude=$lon'
          '&current=temperature_2m,apparent_temperature,weather_code'
          '&daily=temperature_2m_max,temperature_2m_min'
          '&temperature_unit=${unit == 'fahrenheit' ? 'fahrenheit' : 'celsius'}&timezone=auto');
      final c = d['current'];
      return {
        'temp': c['temperature_2m'].round(),
        'feels': c['apparent_temperature'].round(),
        'code': c['weather_code'],
        'high': d['daily']['temperature_2m_max'][0].round(),
        'low': d['daily']['temperature_2m_min'][0].round(),
      };
    } catch (_) {
      return null;
    }
  }

  static Future<String> gToH(String date) async {
    final d = await _get('https://api.aladhan.com/v1/gToH/$date');
    final h = d['data']['hijri'];
    return '${h['day']} ${h['month']['en']} ${h['year']} AH';
  }

  static Future<String> hToG(String date) async {
    final d = await _get('https://api.aladhan.com/v1/hToG/$date');
    return d['data']['gregorian']['date'] as String;
  }
}
