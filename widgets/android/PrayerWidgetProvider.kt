// PrayerWidget.kt — Android home-screen widget (RemoteViews)
// Reads prayer data written by the Flutter app via the home_widget plugin
// into the app's default SharedPreferences ("HomeWidgetPreferences").
package com.muslimassistant.pro.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import com.muslimassistant.pro.R

class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) updateAppWidget(context, appWidgetManager, id)
    }

    companion object {
        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer)
            val prefs = context.getSharedPreferences(
                "HomeWidgetPreferences", Context.MODE_PRIVATE)

            views.setTextViewText(R.id.widget_next, prefs.getString("nextPrayer", "—") ?: "—")
            views.setTextViewText(R.id.widget_time, prefs.getString("nextTime", "--:--") ?: "--:--")
            views.setTextViewText(R.id.widget_countdown,
                prefs.getString("countdown", "--:--:--") ?: "--:--:--")
            views.setTextViewText(R.id.widget_location,
                prefs.getString("location", "") ?: "")
            views.setTextViewText(R.id.widget_weather,
                prefs.getString("weather", "") ?: "")

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
