package com.muslimassistant.pro.ui

import android.media.MediaPlayer
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.muslimassistant.pro.data.QuranApi
import com.muslimassistant.pro.data.QuranApi.QuranAyah
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class QuranPlayer {
    var surah by mutableIntStateOf(1)
    var ayah by mutableIntStateOf(1)
    var ayahs by mutableStateOf<List<QuranAyah>>(emptyList())
    var playing by mutableStateOf(false)
    var loading by mutableStateOf(false)
    var reciter by mutableStateOf("ar.alafasy")
    var reciters by mutableStateOf<List<Pair<String, String>>>(emptyList())
    var showTranslation by mutableStateOf(true)
    var error by mutableStateOf("")

    private var mp: MediaPlayer? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    init {
        scope.launch {
            val list = QuranApi.reciters()
            reciters = list
        }
    }

    fun loadSurah(n: Int = surah) {
        surah = n; ayah = 1
        loading = true; error = ""
        scope.launch {
            val list = QuranApi.surah(n, reciter)
            ayahs = list; loading = false
            if (list.isEmpty()) error = "Couldn't load surah — check connection"
        }
    }

    fun play(n: Int = ayah) {
        if (ayahs.isEmpty()) { loadSurah(); return }
        ayah = n.coerceIn(1, ayahs.size)
        val url = ayahs[ayah - 1].audioUrl
        if (url.isEmpty()) return
        stopInternal()
        playing = true
        scope.launch(Dispatchers.IO) {
            try {
                val m = MediaPlayer()
                m.setDataSource(url)
                m.setOnPreparedListener { p ->
                    scope.launch(Dispatchers.Main) {
                        p.start()
                    }
                }
                m.setOnCompletionListener {
                    scope.launch(Dispatchers.Main) {
                        if (ayah < ayahs.size) play(ayah + 1)
                        else if (surah < 114) { surah++; loadSurah(); play(1) }
                        else { playing = false }
                    }
                }
                m.setOnErrorListener { _, _, _ ->
                    scope.launch(Dispatchers.Main) { playing = false }
                    true
                }
                m.prepareAsync()
                mp = m
            } catch (e: Exception) {
                scope.launch(Dispatchers.Main) { playing = false; error = "Playback failed" }
            }
        }
    }

    fun toggle() {
        if (playing) { mp?.pause(); playing = false }
        else {
            if (mp != null) { mp?.start(); playing = true }
            else play(ayah)
        }
    }

    fun seek(dir: Int) {
        val total = if (ayahs.isEmpty()) QuranApi.SURAH_AYAH_COUNTS.getOrElse(surah - 1) { 0 } else ayahs.size
        var n = ayah + dir
        if (n < 1) { if (surah > 1) { surah--; ayahs = emptyList(); loadSurah(); return }; n = 1 }
        if (n > total) { if (surah < 114) { surah++; ayahs = emptyList(); loadSurah(); play(1); return }; n = total }
        play(n)
    }

    fun stop() { stopInternal(); playing = false }
    private fun stopInternal() {
        try { mp?.stop(); mp?.release() } catch (_: Exception) {}
        mp = null
    }

    fun savePosition(context: android.content.Context) {
        context.getSharedPreferences("quran", android.content.Context.MODE_PRIVATE)
            .edit().putInt("surah", surah).putInt("ayah", ayah).apply()
    }

    fun restorePosition(context: android.content.Context) {
        val p = context.getSharedPreferences("quran", android.content.Context.MODE_PRIVATE)
        val s = p.getInt("surah", 1); val a = p.getInt("ayah", 1)
        if (s in 1..114) { surah = s; ayah = a }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun QuranScreen(player: QuranPlayer, onBack: () -> Unit) {
    val context = LocalContext.current
    DisposableEffect(Unit) { onDispose { player.savePosition(context) } }
    LaunchedEffect(Unit) {
        player.restorePosition(context)
        if (player.reciters.isEmpty()) { /* loaded in init */ }
        if (player.ayahs.isEmpty()) player.loadSurah(player.surah)
    }

    Scaffold(topBar = {
        TopAppBar(title = { Text("Quran") }, navigationIcon = {
            IconButton(onClick = onBack) { Icon(Icons.Default.ArrowBack, "Back") }
        })
    }) { pad ->
        Column(Modifier.padding(pad).padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            // Controls
            var surahExpanded by remember { mutableStateOf(false) }
            var reciterExpanded by remember { mutableStateOf(false) }
            ExposedDropdownMenuBox(surahExpanded, { surahExpanded = !surahExpanded }) {
                OutlinedTextField(
                    value = "${player.surah}. ${QuranApi.SURAH_NAMES[player.surah - 1]}",
                    onValueChange = {}, readOnly = true,
                    label = { Text("Surah") },
                    trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(surahExpanded) },
                    modifier = Modifier.menuAnchor().fillMaxWidth()
                )
                ExposedDropdownMenu(surahExpanded, { surahExpanded = false }) {
                    QuranApi.SURAH_NAMES.forEachIndexed { i, n ->
                        DropdownMenuItem(text = { Text("${i + 1}. $n") }, onClick = {
                            player.stop(); player.loadSurah(i + 1); surahExpanded = false
                        })
                    }
                }
            }
            ExposedDropdownMenuBox(reciterExpanded, { reciterExpanded = !reciterExpanded }) {
                OutlinedTextField(
                    value = player.reciters.firstOrNull { it.first == player.reciter }?.second ?: player.reciter,
                    onValueChange = {}, readOnly = true,
                    label = { Text("Reciter") },
                    trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(reciterExpanded) },
                    modifier = Modifier.menuAnchor().fillMaxWidth()
                )
                ExposedDropdownMenu(reciterExpanded, { reciterExpanded = false }) {
                    player.reciters.forEach { (id, name) ->
                        DropdownMenuItem(text = { Text(name) }, onClick = {
                            player.reciter = id; player.stop(); player.loadSurah(player.surah); reciterExpanded = false
                        })
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(player.showTranslation, { player.showTranslation = it })
                    Text("Translation", style = MaterialTheme.typography.bodySmall)
                }
            }

            if (player.loading) {
                Box(Modifier.fillMaxWidth().height(200.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            } else {
                val a = player.ayahs.getOrNull(player.ayah - 1)
                Surface(shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth().weight(1f)) {
                    LazyColumn(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (a != null) {
                            item {
                                Text("آية ${a.number}", Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
                                    style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                                Text(a.arabic, Modifier.fillMaxWidth().padding(vertical = 8.dp),
                                    fontFamily = FontFamily.Serif, fontSize = 24.sp, lineHeight = 40.sp,
                                    textAlign = TextAlign.Center, color = MaterialTheme.colorScheme.onSurface)
                                if (player.showTranslation) {
                                    Text(a.translation, Modifier.fillMaxWidth().padding(top = 8.dp),
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
                                }
                            }
                        }
                        item {
                            // quick-jump chips around current ayah
                            val lo = (player.ayah - 8).coerceAtLeast(1)
                            val hi = (player.ayah + 8).coerceAtMost(player.ayahs.size)
                            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                for (n in lo..hi) {
                                    Surface(onClick = { player.play(n) },
                                        shape = RoundedCornerShape(10.dp),
                                        color = if (n == player.ayah) MaterialTheme.colorScheme.primary
                                            else MaterialTheme.colorScheme.surfaceContainerHigh) {
                                        Text("$n", Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                                            style = MaterialTheme.typography.labelSmall,
                                            color = if (n == player.ayah) MaterialTheme.colorScheme.onPrimary
                                                else MaterialTheme.colorScheme.onSurface)
                                    }
                                }
                            }
                        }
                    }
                }
                if (player.error.isNotEmpty()) {
                    Text(player.error, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                    FilledTonalButton(onClick = { player.seek(-1) }) { Text("⏮") }
                    Button(onClick = { player.toggle() }) {
                        Text(if (player.playing) "❚❚ Pause" else "▶ Play")
                    }
                    FilledTonalButton(onClick = { player.seek(1) }) { Text("⏭") }
                }
                Text("Ayah ${player.ayah} / ${if (player.ayahs.isEmpty()) QuranApi.SURAH_AYAH_COUNTS.getOrElse(player.surah - 1) { 0 } else player.ayahs.size}",
                    Modifier.align(Alignment.CenterHorizontally),
                    style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Spacer(Modifier.height(8.dp))
        }
    }
}
