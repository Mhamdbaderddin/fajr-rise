package com.fajrrise.fajr_rise.alarm

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat

/**
 * Gentle bedtime reminders. They may arrive a few minutes late, which is fine
 * here and saves battery. The Fajr alarm never uses this.
 */
object Reminders {
    private const val SLOTS = 32

    fun replaceAll(context: Context, reminders: List<Map<String, Any>>) {
        val manager = context.getSystemService(AlarmManager::class.java)
        for (slot in 0 until SLOTS) {
            val intent = Intent(context, ReminderReceiver::class.java)
            val old = PendingIntent.getBroadcast(
                context, slot, intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            old?.let { manager.cancel(it); it.cancel() }
            val next = reminders.getOrNull(slot) ?: continue
            intent.putExtra("title", next["title"] as String)
                .putExtra("body", next["body"] as String)
            manager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, (next["at"] as Number).toLong(),
                PendingIntent.getBroadcast(
                    context, slot, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                "bedtime", intent.getStringExtra("title"),
                NotificationManager.IMPORTANCE_DEFAULT
            )
        )
        val open = PendingIntent.getActivity(
            context, 1,
            context.packageManager.getLaunchIntentForPackage(context.packageName) ?: Intent(),
            PendingIntent.FLAG_IMMUTABLE
        )
        manager.notify(
            2,
            NotificationCompat.Builder(context, "bedtime")
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(intent.getStringExtra("title"))
                .setContentText(intent.getStringExtra("body"))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
        )
    }
}
