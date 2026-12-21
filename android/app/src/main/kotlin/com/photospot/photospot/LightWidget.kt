package com.photospot.photospot

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.DateFormat
import java.util.Date

class LightWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { update(context, manager, it) }
    }

    companion object {
        fun refresh(context: Context, snapshot: String) {
            context.getSharedPreferences("light_widget", Context.MODE_PRIVATE)
                .edit().putString("snapshot", snapshot).apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, LightWidget::class.java))
            ids.forEach { update(context, manager, it) }
        }

        private fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.light_widget)
            val raw = context.getSharedPreferences("light_widget", Context.MODE_PRIVATE)
                .getString("snapshot", null)
            var title = "PhotoSpot"
            var detail = "Open PhotoSpot to find your next light window"
            if (raw != null) {
                try {
                    val json = JSONObject(raw)
                    title = json.optString("title", title)
                    val windows = json.optJSONArray("windows")
                    val now = System.currentTimeMillis()
                    if (windows != null) {
                        for (i in 0 until windows.length()) {
                            val window = windows.getJSONObject(i)
                            val start = window.getLong("start")
                            val end = window.getLong("end")
                            if (end > now) {
                                val time = DateFormat.getTimeInstance(DateFormat.SHORT)
                                detail = if (start <= now) "Golden hour now" else
                                    "Golden hour " + time.format(Date(start))
                                break
                            }
                        }
                    }
                } catch (_: Exception) { }
            }
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_detail, detail)
            val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (intent != null) {
                val pending = PendingIntent.getActivity(context, id, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                views.setOnClickPendingIntent(R.id.widget_root, pending)
            }
            manager.updateAppWidget(id, views)
        }
    }
}
