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

        var today = new DateTime (new TimeZone (TimeZone.LOCAL)).format ("%d-%m-%Y");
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
        var now = new DateTime (new TimeZone (TimeZone.LOCAL));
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
            var dt = new DateTime (new TimeZone (TimeZone.LOCAL), now.get_year (), now.get_month (), now.get_day_of_month (), h, m, 0.0);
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
        var h = gm(data,"date") != null ? gm(gm(data,"date"),"hijri") : null;
        int hd = 1, hm_num = 1, hy = 1447;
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
        bool wx_on = true; string wx_label = ""; double wx_temp = 0;
        var wj = yield fetch_json (
            "https://api.open-meteo.com/v1/forecast?latitude=%f&longitude=%f&current=temperature_2m,weather_code&temperature_unit=celsius&timezone=auto"
            .printf (lat, lon));
        if (wj != null && gm(wj,"current") != null) {
            var cur = gm(wj,"current");
            wx_temp = gm(cur,"temperature_2m") != null ? gm(cur,"temperature_2m").get_double () : 0;
            int code = gm(cur,"weather_code") != null ? gm(cur,"weather_code").get_int () : 0;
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
