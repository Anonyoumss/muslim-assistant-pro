package com.muslimassistant.pro.data

import android.content.Context
import androidx.datastore.preferences.core.*
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import org.json.JSONObject

private val Context.dataStore by preferencesDataStore(name = "settings")

data class Settings(
    val locationMode: String = "auto",       // auto | manual
    val lat: String = "", val lon: String = "", val tz: String = "",
    val locationName: String = "My Location",
    val method: Int = 3, val school: Int = 0, val hlam: Int = 0,
    val ramadan: Boolean = true, val dstMode: String = "auto",
    val timeFormat: String = "system", val hijriOffset: Int = 0,
    val notify: Boolean = false, val adhan: Boolean = false, val volume: Int = 80, val sound: String = "bell",
    val weather: Boolean = true, val unit: String = "celsius",
    val theme: String = "auto", val accent: String = "",
    val offsets: Map<String, Int> = emptyMap(),
    val prayerRefreshMin: Int = 30
) {
    companion object {
        val PRAYER_KEYS = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")
        val PRAYER_NAMES = listOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha")
    }
}

class SettingsRepository(private val context: Context) {
    private object K {
        val LOCATION_MODE = stringPreferencesKey("locationMode")
        val LAT = stringPreferencesKey("lat"); val LON = stringPreferencesKey("lon")
        val TZ = stringPreferencesKey("tz"); val LOC_NAME = stringPreferencesKey("locationName")
        val METHOD = intPreferencesKey("method"); val SCHOOL = intPreferencesKey("school")
        val HLAM = intPreferencesKey("hlam"); val RAMADAN = booleanPreferencesKey("ramadan")
        val DST = stringPreferencesKey("dstMode"); val FMT = stringPreferencesKey("timeFormat")
        val HIJRI = intPreferencesKey("hijriOffset"); val NOTIFY = booleanPreferencesKey("notify")
        val ADHAN = booleanPreferencesKey("adhan"); val WX = booleanPreferencesKey("weather")
        val VOLUME = intPreferencesKey("volume"); val SOUND = stringPreferencesKey("sound")
        val UNIT = stringPreferencesKey("unit"); val THEME = stringPreferencesKey("theme")
        val ACCENT = stringPreferencesKey("accent"); val OFFSETS = stringPreferencesKey("offsets")
        val REFRESH = intPreferencesKey("prayerRefreshMin")
    }

    val settings: Flow<Settings> = context.dataStore.data.map { p ->
        val off = mutableMapOf<String, Int>()
        try {
            JSONObject(p[K.OFFSETS] ?: "{}").let { o ->
                o.keys().forEach { k -> off[k] = o.optInt(k, 0) }
            }
        } catch (_: Exception) {}
        Settings(
            locationMode = p[K.LOCATION_MODE] ?: "auto",
            lat = p[K.LAT] ?: "", lon = p[K.LON] ?: "", tz = p[K.TZ] ?: "",
            locationName = p[K.LOC_NAME] ?: "My Location",
            method = p[K.METHOD] ?: 3, school = p[K.SCHOOL] ?: 0, hlam = p[K.HLAM] ?: 0,
            ramadan = p[K.RAMADAN] ?: true, dstMode = p[K.DST] ?: "auto",
            timeFormat = p[K.FMT] ?: "system", hijriOffset = p[K.HIJRI] ?: 0,
            notify = p[K.NOTIFY] ?: false, adhan = p[K.ADHAN] ?: false,
            volume = p[K.VOLUME] ?: 80, sound = p[K.SOUND] ?: "bell",
            weather = p[K.WX] ?: true, unit = p[K.UNIT] ?: "celsius",
            theme = p[K.THEME] ?: "auto", accent = p[K.ACCENT] ?: "",
            offsets = off, prayerRefreshMin = p[K.REFRESH] ?: 30
        )
    }

    suspend fun update(transform: suspend (Settings) -> Settings) {
        val cur = settings.first()
        val s = transform(cur)
        context.dataStore.edit { p ->
            p[K.LOCATION_MODE] = s.locationMode; p[K.LAT] = s.lat; p[K.LON] = s.lon
            p[K.TZ] = s.tz; p[K.LOC_NAME] = s.locationName
            p[K.METHOD] = s.method; p[K.SCHOOL] = s.school; p[K.HLAM] = s.hlam
            p[K.RAMADAN] = s.ramadan; p[K.DST] = s.dstMode; p[K.FMT] = s.timeFormat
            p[K.HIJRI] = s.hijriOffset; p[K.NOTIFY] = s.notify; p[K.ADHAN] = s.adhan
            p[K.VOLUME] = s.volume; p[K.SOUND] = s.sound
            p[K.WX] = s.weather; p[K.UNIT] = s.unit; p[K.THEME] = s.theme
            p[K.ACCENT] = s.accent; p[K.REFRESH] = s.prayerRefreshMin
            p[K.OFFSETS] = JSONObject(s.offsets as Map<*, *>).toString()
        }
    }
}
