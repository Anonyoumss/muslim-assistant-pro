/* PrayerEngine — keyless API layer for the GTK app.
 * Contract: docs/API.md. Uses libsoup-3.0 + json-glib. */

public class PrayerRow : Object {
    public string key { get; construct; }
    public string time { get; construct; }
    public string status { get; construct; }
    public string rel { get; construct; }
}

public class Payload : Object {
    public string location_name { get; set; default = ""; }
    public string method { get; set; default = ""; }
    public int hijri_day { get; set; default = 1; }
    public string hijri_month { get; set; default = ""; }
    public int hijri_year { get; set; default = 1447; }
    public PrayerRow[] prayers { get; set; default = {}; }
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
    public Payload? payload { get; private set; }
    public string last_error { get; private set; default = ""; }

    private Soup.Session session;
    private int method = 3;
    private int school = 0;

    public PrayerEngine () {
        session = new Soup.Session ();
    }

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
        var ip = yield fetch_json ("https://ipwho.is/");
        if (ip != null) {
            var ok = ip.get_member ("success");
            if (ok != null && ok.get_boolean () &&
                ip.get_member ("latitude") != null && ip.get_member ("longitude") != null) {
                lat = ip.get_member ("latitude").get_double ();
                lon = ip.get_member ("longitude").get_double ();
                var city = ip.get_member ("city"); var country = ip.get_member ("country");
                loc_name = "%s, %s".printf (
                    city != null ? city.get_string () : "Detected",
                    country != null ? country.get_string () : "");
            }
        }

        var today = new DateTime ().format ("%d-%m-%Y");
        var url = "https://api.aladhan.com/v1/timings/%s?latitude=%f&longitude=%f&method=%d&school=%d"
            .printf (today, lat, lon, method, school);
        var tj = yield fetch_json (url);
        if (tj == null || tj.get_member ("data") == null)
            throw new FileError.FAILED ("bad prayer response");
        var data = tj.get_member ("data");
        var timings = data.get_member ("timings");
        if (timings == null) throw new FileError.FAILED ("no timings");

        // timezone from meta
        string tz = "";
        if (data.get_member ("meta") != null && data.get_member ("meta").get_member ("timezone") != null)
            tz = data.get_member ("meta").get_member ("timezone").get_string ();

        string[] keys = { "Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha" };
        var now = new DateTime ();
        var items = new Gee.ArrayList<PrayerRow> ();
        // store instants as epoch for status calc
        var instants = new int64[keys.length];
        var times = new string[keys.length];
        int n = 0;
        foreach (var k in keys) {
            var member = timings.get_member (k);
            if (member == null) continue;
            var raw = member.get_string ();
            var hm = raw.split (" ")[0];
            var parts = hm.split (":");
            if (parts.length < 2) continue;
            int h = int.parse (parts[0]);
            int m = int.parse (parts[1]);
            // today's date in that tz — approximation: use local tz (GLib has no tz math); offset via TZ env not available per-call
            var dt = new DateTime (now.get_year (), now.get_month (), now.get_day_of_month (), h, m, 0);
            instants[n] = dt.to_unix ();
            times[n] = hm;
            items.add (new PrayerRow (key: k, time: hm, status: "past", rel: ""));
            n++;
        }
        if (n == 0) throw new FileError.FAILED ("empty timings");

        // statuses
        long now_s = now.to_unix ();
        int next_idx = -1;
        for (int i = 0; i < n; i++) if (instants[i] > now_s) { next_idx = i; break; }
        bool tomorrow = next_idx < 0;
        for (int i = 0; i < n; i++) {
            var row = items.get (i);
            long diff = instants[i] - now_s + (tomorrow && i == 0 ? 86400 : 0);
            if (next_idx >= 0 && i == next_idx) { row.status = "next"; row.rel = rel_text (diff); }
            else if (next_idx >= 0 && i == next_idx - 1) { row.status = "active"; row.rel = "Now"; }
            else if (tomorrow && i == 0) { row.status = "next"; row.rel = rel_text (diff); }
            else { row.status = diff > 0 ? "upcoming" : "past"; row.rel = rel_text (diff); }
        }
        int ni = next_idx >= 0 ? next_idx : 0;
        long ndiff = instants[ni] - now_s + (tomorrow && ni == 0 ? 86400 : 0);

        // hijri
        var h = data.get_member ("date") != null ? data.get_member ("date").get_member ("hijri") : null;
        int hd = 1, hm_num = 1, hy = 1447;
        string hmonth = "";
        if (h != null) {
            if (h.get_member ("day") != null) hd = int.parse (h.get_member ("day").get_string ());
            if (h.get_member ("year") != null) hy = int.parse (h.get_member ("year").get_string ());
            if (h.get_member ("month") != null) {
                var mo = h.get_member ("month");
                if (mo.get_member ("number") != null) hm_num = mo.get_member ("number").get_int ();
                if (mo.get_member ("en") != null) hmonth = mo.get_member ("en").get_string ();
            }
        }

        // weather
        bool wx_on = true; string wx_label = ""; double wx_temp = 0;
        var wj = yield fetch_json (
            "https://api.open-meteo.com/v1/forecast?latitude=%f&longitude=%f&current=temperature_2m,weather_code&temperature_unit=celsius&timezone=auto"
            .printf (lat, lon));
        if (wj != null && wj.get_member ("current") != null) {
            var cur = wj.get_member ("current");
            wx_temp = cur.get_member ("temperature_2m") != null ? cur.get_member ("temperature_2m").get_double () : 0;
            int code = cur.get_member ("weather_code") != null ? cur.get_member ("weather_code").get_int () : 0;
            wx_label = wx_label_for (code);
        }

        var p = new Payload ();
        p.location_name = loc_name;
        p.method = method_name (method);
        p.hijri_day = hd; p.hijri_month = hmonth; p.hijri_year = hy;
        var parr = new PrayerRow[items.size];
        items.read_array (parr);
        p.prayers = parr;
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

    private static string rel_text (long diff_s) {
        long a = diff_s < 0 ? -diff_s : diff_s;
        long m = a / 60, h = m / 60;
        if (diff_s >= 0)
            return h > 0 ? "in %ldh %ldm".printf (h, m % 60) : "in %ldm".printf ((m % 60 > 1 ? m % 60 : 1));
        return h > 0 ? "%ldh %ldm ago".printf (h, m % 60) : "%ldm ago".printf ((m % 60 > 1 ? m % 60 : 1));
    }

    private static string wx_label_for (int code) {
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
}
