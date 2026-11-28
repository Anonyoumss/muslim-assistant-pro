package com.muslimassistant.pro.data

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject

/* ---------- Widget payload (docs/widget-data-schema.json) ---------- */
@Serializable
data class WidgetPayload(
    val schemaVersion: Int = 1,
    val updatedAt: Long,
    val location: WidgetLocation,
    val hijri: WidgetHijri,
    val method: String,
    val prayers: List<WidgetPrayer>,
    val nextPrayer: WidgetNext,
    val weather: WidgetWeather
)

@Serializable data class WidgetLocation(val name: String, val lat: Double, val lon: Double, val timezone: String)
@Serializable data class WidgetHijri(val day: Int, val month: String, val monthNum: Int, val year: Int, val monthDays: Int = 30)
@Serializable data class WidgetPrayer(val key: String, val time: String, val status: String, val rel: String)
@Serializable data class WidgetNext(val key: String, val time: String, val secondsLeft: Long)
@Serializable data class WidgetWeather(
    val enabled: Boolean = true, val code: Int = 0, val label: String = "",
    val temp: Double? = null, val feels: Double? = null,
    val high: Double? = null, val low: Double? = null, val unit: String = "celsius"
)

/* ---------- AlAdhan API ---------- */
@Serializable
data class TimingsResponse(
    val code: Int = 0,
    val data: TimingsData? = null
)
@Serializable
data class TimingsData(
    val timings: Map<String, String> = emptyMap(),
    val meta: TimingsMeta? = null,
    val date: TimingsDate? = null
)
@Serializable
data class TimingsMeta(val timezone: String = "")
@Serializable
data class TimingsDate(val hijri: HijriDate? = null)
@Serializable
data class HijriDate(
    val day: String = "", val year: String = "",
    val month: HijriMonth? = null
)
@Serializable
data class HijriMonth(val number: Int = 0, val en: String = "", val days: Int = 30)

/* ---------- Open-Meteo ---------- */
@Serializable
data class ForecastResponse(
    val current: WxCurrent? = null,
    val daily: WxDaily? = null
)
@Serializable data class WxCurrent(val temperature_2m: Double = 0.0, val apparent_temperature: Double = 0.0, val weather_code: Int = 0)
@Serializable data class WxDaily(val temperature_2m_max: List<Double> = emptyList(), val temperature_2m_min: List<Double> = emptyList())

@Serializable
data class GeocodeResponse(val results: List<GeocodeResult>? = null)
@Serializable data class GeocodeResult(val name: String = "", val admin1: String? = null, val country: String? = null, val latitude: Double = 0.0, val longitude: Double = 0.0, val timezone: String? = null)

@Serializable
data class IpLocateResponse(val success: Boolean = false, val city: String? = null, val country: String? = null, val latitude: Double? = null, val longitude: Double? = null)
@Serializable
data class IpApiResponse(val city: String? = null, val country_name: String? = null, val latitude: Double? = null, val longitude: Double? = null)
@Serializable
data class ReverseGeoResponse(val city: String? = null, val locality: String? = null, val countryName: String? = null)
