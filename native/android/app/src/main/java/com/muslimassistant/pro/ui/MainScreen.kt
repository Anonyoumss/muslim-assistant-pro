package com.muslimassistant.pro.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.muslimassistant.pro.data.Settings
import com.muslimassistant.pro.data.WidgetPayload
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlinx.coroutines.delay

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainScreen(
    settings: Settings,
    payload: WidgetPayload?,
    loading: Boolean,
    onRefresh: () -> Unit,
    onLocationClick: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenQuran: () -> Unit = {}
) {
    var menuOpen by remember { mutableStateOf(false) }
    val context = androidx.compose.ui.platform.LocalContext.current
    var nowMs by remember { mutableLongStateOf(System.currentTimeMillis()) }
    var adhanFired by remember { mutableStateOf("") }
    LaunchedEffect(Unit) {
        while (true) {
            nowMs = System.currentTimeMillis()
            // play adhan once when the upcoming prayer's instant arrives
            payload?.let { p ->
                val key = "${p.nextPrayer.key}:${java.time.LocalDate.now(zone).toString()}"
                val instant = p.updatedAt + p.nextPrayer.secondsLeft * 1000
                if (settings.adhan && p.nextPrayer.key != "Sunrise" && nowMs >= instant && nowMs < instant + 90_000 && adhanFired != key) {
                    adhanFired = key
                    com.muslimassistant.pro.data.AdhanPlayer.play(context, settings.volume)
                }
            }
            delay(1000)
        }
    }

    val zone = remember(payload) {
        payload?.location?.timezone?.let { runCatching { ZoneId.of(it) }.getOrNull() } ?: ZoneId.systemDefault()
    }
    val now = ZonedDateTime.ofInstant(Instant.ofEpochMilli(nowMs), zone)
    val dayName = now.format(DateTimeFormatter.ofPattern("EEEE", Locale.getDefault()))
    val greg = now.format(DateTimeFormatter.ofPattern("d MMMM yyyy", Locale.getDefault()))
    val hijri = payload?.hijri?.let { "${it.day} ${it.month} ${it.year} AH" } ?: ""

    Scaffold(containerColor = MaterialTheme.colorScheme.surface) { pad ->
        Column(Modifier.padding(pad).padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            // Header
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Top) {
                Column(Modifier.weight(1f)) {
                    Text("$dayName · $greg", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(hijri, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    payload?.weather?.takeIf { it.enabled && it.temp != null }?.let { w ->
                        Surface(shape = RoundedCornerShape(50), color = MaterialTheme.colorScheme.surfaceContainerHigh) {
                            Text("${w.label.take(12)} ${kotlin.math.round(w.temp!!).toInt()}°",
                                Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                style = MaterialTheme.typography.labelMedium)
                        }
                    }
                    Surface(shape = RoundedCornerShape(50), color = MaterialTheme.colorScheme.surfaceContainerHigh,
                        modifier = Modifier.clickable(onClick = onLocationClick)) {
                        Text(payload?.location?.name?.substringBefore(",") ?: "◎",
                            Modifier.padding(horizontal = 10.dp, vertical = 6.dp).widthIn(max = 110.dp),
                            style = MaterialTheme.typography.labelMedium, maxLines = 1)
                    }
                    IconButton(onClick = { menuOpen = true }) { Icon(Icons.Default.MoreVert, "Menu") }
                    DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                        DropdownMenuItem(text = { Text("Refresh now") }, leadingIcon = { Icon(Icons.Default.Refresh, null) },
                            onClick = { menuOpen = false; onRefresh() })
                        DropdownMenuItem(text = { Text("Quran") }, onClick = { menuOpen = false; onOpenQuran() })
                        DropdownMenuItem(text = { Text("Settings") }, onClick = { menuOpen = false; onOpenSettings() })
                    }
                }
            }

            if (loading && payload == null) {
                Box(Modifier.fillMaxWidth().height(300.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            } else if (payload != null) {
                HeroCard(payload, nowMs)
                LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.weight(1f)) {
                    items(payload.prayers) { p -> PrayerRow(p.key, p.time, p.rel, p.status) }
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(payload.method, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    TextButton(onClick = onRefresh) { Text("↻ Refresh") }
                }
            } else {
                Text("Couldn't load prayer times — check connection.", color = MaterialTheme.colorScheme.error)
                TextButton(onClick = onRefresh) { Text("Retry") }
            }
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun HeroCard(p: WidgetPayload, nowMs: Long) {
    val zone = runCatching { ZoneId.of(p.location.timezone) }.getOrDefault(ZoneId.systemDefault())
    val left = (p.nextPrayer.secondsLeft - (System.currentTimeMillis() - p.updatedAt) / 1000).coerceAtLeast(0)
    val h = left / 3600; val m = (left % 3600) / 60; val s = left % 60
    Surface(shape = MaterialTheme.shapes.extraLarge, color = MaterialTheme.colorScheme.primaryContainer) {
        Column(Modifier.padding(18.dp)) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("NEXT PRAYER", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onPrimaryContainer)
                Text("%d:%02d:%02d".format(h, m, s), fontFamily = FontFamily.Monospace,
                    style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onPrimaryContainer)
            }
            Spacer(Modifier.height(6.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Bottom) {
                Text(p.nextPrayer.key, style = MaterialTheme.typography.displaySmall, fontWeight = FontWeight.ExtraBold,
                    color = MaterialTheme.colorScheme.onPrimaryContainer)
                Column(horizontalAlignment = Alignment.End) {
                    Text(p.nextPrayer.time, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onPrimaryContainer)
                    Text("${h}h ${m}m ${s}s left", style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = .8f))
                }
            }
        }
    }
}

@Composable
private fun PrayerRow(name: String, time: String, rel: String, status: String) {
    val isNext = status == "next"
    Surface(
        shape = RoundedCornerShape(20.dp),
        color = if (isNext) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(Modifier.padding(horizontal = 16.dp, vertical = 13.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(34.dp).clip(CircleShape)
                .background(if (isNext) MaterialTheme.colorScheme.onPrimary.copy(alpha = .2f)
                    else MaterialTheme.colorScheme.primary.copy(alpha = .15f)),
                contentAlignment = Alignment.Center) {
                Text(name.take(1), fontWeight = FontWeight.Bold,
                    color = if (isNext) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.primary)
            }
            Spacer(Modifier.width(12.dp))
            Text(name, Modifier.width(80.dp), fontWeight = FontWeight.SemiBold,
                color = if (isNext) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface)
            Text(rel, Modifier.weight(1f), style = MaterialTheme.typography.bodySmall,
                color = if (isNext) MaterialTheme.colorScheme.onPrimary.copy(alpha = .85f)
                    else MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
            Text(time, style = MaterialTheme.typography.bodyLarge.merge(androidx.compose.ui.text.TextStyle(fontFeatureSettings = "tnum")), fontWeight = FontWeight.Bold,
                color = if (isNext) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface)
        }
    }
}
