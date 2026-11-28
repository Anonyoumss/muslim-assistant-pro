package com.muslimassistant.pro.widget

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.*
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.muslimassistant.pro.data.WidgetPayload
import com.muslimassistant.pro.data.WidgetSync
import java.time.Instant
import java.time.ZoneId

class PrayerGlanceWidget : GlanceAppWidget() {
    override val sizeMode = SizeMode.Responsive(setOf(androidx.glance.appwidget.Size(250.dp, 110.dp), androidx.glance.appwidget.Size(250.dp, 200.dp)))

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val payload = WidgetSync.read(context)
        provideContent { WidgetContent(payload) }
    }
}

private val bg = ColorProvider(androidx.compose.ui.graphics.Color(0xF214181D))
private val primary = ColorProvider(androidx.compose.ui.graphics.Color(0xFF8B85FF))
private val onSurface = ColorProvider(androidx.compose.ui.graphics.Color(0xFFF1F5F9))
private val dim = ColorProvider(androidx.compose.ui.graphics.Color(0xB3F1F5F9))

@Composable
private fun WidgetContent(p: WidgetPayload?) {
    Column(
        modifier = GlanceModifier.fillMaxSize().background(bg)
            .padding(14.dp),
        verticalAlignment = Alignment.Vertical.CenterVertically
    ) {
        if (p == null) {
            Text("Open Muslim Assistant Pro to load prayer times", style = TextStyle(color = dim, fontSize = 13.sp))
            return@Column
        }
        // header: location + hijri
        Row(modifier = GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.Vertical.CenterVertically) {
            Text(p.location.name, style = TextStyle(color = dim, fontSize = 11.sp), maxLines = 1, modifier = GlanceModifier.defaultWeight())
            Text("${p.hijri.day} ${p.hijri.month.take(12)} ${p.hijri.year} AH", style = TextStyle(color = dim, fontSize = 10.sp), maxLines = 1)
        }
        Spacer(GlanceModifier.height(6.dp))
        // next prayer hero
        Row(verticalAlignment = Alignment.Vertical.CenterVertically) {
            Column(modifier = GlanceModifier.defaultWeight()) {
                Text("NEXT PRAYER", style = TextStyle(color = primary, fontSize = 10.sp, fontWeight = FontWeight.Bold))
                Text(p.nextPrayer.key, style = TextStyle(color = onSurface, fontSize = 22.sp, fontWeight = FontWeight.ExtraBold))
            }
            Column(horizontalAlignment = Alignment.Horizontal.End) {
                Text(p.nextPrayer.time, style = TextStyle(color = onSurface, fontSize = 18.sp, fontWeight = FontWeight.Bold))
                Text(countdownText(p), style = TextStyle(color = dim, fontSize = 11.sp))
            }
        }
        Spacer(GlanceModifier.height(8.dp))
        // 6 prayer rows
        p.prayers.forEach { pr ->
            Row(modifier = GlanceModifier.fillMaxWidth().padding(vertical = 2.dp), verticalAlignment = Alignment.Vertical.CenterVertically) {
                Text(pr.key, style = TextStyle(color = if (pr.status == "next") primary else onSurface, fontSize = 12.sp, fontWeight = if (pr.status == "next") FontWeight.Bold else FontWeight.Medium), modifier = GlanceModifier.width(64.dp))
                Text(pr.rel, style = TextStyle(color = dim, fontSize = 11.sp), modifier = GlanceModifier.defaultWeight(), maxLines = 1)
                Text(pr.time, style = TextStyle(color = onSurface, fontSize = 12.sp, fontWeight = FontWeight.SemiBold))
            }
        }
        // weather
        p.weather.takeIf { it.enabled && it.temp != null }?.let { w ->
            Spacer(GlanceModifier.height(6.dp))
            Text("${w.label} · ${kotlin.math.round(w.temp!!).toInt()}°${if (w.unit == "fahrenheit") "F" else "C"}",
                style = TextStyle(color = dim, fontSize = 11.sp))
        }
    }
}

private fun countdownText(p: WidgetPayload): String {
    val zone = runCatching { ZoneId.of(p.location.timezone) }.getOrDefault(ZoneId.systemDefault())
    // secondsLeft was computed at write time; decay it by elapsed wall time
    val elapsed = (System.currentTimeMillis() - p.updatedAt) / 1000
    val left = (p.nextPrayer.secondsLeft - elapsed).coerceAtLeast(0)
    val h = left / 3600; val m = (left % 3600) / 60; val s = left % 60
    return "%d:%02d:%02d".format(h, m, s)
}
