package com.muslimassistant.pro.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.muslimassistant.pro.data.Settings
import com.muslimassistant.pro.data.PrayerEngine
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.ui.platform.LocalContext
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    settings: Settings,
    onUpdate: ((Settings) -> Settings) -> Unit,
    onBack: () -> Unit,
    onDetectLocation: () -> Unit,
    onGeocode: suspend (String) -> List<GeocodeHit>,
    onUseGps: () -> Unit = {},
    onUseIp: () -> Unit = {},
    onPickSound: (Uri) -> Unit = {}
) {
    val scope = rememberCoroutineScope()
    Scaffold(topBar = {
        TopAppBar(title = { Text("Settings") }, navigationIcon = {
            TextButton(onClick = onBack) { Text("‹ Back") }
        })
    }) { pad ->
        LazyColumn(Modifier.padding(pad).padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            item { Section("Location") }
            item {
                SegmentedRow(listOf("auto" to "Auto", "gps" to "GPS", "ip" to "IP", "manual" to "Saved"), settings.locationMode) { v ->
                    onUpdate { s -> s.copy(locationMode = v) }
                }
            }
            item {
                var q by remember { mutableStateOf("") }
                var hits by remember { mutableStateOf<List<GeocodeHit>>(emptyList()) }
                OutlinedTextField(q, { q = it }, label = { Text("City search") }, modifier = Modifier.fillMaxWidth(), singleLine = true,
                    trailingIcon = {
                        TextButton(onClick = { scope.launch { hits = onGeocode(q) } }) { Text("Go") }
                    })
                hits.take(6).forEach { h ->
                    Surface(onClick = {
                        onUpdate { s -> s.copy(locationMode = "manual", lat = h.lat.toString(), lon = h.lon.toString(),
                            tz = h.tz ?: "", locationName = h.name) }
                        hits = emptyList()
                    }, shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.surfaceContainerHigh,
                        modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp)) {
                        Text(h.label, Modifier.padding(10.dp), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
            item { Field("Latitude", settings.lat) { v -> onUpdate { it.copy(lat = v) } } }
            item { Field("Longitude", settings.lon) { v -> onUpdate { it.copy(lon = v) } } }
            item { Field("Timezone (IANA)", settings.tz) { v -> onUpdate { it.copy(tz = v) } } }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    TextButton(onClick = onDetectLocation) { Text("◎ Detect now") }
                    TextButton(onClick = onUseGps) { Text("GPS only") }
                    TextButton(onClick = onUseIp) { Text("IP only") }
                }
            }

            item { Section("Prayer times") }
            item {
                var expanded by remember { mutableStateOf(false) }
                ExposedDropdownMenuBox(expanded, { expanded = !expanded }) {
                    OutlinedTextField(
                        value = PrayerEngine.METHODS.firstOrNull { it.first == settings.method }?.second ?: "Custom",
                        onValueChange = {}, readOnly = true, label = { Text("Calculation method") },
                        trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded) },
                        modifier = Modifier.menuAnchor().fillMaxWidth()
                    )
                    ExposedDropdownMenu(expanded, { expanded = false }) {
                        PrayerEngine.METHODS.forEach { (id, name) ->
                            DropdownMenuItem(text = { Text(name) }, onClick = {
                                onUpdate { it.copy(method = id) }; expanded = false
                            })
                        }
                    }
                }
            }
            item {
                ChoiceRow("Asr school", listOf("Shafi'i/Maliki/Hanbali" to 0, "Hanafi" to 1), settings.school) { v ->
                    onUpdate { it.copy(school = v) }
                }
            }
            item {
                ChoiceRow("High-latitude", listOf("None/Auto" to 0, "Middle of Night" to 1, "One Seventh" to 2, "Angle-Based" to 3), settings.hlam) { v ->
                    onUpdate { it.copy(hlam = v) }
                }
            }
            item { CheckRow("Isha +30 min in Ramadan", settings.ramadan) { v -> onUpdate { it.copy(ramadan = v) } } }
            item {
                ChoiceRow("Time format", listOf("System" to "system", "12-hour" to "h12", "24-hour" to "h24"), settings.timeFormat) { v ->
                    onUpdate { it.copy(timeFormat = v) }
                }
            }
            item {
                ChoiceRow("DST", listOf("Auto" to "auto", "Off" to "off", "+1 hour" to "plus", "−1 hour" to "minus"), settings.dstMode) { v ->
                    onUpdate { it.copy(dstMode = v) }
                }
            }
            item { Field("Hijri adjust (days, −2..2)", settings.hijriOffset.toString()) { v -> onUpdate { it.copy(hijriOffset = v.toIntOrNull() ?: 0) } } }

            item { Section("Adhan & alerts") }
            item { CheckRow("Notify at prayer times", settings.notify) { v -> onUpdate { it.copy(notify = v) } } }
            item { CheckRow("Play adhan sound", settings.adhan) { v -> onUpdate { it.copy(adhan = v) } } }
            item {
                Column {
                    Text("Volume: ${settings.volume}%", style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Slider(value = settings.volume.toFloat(), onValueChange = {
                        onUpdate { s -> s.copy(volume = it.toInt()) }
                    }, valueRange = 0f..100f)
                }
            }
            item {
                val context = LocalContext.current
                val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
                    uri?.let { onPickSound(it) }
                }
                Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ChoiceRow("Sound", listOf("Default" to "bell", "Custom" to "custom"), settings.sound) { v ->
                        onUpdate { it.copy(sound = v) }
                    }
                }
                if (settings.sound == "custom") {
                    TextButton(onClick = { picker.launch(arrayOf("audio/*")) }) {
                        Text("Pick audio file…")
                    }
                    Text("Custom file saved as adhan_sound", style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }

            item { Section("Weather") }
            item { CheckRow("Show weather", settings.weather) { v -> onUpdate { it.copy(weather = v) } } }
            item {
                ChoiceRow("Temp unit", listOf("°C" to "celsius", "°F" to "fahrenheit"), settings.unit) { v ->
                    onUpdate { it.copy(unit = v) }
                }
            }

            item { Section("Appearance") }
            item {
                ChoiceRow("Theme", listOf("Auto" to "auto", "Dark" to "dark", "Light" to "light"), settings.theme) { v ->
                    onUpdate { it.copy(theme = v) }
                }
            }
            item { Spacer(Modifier.height(24.dp)) }
        }
    }
}

@Composable private fun Section(t: String) {
    Text(t, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold,
        color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(top = 8.dp))
}

@Composable private fun <T> ChoiceRow(label: String, options: List<Pair<String, T>>, current: T, onPick: (T) -> Unit) {
    Column {
        Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            options.forEach { (name, v) ->
                FilterChip(selected = current == v, onClick = { onPick(v) }, label = { Text(name, style = MaterialTheme.typography.labelSmall) })
            }
        }
    }
}

@Composable private fun CheckRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
        Checkbox(checked, onChange); Text(label, style = MaterialTheme.typography.bodyMedium)
    }
}

@Composable private fun Field(label: String, value: String, onChange: (String) -> Unit) {
    OutlinedTextField(value, onChange, label = { Text(label) }, modifier = Modifier.fillMaxWidth(), singleLine = true)
}

@Composable private fun SegmentedRow(options: List<Pair<String, String>>, current: String, onPick: (String) -> Unit) {
    // simplified: show chips
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        options.forEach { (v, name) ->
            FilterChip(selected = current == v, onClick = { onPick(v) }, label = { Text(name, style = MaterialTheme.typography.labelSmall) })
        }
    }
}

data class GeocodeHit(val name: String, val label: String, val lat: Double, val lon: Double, val tz: String?)
