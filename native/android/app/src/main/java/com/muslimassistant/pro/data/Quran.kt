package com.muslimassistant.pro.data

import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import okhttp3.Request

/** alquran.cloud API — keyless Quran text + audio. */
object QuranApi {
    private val client = OkHttpClient.Builder()
        .connectTimeout(9, TimeUnit.SECONDS)
        .readTimeout(20, TimeUnit.SECONDS)
        .callTimeout(30, TimeUnit.SECONDS)
        .build()
    private val json = Json { ignoreUnknownKeys = true; coerceInputValues = true }

    @Serializable data class Edition(val identifier: String = "", val name: String = "", val englishName: String? = null, val format: String = "", val language: String = "")
    @Serializable data class EditionsResponse(val code: Int = 0, val data: List<Edition> = emptyList())

    @Serializable data class AyahEdition(val identifier: String = "", val language: String = "", val name: String = "", val englishName: String = "", val text: String = "")
    @Serializable data class AyahItem(val number: Int = 0, val text: String = "", val audio: String? = null, val editions: List<AyahEdition>? = null)
    @Serializable data class SurahData(val number: Int = 0, val name: String = "", val englishName: String = "", val ayahs: List<AyahItem> = emptyList())
    @Serializable data class SurahResponse(val code: Int = 0, val data: SurahData? = null)

    data class QuranAyah(val number: Int, val arabic: String, val translation: String, val audioUrl: String)

    private suspend fun <T> get(url: String, d: kotlinx.serialization.DeserializationStrategy<T>): T? =
        withContext(Dispatchers.IO) {
            try {
                val body = client.newCall(Request.Builder().url(url).build()).execute().use { it.body?.string() }
                body?.let { json.decodeFromString(d, it) }
            } catch (e: Exception) { null }
        }

    suspend fun reciters(): List<Pair<String, String>> {
        val r = get("https://api.alquran.cloud/v1/edition?format=audio&language=ar", EditionsResponse.serializer()) ?: return emptyList()
        return r.data.filter { it.format == "audio" && it.language == "ar" }
            .map { it.identifier to (it.englishName ?: it.name) }
    }

    /** Fetch one surah: Arabic text + English (Saheeh International) translation + per-ayah audio. */
    suspend fun surah(number: Int, reciter: String): List<QuranAyah> = coroutineScope {
        val audioEd = async {
            get("https://api.alquran.cloud/v1/surah/$number/$reciter", SurahResponse.serializer())?.data?.ayahs ?: emptyList()
        }
        val textEd = async {
            get("https://api.alquran.cloud/v1/surah/$number/quran-uthmani,en.asad", SurahResponse.serializer())?.data?.ayahs ?: emptyList()
        }
        val audioAyahs = audioEd.await()
        val textAyahs = textEd.await()
        audioAyahs.mapIndexed { i, a ->
            val t = textAyahs.getOrNull(i)
            val trans = t?.editions?.firstOrNull { it.identifier == "en.asad" }?.text ?: ""
            QuranAyah(
                number = a.number,
                arabic = a.text,
                translation = trans,
                audioUrl = a.audio ?: ""
            )
        }
    }

    val SURAH_NAMES = listOf(
        "Al-Fatihah","Al-Baqarah","Aal-e-Imran","An-Nisa","Al-Ma'idah","Al-An'am","Al-A'raf","Al-Anfal","At-Tawbah","Yunus",
        "Hud","Yusuf","Ar-Ra'd","Ibrahim","Al-Hijr","An-Nahl","Al-Isra","Al-Kahf","Maryam","Ta-Ha",
        "Al-Anbiya","Al-Hajj","Al-Mu'minun","An-Nur","Al-Furqan","Ash-Shu'ara","An-Naml","Al-Qasas","Al-Ankabut","Ar-Rum",
        "Luqman","As-Sajdah","Al-Ahzab","Saba","Fatir","Ya-Sin","As-Saffat","Sad","Az-Zumar","Ghafir",
        "Fussilat","Ash-Shura","Az-Zukhruf","Ad-Dukhan","Al-Jathiyah","Al-Ahqaf","Muhammad","Al-Fath","Al-Hujurat","Qaf",
        "Adh-Dhariyat","At-Tur","An-Najm","Al-Qamar","Ar-Rahman","Al-Waqi'ah","Al-Hadid","Al-Mujadila","Al-Hashr","Al-Mumtahanah",
        "As-Saff","Al-Jumu'ah","Al-Munafiqun","At-Taghabun","At-Talaq","At-Tahrim","Al-Mulk","Al-Qalam","Al-Haqqah","Al-Ma'arij",
        "Nuh","Al-Jinn","Al-Muzzammil","Al-Muddaththir","Al-Qiyamah","Al-Insan","Al-Mursalat","An-Naba","An-Nazi'at","Abasa",
        "At-Takwir","Al-Infitar","Al-Mutaffifin","Al-Inshiqaq","Al-Buruj","At-Tariq","Al-A'la","Al-Ghashiyah","Al-Fajr","Al-Balad",
        "Ash-Shams","Al-Layl","Ad-Duha","Ash-Sharh","At-Tin","Al-Alaq","Al-Qadr","Al-Bayyinah","Az-Zalzalah","Al-Adiyat",
        "Al-Qari'ah","At-Takathur","Al-Asr","Al-Humazah","Al-Fil","Quraysh","Al-Ma'un","Al-Kawthar","Al-Kafirun","An-Nasr",
        "Al-Masad","Al-Ikhlas","Al-Falaq","An-Nas")

    val SURAH_AYAH_COUNTS = listOf(
        7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,59,37,19,52,49,62,55,78,96,29,22,24,13,14,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,57,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6)
}
