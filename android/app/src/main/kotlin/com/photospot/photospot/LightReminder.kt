package com.photospot.photospot

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class LightReminder : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            val prefs = context.getSharedPreferences("light_reminders", Context.MODE_PRIVATE)
            for ((id, value) in prefs.all) {
                val parts = (value as? String)?.split("|", limit = 2) ?: continue
                val time = parts.first().toLongOrNull() ?: continue
                if (time > System.currentTimeMillis() && parts.size == 2) {
                    schedule(context, id, parts[1], time)
                }
            }
            return
        }
        val id = intent.getStringExtra("id") ?: return
        val title = intent.getStringExtra("title") ?: return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Golden hour", NotificationManager.IMPORTANCE_DEFAULT))
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val open = PendingIntent.getActivity(context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        manager.notify(id.hashCode(), NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_menu_myplaces)
            .setContentTitle(title).setContentText("Your planned light window is approaching.")
            .setContentIntent(open).setAutoCancel(true).build())
        context.getSharedPreferences("light_reminders", Context.MODE_PRIVATE).edit().remove(id).apply()
    }

    companion object {
        private const val CHANNEL = "golden_hour"
        private fun pending(context: Context, id: String, title: String): PendingIntent {
            val intent = Intent(context, LightReminder::class.java)
                .setData(Uri.parse("photospot://reminder/" + Uri.encode(id)))
                .putExtra("id", id).putExtra("title", title)
            return PendingIntent.getBroadcast(context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        fun schedule(context: Context, id: String, title: String, time: Long) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending(context, id, title))
            context.getSharedPreferences("light_reminders", Context.MODE_PRIVATE)
                .edit().putString(id, "$time|$title").apply()
        }
        fun cancel(context: Context, id: String) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.cancel(pending(context, id, ""))
            context.getSharedPreferences("light_reminders", Context.MODE_PRIVATE).edit().remove(id).apply()
        }
    }
}
