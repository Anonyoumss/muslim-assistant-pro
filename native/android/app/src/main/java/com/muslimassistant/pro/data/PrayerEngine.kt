package com.muslimassistant.pro.data

import android.content.Context
import android.location.LocationManager
import androidx.core.content.ContextCompat
import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlinx.coroutines.flow.first
import kotlinx.serialization.json.Json

/** Resolves location, fetches prayer times + weather, builds the widget payload. */
class PrayerEngine(private val settingsRepo: SettingsRepository, private val context: android.content.Context) {

    data class ResolvedLocation(val lat: Double, val lon: Double, val name: String, val tz: String = "")

    private val json = Json { ignoreUnknownKeys = true }

    suspend fun currentSettings() = settingsRepo.settings.first()

    suspend fun resolveLocation(s: Settings): ResolvedLocation {
        if (s.locationMode == "manual" && s.lat.isNotEmpty() && s.lon.isNotEmpty()) {
            return ResolvedLocation(s.lat.toDouble(), s.lon.toDouble(), s.locationName.ifEmpty { "Custom" }, s.tz)
        }
        // GPS first (only if permission already granted — no prompt from background)
        if (s.locationMode != "ip") {
            val gps = tryGps()
            if (gps != null) {
                val name = Api.reverseGeocode(gps.first, gps.second) ?: "My Location"
                return ResolvedLocation(gps.first, gps.second, name)
            }
        }
        if (s.locationMode == "gps") {
            // strict GPS mode: still fall back to IP rather than fail
        }
        val ip = Api.ipLocate()
        if (ip != null) {
            val name = Api.reverseGeocode(ip.first, ip.second) ?: "My Location"
            return ResolvedLocation(ip.first, ip.second, name)
        }
        return ResolvedLocation(21.4225, 39.8262, "Makkah", "Asia/Riyadh")
    }

    private fun tryGps(): Pair<Double, Double>? {
        return try {
            val fine = ContextCompat.checkSelfPermission(context, android.Manifest.permission.ACCESS_FINE_LOCATION)
            val coarse = ContextCompat.checkSelfPermission(context, android.Manifest.permission.ACCESS_COARSE_LOCATION)
            if (fine != android.content.pm.PackageManager.PERMISSION_GRANTED &&
                coarse != android.content.pm.PackageManager.PERMISSION_GRANTED) return null
            val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
            for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)) {
                val loc = try { lm.getLastKnownLocation(p) } catch (e: Exception) { null } ?: continue
                return loc.latitude to loc.longitude
            }
            null
        } catch (e: Exception) { null }
    }

    /** Fetch + build payload. Returns null on total failure (offline). */
    suspend fun refresh(): WidgetPayload? {
        val s = currentSettings()
        val loc = resolveLocation(s)
        val resp = Api.timings(loc.lat, loc.lon, s.method, s.school, s.hlam) ?: return loadCached()
        val data = resp.data ?: return loadCached()
        val tzId = runCatching { ZoneId.of(s.tz.ifEmpty { data.meta?.timezone?.ifEmpty { null } ?: ZoneId.systemDefault().id }) }
            .getOrDefault(ZoneId.systemDefault())
        val today = ZonedDateTime.now(tzId).toLocalDate()

        // prayer instants
        val prayers = mutableListOf<Pair<String, ZonedDateTime?>>()
        val keys = listOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha")
        for (k in keys) {
            val raw = data.timings[k]?.let { Regex("""(\d{1,2}:\d{2})""").find(it)?.value } ?: continue
            var (h, m) = raw.split(":").map { it.toInt() }
            var off = s.offsets[k.lowercase()] ?: 0
            if (s.dstMode == "plus") off += 60 else if (s.dstMode == "minus" || s.dstMode == "off") off -= 60
            if (k == "Isha" && s.ramadan && (data.date?.hijri?.month?.number ?: 0) == 9) off += 30
            val tot = ((h * 60 + m + off) % 1440 + 1440) % 1440
            h = tot / 60; m = tot % 60
            prayers += k to ZonedDateTime.of(today, LocalTime.of(h, m), tzId)
        }
        if (prayers.isEmpty()) return loadCached()

        val now = Instant.now()
        val items = prayers.map { (k, zdt) ->
            val diff = zdt!!.toInstant().toEpochMilli() - now.toEpochMilli()
            Triple(k, zdt, diff)
        }
        val nextIdx = items.indexOfFirst { it.third > 0 }

        // Build statuses; if all passed, next = tomorrow Fajr
        val tomorrowFajr = if (nextIdx == -1) {
            val f = prayers.first { it.first == "Fajr" }
            f.first to f.second!!.plusDays(1)
        } else null

        val out = items.mapIndexed { i, (k, zdt, diff) ->
            val status: String
            val rel: String
            when {
                nextIdx != -1 && i == nextIdx -> { status = "next"; rel = relText(diff) }
                nextIdx != -1 && i == nextIdx - 1 -> { status = "active"; rel = "Now" }
                nextIdx == -1 && tomorrowFajr != null && k == "Fajr" -> { status = "next"; rel = relText(tomorrowFajr.second.toInstant().toEpochMilli() - now.toEpochMilli()) }
                nextIdx == -1 -> { status = "past"; rel = relText(diff) }
                diff > 0 -> { status = "upcoming"; rel = relText(diff) }
                else -> { status = "past"; rel = relText(diff) }
            }
            WidgetPrayer(k, fmt(zdt.toLocalTime()), status, rel)
        }

        // nextPrayer payload
        val (nk, nz) = when {
            nextIdx != -1 -> items[nextIdx].let { it.first to it.second!! }
            else -> tomorrowFajr!!
        }
        val nDiff = nz.toInstant().toEpochMilli() - now.toEpochMilli()
        val next = WidgetNext(nk, fmt(nz.toLocalTime()), (nDiff / 1000).coerceAtLeast(0))

        // hijri
        val h = data.date?.hijri
        val hijriDay = ((h?.day?.toIntOrNull() ?: 1) + s.hijriOffset).let { d ->
            var dd = d; var m = h?.month?.number ?: 1; var y = h?.year?.toIntOrNull() ?: 1447
            var days = h?.month?.days ?: 30
            while (dd > days) { dd -= days; m++; if (m > 12) { m = 1; y++ }; days = if (days == 29) 30 else 29 }
            while (dd < 1) { m--; if (m < 1) { m = 12; y-- }; days = if (days == 29) 30 else 29; dd += days }
            HijriResult(dd, m, y, h?.month?.en ?: "")
        }
        val hijri = WidgetHijri(hijriDay.day, hijriDay.month, hijriDay.monthNum, hijriDay.year, h?.month?.days ?: 30)

        // weather
        var wx = WidgetWeather(enabled = s.weather, unit = s.unit)
        if (s.weather) {
            Api.weather(loc.lat, loc.lon, s.unit)?.let { f ->
                val c = f.current
                if (c != null) {
                    val (icon, label) = wxLabel(c.weather_code)
                    wx = WidgetWeather(true, c.weather_code, label, c.temperature_2m, c.apparent_temperature,
                        f.daily?.temperature_2m_max?.firstOrNull(), f.daily?.temperature_2m_min?.firstOrNull(), s.unit)
                }
            }
        }

        val methodName = METHODS.firstOrNull { it.first == s.method }?.second ?: "Custom"
        val payload = WidgetPayload(
            updatedAt = System.currentTimeMillis(),
            location = WidgetLocation(loc.name, loc.lat, loc.lon, tzId.id),
            hijri = hijri, method = methodName,
            prayers = out, nextPrayer = next, weather = wx
        )
        WidgetSync.write(context, payload)
        return payload
    }

    private data class HijriResult(val day: Int, val monthNum: Int, val year: Int, val month: String)

    private fun loadCached(): WidgetPayload? = WidgetSync.read(context)

    private fun fmt(t: LocalTime): String = "%02d:%02d".format(t.hour, t.minute)

    private fun relText(diffMs: Long): String {
        val a = kotlin.math.abs(diffMs); val m = a / 60000; val h = m / 60
        return if (diffMs >= 0) (if (h > 0) "in ${h}h ${m % 60}m" else "in ${maxOf(m % 60, 1)}m")
        else (if (h > 0) "${h}h ${m % 60}m ago" else "${maxOf(m % 60, 1)}m ago")
    }

    companion object {
        val METHODS = listOf(
            0 to "Shia Ithna-Ashari", 1 to "Univ. Islamic Sciences Karachi", 2 to "ISNA",
            3 to "Muslim World League", 4 to "Umm al-Qura", 5 to "Egypt",
            7 to "Univ. Tehran", 8 to "Gulf Region", 9 to "Kuwait", 10 to "Qatar",
            11 to "Singapore", 12 to "France", 13 to "Turkey", 14 to "Russia",
            16 to "Dubai", 17 to "JAKIM", 18 to "Tunisia", 19 to "Algeria"
        )
    }

    private fun wxLabel(code: Int): Pair<String, String> = when (code) {
        0 -> "☀️" to "Clear"; 1 -> "🌤️" to "Mainly clear"; 2 -> "⛅" to "Partly cloudy"
        3 -> "☁️" to "Overcast"; in 45..48 -> "🌫️" to "Fog"
        in 51..57, in 80..82 -> "🌦️" to "Rain"
        in 61..67, in 95..99 -> "⛈️" to "Storm"
        in 71..77, 85, 86 -> "🌨️" to "Snow"
        else -> "🌡️" to "—"
    }
}
