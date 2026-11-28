package com.muslimassistant.pro.data

import android.content.Context
import java.io.File
import kotlinx.serialization.json.Json

/** Writes/reads widget-data.json — the shared contract in docs/widget-data-schema.json.
 *  The app and the Glance widget run in the same process/uid, so filesDir is shared. */
object WidgetSync {
    private const val FILE = "widget-data.json"
    private val json = Json { ignoreUnknownKeys = true }

    fun file(context: Context): File = File(context.filesDir, FILE)

    fun write(context: Context, payload: WidgetPayload) {
        val f = file(context)
        val tmp = File(f.parentFile, "$FILE.tmp")
        tmp.writeText(json.encodeToString(WidgetPayload.serializer(), payload))
        tmp.renameTo(f)
    }

    fun read(context: Context): WidgetPayload? = try {
        val f = file(context)
        if (f.exists()) json.decodeFromString(WidgetPayload.serializer(), f.readText()) else null
    } catch (e: Exception) { null }
}
