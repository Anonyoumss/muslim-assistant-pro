package com.muslimassistant.pro.data

import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import okhttp3.Request

object Api {
    private val client = OkHttpClient.Builder()
        .connectTimeout(9, TimeUnit.SECONDS)
        .readTimeout(9, TimeUnit.SECONDS)
        .callTimeout(12, TimeUnit.SECONDS)
        .build()

    val json = Json { ignoreUnknownKeys = true; coerceInputValues = true }

    private suspend fun <T> get(url: String, deserializer: kotlinx.serialization.DeserializationStrategy<T>): T? =
        withContext(Dispatchers.IO) {
            try {
                val body = client.newCall(Request.Builder().url(url).build()).execute().use { it.body?.string() }
                body?.let { json.decodeFromString(deserializer, it) }
            } catch (e: Exception) { null }
        }

    suspend fun timings(lat: Double, lon: Double, method: Int, school: Int, hlam: Int): TimingsResponse? {
        var url = "https://api.aladhan.com/v1/timings/${todayDash()}/" +
            "?latitude=$lat&longitude=$lon&method=$method&school=$school"
        if (hlam in 1..3) url += "&latitudeAdjustmentMethod=$hlam"
        return get(url, TimingsResponse.serializer())
    }

    suspend fun timingsForDate(lat: Double, lon: Double, method: Int, school: Int, date: String): TimingsResponse? {
        val url = "https://api.aladhan.com/v1/timings/$date/" +
            "?latitude=$lat&longitude=$lon&method=$method&school=$school"
        return get(url, TimingsResponse.serializer())
    }

    suspend fun weather(lat: Double, lon: Double, unit: String): ForecastResponse? {
        val u = if (unit == "fahrenheit") "fahrenheit" else "celsius"
        return get(
            "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon" +
                "&current=temperature_2m,apparent_temperature,weather_code" +
                "&daily=temperature_2m_max,temperature_2m_min&temperature_unit=$u&timezone=auto",
            ForecastResponse.serializer()
        )
    }

    suspend fun geocode(q: String): GeocodeResponse? =
        get("https://geocoding-api.open-meteo.com/v1/search?name=${java.net.URLEncoder.encode(q, "UTF-8")}&count=8&language=en&format=json",
            GeocodeResponse.serializer())

    suspend fun ipLocate(): Pair<Double, Double>? {
        get("https://ipwho.is/", IpLocateResponse.serializer())?.let {
            if (it.success && it.latitude != null && it.longitude != null) return it.latitude to it.longitude
        }
        get("https://ipapi.co/json/", IpApiResponse.serializer())?.let {
            if (it.latitude != null && it.longitude != null) return it.latitude to it.longitude
        }
        return null
    }

    suspend fun reverseGeocode(lat: Double, lon: Double): String? {
        val r = get("https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lon&localityLanguage=en",
            ReverseGeoResponse.serializer()) ?: return null
        return listOfNotNull(r.city ?: r.locality, r.countryName).joinToString(", ").ifEmpty { null }
    }

    fun todayDash(): String {
        val n = java.time.LocalDate.now()
        return "%02d-%02d-%d".format(n.dayOfMonth, n.monthValue, n.year)
    }
}
