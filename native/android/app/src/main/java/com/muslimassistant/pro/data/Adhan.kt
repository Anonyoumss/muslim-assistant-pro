package com.muslimassistant.pro.data

import android.content.Context
import android.media.MediaPlayer
import android.media.RingtoneManager
import java.io.File

/** Plays the adhan alert sound at the configured volume. Custom sound lives in filesDir/adhan_sound. */
object AdhanPlayer {
    private var mp: MediaPlayer? = null

    fun play(context: Context, volumePct: Int) {
        try {
            val custom = File(context.filesDir, "adhan_sound")
            val vol = (volumePct.coerceIn(0, 100) / 100f)
            val m = MediaPlayer()
            if (custom.exists() && custom.length() > 0) {
                m.setDataSource(custom.absolutePath)
            } else {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                m.setDataSource(context, uri)
            }
            m.setVolume(vol, vol)
            m.setOnCompletionListener { it.release() }
            m.setOnErrorListener { p, _, _ -> p.release(); true }
            m.prepare()
            m.start()
            mp = m
        } catch (_: Exception) { }
    }

    fun stop() {
        try { mp?.stop(); mp?.release() } catch (_: Exception) { }
        mp = null
    }
}
