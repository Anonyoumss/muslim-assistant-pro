package com.muslimassistant.pro

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.core.content.ContextCompat
import androidx.lifecycle.lifecycleScope
import com.muslimassistant.pro.data.*
import com.muslimassistant.pro.ui.MainScreen
import com.muslimassistant.pro.ui.SettingsScreen
import com.muslimassistant.pro.ui.GeocodeHit
import com.muslimassistant.pro.ui.theme.AppTheme
import com.muslimassistant.pro.ui.QuranScreen
import com.muslimassistant.pro.ui.QuranPlayer
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {

    private lateinit var settingsRepo: SettingsRepository
    private lateinit var engine: PrayerEngine

    private val permLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { /* result ignored — engine falls back to IP */ }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        settingsRepo = SettingsRepository(this)
        engine = PrayerEngine(settingsRepo, this)

        setContent {
            val settings by settingsRepo.settings.collectAsState(initial = Settings())
            var payload by remember { mutableStateOf(WidgetSync.read(this@MainActivity)) }
            var loading by remember { mutableStateOf(true) }
            var showSettings by remember { mutableStateOf(false) }
            var showQuran by remember { mutableStateOf(false) }
            val quranPlayer = remember { QuranPlayer() }

            val refresh: () -> Unit = {
                lifecycleScope.launch {
                    loading = true
                    payload = engine.refresh() ?: WidgetSync.read(this@MainActivity)
                    loading = false
                    WidgetSync.notifyUpdate(this@MainActivity)
                }
            }

            LaunchedEffect(Unit) { refresh() }

            AppTheme(theme = settings.theme, accent = settings.accent) {
                Surface(Modifier.fillMaxSize(), color = androidx.compose.material3.MaterialTheme.colorScheme.surface) {
                    if (showQuran) {
                        QuranScreen(player = quranPlayer, onBack = { showQuran = false })
                    } else if (showSettings) {
                        SettingsScreen(
                            settings = settings,
                            onUpdate = { f -> lifecycleScope.launch { settingsRepo.update(f) } },
                            onBack = { showSettings = false; showQuran = false },
                            onDetectLocation = {
                                permLauncher.launch(arrayOf(
                                    Manifest.permission.ACCESS_FINE_LOCATION,
                                    Manifest.permission.ACCESS_COARSE_LOCATION))
                                lifecycleScope.launch {
                                    settingsRepo.update { s ->
                                        val loc = engine.resolveLocation(s)
                                        s.copy(locationMode = "manual", lat = loc.lat.toString(),
                                            lon = loc.lon.toString(), tz = loc.tz, locationName = loc.name)
                                    }
                                    refresh()
                                }
                            },
                            onGeocode = { q ->
                                Api.geocode(q)?.results?.map {
                                    GeocodeHit(it.name, "${it.name}${it.admin1?.let { a -> ", $a" } ?: ""}${it.country?.let { c -> " — $c" } ?: ""}",
                                        it.latitude, it.longitude, it.timezone)
                                } ?: emptyList()
                            },
                            onUseGps = {
                                permLauncher.launch(arrayOf(
                                    Manifest.permission.ACCESS_FINE_LOCATION,
                                    Manifest.permission.ACCESS_COARSE_LOCATION))
                                lifecycleScope.launch {
                                    engine.resolveLocation(settings.copy(locationMode = "gps")).let { loc ->
                                        settingsRepo.update { s -> s.copy(locationMode = "gps", lat = loc.lat.toString(),
                                            lon = loc.lon.toString(), tz = loc.tz, locationName = loc.name) }
                                    }
                                    refresh()
                                }
                            },
                            onUseIp = {
                                lifecycleScope.launch {
                                    Api.ipLocate()?.let { (la, lo) ->
                                        settingsRepo.update { s -> s.copy(locationMode = "ip", lat = la.toString(),
                                            lon = lo.toString(), locationName = "IP location") }
                                    }
                                    refresh()
                                }
                            },
                            onPickSound = { uri ->
                                lifecycleScope.launch(kotlinx.coroutines.Dispatchers.IO) {
                                    try {
                                        contentResolver.openInputStream(uri)?.use { input ->
                                            java.io.File(filesDir, "adhan_sound").outputStream().use { output ->
                                                input.copyTo(output)
                                            }
                                        }
                                        settingsRepo.update { s -> s.copy(sound = "custom") }
                                    } catch (_: Exception) { }
                                }
                            }
                        )
                    } else {
                        MainScreen(
                            settings = settings,
                            payload = payload,
                            loading = loading,
                            onRefresh = refresh,
                            onLocationClick = { lifecycleScope.launch { refresh() } },
                            onOpenSettings = { showSettings = true },
                            onOpenQuran = { showQuran = true }
                        )
                    }
                }
            }
        }
    }
}
