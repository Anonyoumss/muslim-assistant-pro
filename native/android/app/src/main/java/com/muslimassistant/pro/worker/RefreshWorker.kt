package com.muslimassistant.pro.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.muslimassistant.pro.data.PrayerEngine
import com.muslimassistant.pro.data.SettingsRepository
import com.muslimassistant.pro.widget.PrayerGlanceWidget
import kotlinx.coroutines.flow.first

class RefreshWorker(ctx: Context, params: WorkerParameters) : CoroutineWorker(ctx, params) {
    override suspend fun doWork(): Result {
        val repo = SettingsRepository(applicationContext)
        val engine = PrayerEngine(repo, applicationContext)
        val payload = engine.refresh()
        if (payload != null) {
            PrayerGlanceWidget().updateAll(applicationContext)
            return Result.success()
        }
        return if (runAttemptCount < 3) Result.retry() else Result.success()
    }
}
