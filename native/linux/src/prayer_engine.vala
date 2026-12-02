/* PrayerEngine — keyless API layer for the GTK app.
 * Contract: docs/API.md. Uses libsoup-3.0 + json-glib. */

using Gee;

public class PrayerRow : Object {
    public string key { get; set; default = ""; }
    public string time { get; set; default = ""; }
    public string status { get; set; default = ""; }
    public string rel { get; set; default = ""; }
}

public class Payload : Object {
    public string location_name { get; set; default = ""; }
    public string method { get; set; default = ""; }
    public int hijri_day { get; set; default = 1; }
    public string hijri_month { get; set; default = ""; }
    public int hijri_year { get; set; default = 1447; }
    public Gee.List<PrayerRow> prayers { get; set; default = null; }
    public string next_key { get; set; default = ""; }
    public string next_time { get; set; default = ""; }
    public int64 next_seconds_left { get; set; default = 0; }
    public bool weather_enabled { get; set; default = true; }
    public string weather_label { get; set; default = ""; }
    public double weather_temp { get; set; default = 0; }
    public string weather_unit { get; set; default = "celsius"; }
    public int64 updated_at { get; set; default = 0; }
}

public class PrayerEngine : Object {
    public signal void payload_changed ();
    public signal void quran_ready (Gee.ArrayList<string> surah_names, Gee.ArrayList<string> reciter_names);
    public signal void quran_status (string text);
    public signal void quran_ayahs (Gee.ArrayList<string> rows);

    private Gee.ArrayList<int> quran_surah_nums = new Gee.ArrayList<int> ();
    private Gee.ArrayList<int> quran_reciter_ids = new Gee.ArrayList<int> ();

    public Payload? payload { get; private set; }
    public string last_error { get; private set; default = ""; }

    private Soup.Session session;
    private int method = 3;
    private int school = 0;
    private bool manual_location = false;
    private double manual_lat = 21.4225;
    private double manual_lon = 39.8262;
    private string manual_name = "";
    private bool weather_enabled = true;
    private string location_mode = "auto";   // auto | gps | ip | manual
    private int volume = 80;
    private string sound = "bell";
    private bool adhan = false;
    private bool notify = false;
    private File settings_file;

    public static string[] method_names = {
        "Shia Ithna-Ashari", "Univ. Islamic Sciences Karachi", "ISNA",
        "Muslim World League", "Umm al-Qura", "Egypt", "Univ. Tehran",
        "Gulf Region", "Kuwait", "Qatar", "Singapore", "France",
        "Turkey", "Russia", "Dubai", "JAKIM", "Tunisia", "Algeria"
    };
    public static int[] method_ids = { 0,1,2,3,4,5,7,8,9,10,11,12,13,14,16,17,18,19 };

    public PrayerEngine () {
        session = new Soup.Session ();
        load_settings ();
    }

    private void load_settings () {
        settings_file = File.new_for_path (
            Environment.get_user_config_dir () + "/muslim-assistant-pro/settings.conf");
        if (!settings_file.query_exists ()) return;
        var kc = new KeyFile ();
        try { kc.load_from_file (settings_file.get_path (), null); } catch { return; }
        method = kc.get_integer ("prayer", "method", 3);
        school = kc.get_integer ("prayer", "school", 0);
        manual_location = kc.get_boolean ("location", "manual", false);
        manual_lat = kc.get_double ("location", "lat", 21.4225);
        manual_lon = kc.get_double ("location", "lon", 39.8262);
        manual_name = kc.get_string ("location", "name") ?? "";
        weather_enabled = kc.get_boolean ("weather", "enabled", true);
        location_mode = kc.get_string ("location", "mode") ?? "auto";
        volume = kc.get_integer ("sound", "volume", 80);
        sound = kc.get_string ("sound", "name") ?? "bell";
        adhan = kc.get_boolean ("sound", "adhan", false);
        notify = kc.get_boolean ("sound", "notify", false);
    }

    private void save_settings () {
        if (settings_file == null) return;
        var kc = new KeyFile ();
        kc.set_integer ("prayer", "method", method);
        kc.set_integer ("prayer", "school", school);
        kc.set_boolean ("location", "manual", manual_location);
        kc.set_double ("location", "lat", manual_lat);
        kc.set_double ("location", "lon", manual_lon);
        kc.set_string ("location", "name", manual_name);
        kc.set_boolean ("weather", "enabled", weather_enabled);
        kc.set_string ("location", "mode", location_mode);
        kc.set_integer ("sound", "volume", volume);
        kc.set_string ("sound", "name", sound);
        kc.set_boolean ("sound", "adhan", adhan);
        kc.set_boolean ("sound", "notify", notify);
        try {
            kc.save_to_file (settings_file.get_path ());
        } catch (Error e) { warning ("settings save: %s", e.message); }
    }

    public void set_method (int id) { method = id; save_settings (); refresh (); }
    public void set_school (int s) { school = s; save_settings (); refresh (); }
    public void set_weather_enabled (bool on) { weather_enabled = on; save_settings (); refresh (); }
    public bool get_weather_enabled () { return weather_enabled; }
    public int get_method () { return method; }
    public int get_school () { return school; }

    public void set_location_mode (string m) { location_mode = m; save_settings (); refresh (); }
    public string get_location_mode () { return location_mode; }
    public void set_volume (int v) { volume = v; save_settings (); }
    public int get_volume () { return volume; }
    public void set_sound (string s2) { sound = s2; save_settings (); }
    public string get_sound () { return sound; }
    public void set_adhan (bool on) { adhan = on; save_settings (); }
    public bool get_adhan () { return adhan; }
    public void set_notify (bool on) { notify = on; save_settings (); }
    public bool get_notify () { return notify; }

    public void set_manual_location (double lat, double lon, string name) {
        manual_lat = lat; manual_lon = lon; manual_name = name;
        manual_location = true;
        location_mode = "manual";
        save_settings ();
        refresh ();
    }

    public void clear_manual_location () {
        manual_location = false;
        save_settings ();
        refresh ();
    }

    public bool has_manual_location () { return manual_location; }
    public double manual_lat_val () { return manual_lat; }
    public double manual_lon_val () { return manual_lon; }
    public string manual_name_val () { return manual_name; }

    public async void refresh () {
        try {
            payload = yield fetch_all ();
            last_error = "";
        } catch (Error e) {
            last_error = "Couldn't refresh — %s".printf (e.message);
        }
        payload_changed ();
    }

    private async Payload fetch_all () throws Error {
        // Location: manual settings (GSettings would go here) else IP geolocation
        double lat = 21.4225, lon = 39.8262;
        string loc_name = "Makkah";
        bool got_loc = false;
        // GPS via GeoClue when requested
        if (location_mode == "gps") {
            var g = yield gps_locate ();
            if (g != null) {
                lat = g.get_double_at (0); lon = g.get_double_at (1);
                loc_name = "GPS"; got_loc = true;
            }
        }
        // manual saved coords
        if (!got_loc && manual_location && location_mode != "ip" && location_mode != "gps") {
            lat = manual_lat; lon = manual_lon;
            loc_name = manual_name != "" ? manual_name : "Custom location";
            got_loc = true;
        }
        // IP fallback / explicit
        if (!got_loc || location_mode == "ip") {
            var ip = yield fetch_json ("https://ipwho.is/");
            if (ip != null) {
            var ok = gm(ip,"success");
            if (ok != null && ok.get_boolean () &&
                gm(ip,"latitude") != null && gm(ip,"longitude") != null) {
                lat = gm(ip,"latitude").get_double ();
                lon = gm(ip,"longitude").get_double ();
                var city = gm(ip,"city"); var country = gm(ip,"country");
                loc_name = "%s, %s".printf (
                    city != null ? city.get_string () : "Detected",
                    country != null ? country.get_string () : "");
            }
            }
        }

        var today = new DateTime.now_local ().format ("%d-%m-%Y");
        var url = "https://api.aladhan.com/v1/timings/%s?latitude=%f&longitude=%f&method=%d&school=%d"
            .printf (today, lat, lon, method, school);
        var tj = yield fetch_json (url);
        if (tj == null || gm(tj,"data") == null)
            throw new FileError.FAILED ("bad prayer response");
        var data = gm(tj,"data");
        var timings = gm(data,"timings");
        if (timings == null) throw new FileError.FAILED ("no timings");

        // timezone from meta
        string tz = "";
        if (gm(data,"meta") != null && gm(gm(data,"meta"),"timezone") != null)
            tz = gm(gm(data,"meta"),"timezone").get_string ();

        string[] keys = { "Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha" };
        var now = new DateTime.now_local ();
        var items = new Gee.ArrayList<PrayerRow> ();
        // store instants as epoch for status calc
        var instants = new int64[keys.length];
        var times = new string[keys.length];
        int n = 0;
        foreach (var k in keys) {
            var member = gm (timings, k);
            if (member == null) continue;
            var raw = member.get_string ();
            var hm = raw.split (" ")[0];
            var parts = hm.split (":");
            if (parts.length < 2) continue;
            int h = int.parse (parts[0]);
            int m = int.parse (parts[1]);
            // today's date in that tz — approximation: use local tz (GLib has no tz math); offset via TZ env not available per-call
            var dt = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), h, m, 0.0);
            instants[n] = dt.to_unix ();
            times[n] = hm;
            items.add (new PrayerRow () { key = k, time = hm, status = "past", rel = "" });
            n++;
        }
        if (n == 0) throw new FileError.FAILED ("empty timings");

        // statuses
        int64 now_s = now.to_unix ();
        int next_idx = -1;
        for (int i = 0; i < n; i++) if (instants[i] > now_s) { next_idx = i; break; }
        bool tomorrow = next_idx < 0;
        for (int i = 0; i < n; i++) {
            var row = items.get (i);
            int64 diff = instants[i] - now_s + (tomorrow && i == 0 ? 86400 : 0);
            if (next_idx >= 0 && i == next_idx) { row.status = "next"; row.rel = rel_text (diff); }
            else if (next_idx >= 0 && i == next_idx - 1) { row.status = "active"; row.rel = "Now"; }
            else if (tomorrow && i == 0) { row.status = "next"; row.rel = rel_text (diff); }
            else { row.status = diff > 0 ? "upcoming" : "past"; row.rel = rel_text (diff); }
        }
        int ni = next_idx >= 0 ? next_idx : 0;
        int64 ndiff = instants[ni] - now_s + (tomorrow && ni == 0 ? 86400 : 0);

        // hijri
        var h = gm(data,"date") != null ? gm(gm(data,"date"),"hijri") : null;
        int hd = 1; int64 hm_num = 1; int hy = 1447;
        string hmonth = "";
        if (h != null) {
            if (gm(h,"day") != null) hd = int.parse (gm(h,"day").get_string ());
            if (gm(h,"year") != null) hy = int.parse (gm(h,"year").get_string ());
            if (gm(h,"month") != null) {
                var mo = gm(h,"month");
                if (gm(mo,"number") != null) hm_num = gm(mo,"number").get_int ();
                if (gm(mo,"en") != null) hmonth = gm(mo,"en").get_string ();
            }
        }

        // weather
        bool wx_on = weather_enabled; string wx_label = ""; double wx_temp = 0;
        var wj = wx_on ? yield fetch_json (
            "https://api.open-meteo.com/v1/forecast?latitude=%f&longitude=%f&current=temperature_2m,weather_code&temperature_unit=celsius&timezone=auto"
            .printf (lat, lon)) : null;
        if (wj != null && gm(wj,"current") != null) {
            var cur = gm(wj,"current");
            wx_temp = gm(cur,"temperature_2m") != null ? gm(cur,"temperature_2m").get_double () : 0;
            int64 code = gm(cur,"weather_code") != null ? gm(cur,"weather_code").get_int () : 0;
            wx_label = wx_label_for (code);
        }

        var p = new Payload ();
        p.location_name = loc_name;
        p.method = method_name (method);
        p.hijri_day = hd; p.hijri_month = hmonth; p.hijri_year = hy;
        p.prayers = items;
        var nirow = items.get (ni);
        p.next_key = nirow.key;
        p.next_time = nirow.time;
        p.next_seconds_left = ndiff;
        p.weather_enabled = wx_on;
        p.weather_label = wx_label;
        p.weather_temp = wx_temp;
        p.updated_at = (int64) now.to_unix () * 1000;
        return p;
    }


    private static Json.Node? gm (Json.Node? n, string name) {
        if (n == null) return null;
        var o = n.get_object ();
        return o == null ? null : o.get_member (name);
    }

    private async Json.Node? fetch_json (string url) throws Error {
        var msg = new Soup.Message ("GET", url);
        try {
            var bytes = yield session.send_and_read_async (msg, GLib.Priority.DEFAULT, null);
            if (bytes == null) return null;
            var parser = new Json.Parser ();
            parser.load_from_data ((string) bytes.get_data (), -1);
            return parser.get_root ();
        } catch (Error e) {
            return null;
        }
    }

    private static string rel_text (int64 diff_s) {
        int64 a = diff_s < 0 ? -diff_s : diff_s;
        int64 m = a / 60, h = m / 60;
        if (diff_s >= 0)
            return h > 0 ? "in %ldh %ldm".printf ((long) h, (long) (m % 60)) : "in %ldm".printf ((long) (m % 60 > 1 ? m % 60 : 1));
        return h > 0 ? "%ldh %ldm ago".printf ((long) h, (long) (m % 60)) : "%ldm ago".printf ((long) (m % 60 > 1 ? m % 60 : 1));
    }

    private static string wx_label_for (int64 code) {
        if (code == 0) return "Clear";
        if (code == 1) return "Mainly clear";
        if (code == 2) return "Partly cloudy";
        if (code == 3) return "Overcast";
        if (code >= 45 && code <= 48) return "Fog";
        if ((code >= 51 && code <= 57) || (code >= 80 && code <= 82)) return "Rain";
        if ((code >= 61 && code <= 67) || (code >= 95 && code <= 99)) return "Storm";
        if ((code >= 71 && code <= 77) || code == 85 || code == 86) return "Snow";
        return "—";
    }

    private static string method_name (int id) {
        switch (id) {
        case 0: return "Shia Ithna-Ashari"; case 1: return "Univ. Islamic Sciences Karachi";
        case 2: return "ISNA"; case 3: return "Muslim World League"; case 4: return "Umm al-Qura";
        case 5: return "Egypt"; case 7: return "Univ. Tehran"; case 8: return "Gulf Region";
        case 9: return "Kuwait"; case 10: return "Qatar"; case 11: return "Singapore";
        case 12: return "France"; case 13: return "Turkey"; case 14: return "Russia";
        case 16: return "Dubai"; case 17: return "JAKIM"; case 18: return "Tunisia";
        case 19: return "Algeria"; default: return "Custom";
        }
    }
    /* ── Adhan test sound ── */
    public void play_test_sound () {
        try {
            var p = new GLib.Process ({ flags: GLib.ProcessFlags.STDOUT_PIPE });
            if (sound == "chime" || sound == "bong")
                p.command ("paplay", "/usr/share/sounds/freedesktop/stereo/bell.oga");
            else
                p.command ("paplay", "/usr/share/sounds/freedesktop/stereo/complete.oga");
            p.init ();
        } catch (Error e) { quran_status ("No sound player found"); }
    }

    /* ── Quran player ── */
    public async void load_quran_meta () {
        var sj = yield fetch_json ("https://api.alquran.cloud/v1/surah");
        var ej = yield fetch_json ("https://api.alquran.cloud/v1/edition?format=audio&type=recitation");
        var names = new Gee.ArrayList<string> ();
        var recs = new Gee.ArrayList<string> ();
        quran_surah_nums.clear (); quran_reciter_ids.clear ();
        if (sj != null && gm(sj,"data") != null) {
            var arr = gm(sj,"data").get_array ();
            if (arr != null)
                for (int i = 0; i < arr.get_n_elements (); i++) {
                    var el = arr.get_object (i);
                    if (el == null) continue;
                    var num = gm(el,"number") != null ? gm(el,"number").get_int () : 0;
                    var en = gm(el,"englishName") != null ? gm(el,"englishName").get_string () : "";
                    var ar = gm(el,"name") != null ? gm(el,"name").get_string () : "";
                    names.add ("%d. %s — %s".printf ((int) num, en, ar));
                    quran_surah_nums.add ((int) num);
                }
        }
        if (ej != null && gm(ej,"data") != null) {
            var arr = gm(ej,"data").get_array ();
            if (arr != null)
                for (int i = 0; i < arr.get_n_elements () && i < 60; i++) {
                    var el = arr.get_object (i);
                    if (el == null) continue;
                    var id = gm(el,"identifier") != null ? gm(el,"identifier").get_int () : 0;
                    var en = gm(el,"englishName") != null ? gm(el,"englishName").get_string () : "";
                    recs.add ("%s (%d)".printf (en, (int) id));
                    quran_reciter_ids.add ((int) id);
                }
        }
        quran_ready (names, recs);
    }

    public void quran_play_surah (int surah_idx, int reciter_idx) {
        if (surah_idx < 0 || surah_idx >= quran_surah_nums.size || reciter_idx < 0 || reciter_idx >= quran_reciter_ids.size) return;
        int num = quran_surah_nums[surah_idx];
        int rid = quran_reciter_ids[reciter_idx];
        var url = "https://cdn.islamic.network/quran/audio-surah/%d/%d.mp3".printf (rid, num);
        quran_status ("Loading surah %d…".printf (num));
        play_url (url, null, surah_idx, 1);
    }

    public void quran_play_ayah (int surah_idx, int ayah_num) {
        if (surah_idx < 0 || surah_idx >= quran_surah_nums.size) return;
        var rid = quran_reciter_ids.size > 0 ? quran_reciter_ids[0] : 1;
        int num = quran_surah_nums[surah_idx];
        var url = "https://cdn.islamic.network/quran/audio/%d/%03d.mp3".printf (rid, ayah_num);
        quran_status ("Playing ayah %d…".printf (ayah_num));
        play_url (url, null, surah_idx, ayah_num);
    }

    private void play_url (string url, string? label, int surah_idx, int ayah) {
        quran_stop ();
        quran_download_and_play (url);
    }

    private GLib.Process? quran_proc;
    private string? quran_tmp;

    private async void quran_download_and_play (string url) {
        try {
            quran_tmp = "/tmp/map-quran-%d.mp3".printf ((int) GLib.Random.int_range (0, 999999));
            var f = File.new_for_path (quran_tmp);
            var out = yield f.replace_contents_async (null, GLib.FileCreateFlags.REPLACE_DESTINATION,
                null, GLib.FileOutputStreamCreateFlags.NONE, null);
            var msg = new Soup.Message ("GET", url);
            var bytes = yield session.send_and_read_async (msg, GLib.Priority.DEFAULT, null);
            if (bytes == null) throw new FileError.FAILED ("download failed");
            bytes.get_data ().save_to_stream (out);
            yield out.close_async ();
            // play via mpv (preferred) or paplay fallback
            try {
                quran_proc = new GLib.Process ({ flags: GLib.ProcessFlags.STDOUT_PIPE | GLib.ProcessFlags.STDERR_PIPE });
                quran_proc.command ("mpv", "--really-quiet", "--no-video", quran_tmp);
                quran_proc.init ();
            } catch (Error e1) {
                try {
                    quran_proc = new GLib.Process ({ flags: GLib.ProcessFlags.STDOUT_PIPE });
                    quran_proc.command ("paplay", quran_tmp);
                    quran_proc.init ();
                } catch (Error e2) { quran_status ("No audio player (install mpv or pulseaudio-utils)"); }
            }
            quran_status ("▶ Playing — tap Stop to end");
        } catch (Error e) { quran_status ("Playback error: %s".printf (e.message)); }
    }

    public void quran_stop () {
        try { if (quran_proc != null) { quran_proc.force_exit (); quran_proc = null; } } catch (Error e) { }
        if (quran_tmp != null) { try { FileUtils.unlink (quran_tmp); } catch (Error e) { } quran_tmp = null; }
        quran_status ("Stopped");
    }

    /* ── GeoClue GPS ── */
    private async Gee.ArrayList<double>? gps_locate () {
        try {
            var loc = new Geoclue.Simple ();
            loc.start ();
            loc.locate ();          // async blocking-ish; uses GeoClue DBus
            var l = loc.get_location ();
            var out = new Gee.ArrayList<double> ();
            out.add (l.get_latitude ()); out.add (l.get_longitude ());
            loc.stop ();
            return out;
        } catch (Error e) { return null; }
    }

    /* ── City search via Open-Meteo geocoding ── */
    public async Gee.ArrayList<string[]>? geocode (string query) {
        var url = "https://geocoding-api.open-meteo.com/v1/search?name=%s&count=6&language=en&format=json"
            .printf (Uri.escape_string (query));
        var j = yield fetch_json (url);
        if (j == null || gm(j,"results") == null) return null;
        var results = gm(j,"results");
        var arr = results.get_array ();
        if (arr == null) return null;
        var out = new Gee.ArrayList<string[]> ();
        var n = arr.get_n_elements ();
        for (int i = 0; i < n; i++) {
            var el = arr.get_object (i);
            if (el == null) continue;
            var name = el.get_member ("name") != null ? el.get_member ("name").get_string () : "";
            var ctry = el.get_member ("country") != null ? el.get_member ("country").get_string () : "";
            var a1 = el.get_member ("admin1") != null ? el.get_member ("admin1").get_string () : "";
            var lat = el.get_member ("latitude") != null ? el.get_member ("latitude").get_double () : 0;
            var lon = el.get_member ("longitude") != null ? el.get_member ("longitude").get_double () : 0;
            var label = "%s, %s%s".printf (name, a1 != "" ? a1 + ", " : "", ctry);
            out.add (new string[] { label, lat.to_string (), lon.to_string (), name });
        }
        return out;
    }
}