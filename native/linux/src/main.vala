/* Muslim Assistant Pro — GTK4 + libadwaita frontend.
 * Logic lives in prayer_engine.vala; this file is pure UI. */

using Gtk;
using Adw;
using GLib;

public class MainWindow : Adw.ApplicationWindow {
    private PrayerEngine engine;
    private Gtk.Label day_label;
    private Gtk.Label hijri_label;
    private Gtk.Label next_name;
    private Gtk.Label next_time;
    private Gtk.Label countdown;
    private Gtk.Label weather_label;
    private Gtk.Label location_label;
    private Gtk.Label method_label;
    private Gtk.Box rows_box;
    private Gtk.Label status_label;
    private Gtk.Stack stack;
    private uint tick_id;

    public MainWindow (PrayerEngine e) {
        engine = e;
        title = "Muslim Assistant Pro";
        set_default_size (430, 760);

        var header = new Adw.HeaderBar ();
        var refresh_btn = new Gtk.Button ();
        refresh_btn.icon_name = "view-refresh-symbolic";
        refresh_btn.add_css_class ("flat");
        refresh_btn.clicked.connect (() => engine.refresh ());
        header.pack_end (refresh_btn);

        var menu_btn = new Gtk.MenuButton ();
        var pop = new Gtk.Popover ();
        var pop_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
        pop_box.set_margin_top (8); pop_box.set_margin_bottom (8);
        pop_box.set_margin_start (8); pop_box.set_margin_end (8);
        var b_refresh = new Gtk.Button ();
        b_refresh.label = "↻ Refresh now";
        b_refresh.set_halign (Gtk.Align.FILL);
        b_refresh.clicked.connect (() => { pop.hide (); engine.refresh (); });
        var b_settings = new Gtk.Button ();
        b_settings.label = "⚙ Settings";
        b_settings.set_halign (Gtk.Align.FILL);
        b_settings.clicked.connect (() => { pop.hide (); stack.set_visible_child_name ("settings"); });
        pop_box.append (b_refresh); pop_box.append (b_settings);
        pop.set_child (pop_box);
        menu_btn.set_popover (pop);
        header.pack_end (menu_btn);
        set_titlebar (header);

        stack = new Gtk.Stack ();
        var scroll = new Gtk.ScrolledWindow ();
        var outer = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
        outer.set_margin_start (14); outer.set_margin_end (14);
        outer.set_margin_top (10); outer.set_margin_bottom (24);
        scroll.set_child (outer);

        // header
        var top = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
        var dates = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
        day_label = new Gtk.Label (""); day_label.set_xalign (0); day_label.add_css_class ("title-2");
        hijri_label = new Gtk.Label (""); hijri_label.set_xalign (0); hijri_label.add_css_class ("dim-label");
        dates.append (day_label); dates.append (hijri_label);
        top.append (dates);
        weather_label = new Gtk.Label ("🌡"); weather_label.add_css_class ("dim-label");
        location_label = new Gtk.Label ("◎"); location_label.add_css_class ("dim-label");
        top.append (weather_label); top.append (location_label);
        outer.append (top);

        status_label = new Gtk.Label (""); status_label.set_xalign (0);
        status_label.add_css_class ("warning"); status_label.set_visible (false);
        outer.append (status_label);

        // hero card
        var hero = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
        hero.add_css_class ("card"); hero.add_css_class ("suggested-action");
        hero.set_margin_top (4);
        var hero_top = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
        var chip = new Gtk.Label ("NEXT PRAYER"); chip.add_css_class ("caption"); chip.add_css_class ("bold");
        countdown = new Gtk.Label ("--:--:--"); countdown.add_css_class ("caption");
        countdown.set_halign (Gtk.Align.END);
        hero_top.append (chip); hero_top.append (countdown);
        hero.append (hero_top);
        var hero_main = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
        next_name = new Gtk.Label ("—"); next_name.add_css_class ("display-1");
        next_time = new Gtk.Label ("--:--"); next_time.add_css_class ("title-1");
        next_time.set_halign (Gtk.Align.END);
        hero_main.append (next_name); hero_main.append (next_time);
        hero.append (hero_main);
        outer.append (hero);

        rows_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
        outer.append (rows_box);

        var foot = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
        method_label = new Gtk.Label (""); method_label.add_css_class ("dim-label");
        method_label.set_xalign (0); method_label.set_hexpand (true);
        foot.append (method_label);
        outer.append (foot);

        stack.add_named (scroll, "main");
        stack.add_named (build_settings_page (), "settings");
        set_content (stack);

        engine.payload_changed.connect (on_payload_changed);
        engine.refresh ();
        tick_id = Timeout.add_seconds (1, on_tick);
    }

    ~MainWindow () {
        if (tick_id != 0) Source.remove (tick_id);
    }

    private void on_payload_changed () { render (); }

    private bool on_tick () {
        update_countdown ();
        return true;
    }

    private void render () {
        var p = engine.payload;
        if (p == null) {
            status_label.set_text (engine.last_error != "" ? engine.last_error : "Loading…");
            status_label.set_visible (true);
            return;
        }
        status_label.set_visible (false);
        day_label.set_text (new DateTime.now_local ().format ("%A, %e %B %Y"));
        hijri_label.set_text ("%d %s %d AH".printf (p.hijri_day, p.hijri_month, p.hijri_year));
        location_label.set_text ("◎ " + p.location_name);
        weather_label.set_text (p.weather_enabled
            ? "%s %.0f°%s".printf (p.weather_label, p.weather_temp, p.weather_unit == "fahrenheit" ? "F" : "C")
            : "");
        method_label.set_text (p.method);

        Widget child;
        while ((child = rows_box.get_first_child ()) != null)
            rows_box.remove (child);
        foreach (var pr in p.prayers) {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            row.add_css_class ("card");
            var name = new Gtk.Label (pr.key); name.set_xalign (0);
            name.set_width_chars (8); name.set_hexpand (false);
            var rel = new Gtk.Label (pr.rel); rel.set_xalign (0); rel.set_hexpand (true);
            rel.add_css_class ("dim-label");
            var time = new Gtk.Label (pr.time); time.set_xalign (1); time.set_width_chars (6);
            row.append (name); row.append (rel); row.append (time);
            rows_box.append (row);
        }
        update_countdown ();
    }

    private void update_countdown () {
        var p = engine.payload;
        if (p == null) return;
        int64 now_s = (int64) new DateTime.now_local ().to_unix ();
        int64 elapsed = now_s - p.updated_at / 1000;
        int64 left = p.next_seconds_left - elapsed;
        if (left < 0) left = 0;
        int64 h = left / 3600, m = (left % 3600) / 60, s = left % 60;
        countdown.set_text ("%02ld:%02ld:%02ld".printf ((long) h, (long) m, (long) s));
        next_name.set_text (p.next_key);
        next_time.set_text (p.next_time);
    }

    private Gtk.Widget build_settings_page () {
        var page = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
        page.set_margin_start (16); page.set_margin_end (16); page.set_margin_top (16);
        page.set_spacing (12);

        var back = new Gtk.Button ();
        back.label = "‹ Back";
        back.add_css_class ("flat");
        back.clicked.connect (() => stack.set_visible_child_name ("main"));
        page.append (back);

        var title = new Gtk.Label ("Settings"); title.add_css_class ("title-1"); title.set_xalign (0);
        page.append (title);

        var scroll = new Gtk.ScrolledWindow ();
        scroll.set_vexpand (true);
        scroll.set_policy (Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC);
        var form = new Gtk.Box (Gtk.Orientation.VERTICAL, 14);
        form.set_margin_bottom (24);

        // ── Calculation method ──
        form.append (section_label ("PRAYER CALCULATION"));
        var method_store = new Gtk.StringList ();
        foreach (var n in PrayerEngine.method_names) method_store.append (n);
        var method_dd = new Gtk.DropDown ();
        method_dd.set_model (method_store);
        // select current method
        for (int i = 0; i < PrayerEngine.method_ids.length; i++)
            if (PrayerEngine.method_ids[i] == engine.get_method ()) { method_dd.set_selected (i); break; }
        method_dd.notify["selected"].connect (() => {
            int sel = method_dd.get_selected ();
            if (sel >= 0) engine.set_method (PrayerEngine.method_ids[sel]);
        });
        form.append (field_row ("Method", method_dd));

        var school_store = new Gtk.StringList ();
        school_store.append ("Standard (Shafi, Maliki, Hanbali)");
        school_store.append ("Hanafi");
        var school_dd = new Gtk.DropDown ();
        school_dd.set_model (school_store);
        school_dd.set_selected (engine.get_school ());
        school_dd.notify["selected"].connect (() => {
            int sel = school_dd.get_selected ();
            if (sel >= 0) engine.set_school (sel);
        });
        form.append (field_row ("Asr calculation", school_dd));

        // ── Location ──
        form.append (section_label ("LOCATION"));
        var loc_status = new Gtk.Label ("");
        loc_status.set_xalign (0); loc_status.add_css_class ("dim-label");
        loc_status.set_wrap (true);
        if (engine.has_manual_location ())
            loc_status.set_text ("Using custom location: " + engine.manual_name_val ());
        else
            loc_status.set_text ("Auto-detected by IP. Enter coordinates to override.");
        form.append (loc_status);

        var lat_e = new Gtk.Entry (); lat_e.placeholder_text = "Latitude (e.g. 21.4225)";
        var lon_e = new Gtk.Entry (); lon_e.placeholder_text = "Longitude (e.g. 39.8262)";
        var name_e = new Gtk.Entry (); name_e.placeholder_text = "Location name (optional)";
        if (engine.has_manual_location ()) {
            lat_e.set_text (engine.manual_lat_val ().to_string ());
            lon_e.set_text (engine.manual_lon_val ().to_string ());
            name_e.set_text (engine.manual_name_val ());
        }
        form.append (field_row ("Latitude", lat_e));
        form.append (field_row ("Longitude", lon_e));
        form.append (field_row ("Name", name_e));

        var loc_btns = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
        var apply_loc = new Gtk.Button (); apply_loc.label = "Apply location";
        apply_loc.add_css_class ("suggested-action");
        apply_loc.clicked.connect (() => {
            double la = 0, lo = 0;
            try { la = double.parse (lat_e.get_text ()); lo = double.parse (lon_e.get_text ()); }
            catch { loc_status.set_text ("Invalid coordinates"); return; }
            engine.set_manual_location (la, lo, name_e.get_text ());
            loc_status.set_text ("Using custom location: " + name_e.get_text ());
        });
        var auto_loc = new Gtk.Button (); auto_loc.label = "Use auto-detect";
        auto_loc.clicked.connect (() => {
            engine.clear_manual_location ();
            lat_e.set_text (""); lon_e.set_text (""); name_e.set_text ("");
            loc_status.set_text ("Auto-detected by IP.");
        });
        loc_btns.append (apply_loc); loc_btns.append (auto_loc);
        form.append (loc_btns);

        // ── Weather ──
        form.append (section_label ("WEATHER"));
        var wx_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
        var wx_lbl = new Gtk.Label ("Show weather"); wx_lbl.set_xalign (0); wx_lbl.set_hexpand (true);
        var wx_sw = new Gtk.Switch ();
        wx_sw.set_active (engine.get_weather_enabled ());
        wx_sw.notify["active"].connect (() => engine.set_weather_enabled (wx_sw.active));
        wx_row.append (wx_lbl); wx_row.append (wx_sw);
        form.append (wx_row);

        scroll.set_child (form);
        page.append (scroll);
        return page;
    }

    private Gtk.Label section_label (string text) {
        var l = new Gtk.Label (text);
        l.add_css_class ("caption");
        l.add_css_class ("bold");
        l.set_xalign (0);
        return l;
    }

    private Gtk.Widget field_row (string label_text, Gtk.Widget control) {
        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
        var lbl = new Gtk.Label (label_text);
        lbl.set_xalign (0); lbl.set_width_chars (16);
        control.set_hexpand (true);
        row.append (lbl); row.append (control);
        return row;
    }
}

public class MuslimAssistantApp : Adw.Application {
    public MuslimAssistantApp () {
        Object (application_id: "pro.muslimassistant.app",
                flags: ApplicationFlags.FLAGS_NONE);
    }

    protected override void activate () {
        var engine = new PrayerEngine ();
        var window = new MainWindow (engine);
        window.present ();
    }
}

int main (string[] args) {
    return new MuslimAssistantApp ().run (args);
}
