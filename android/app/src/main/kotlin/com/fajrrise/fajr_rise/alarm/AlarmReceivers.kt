package com.fajrrise.fajr_rise.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

/** Android calls this at the exact alarm time. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_RING) return
        val id = intent.data?.lastPathSegment ?: return
        val store = AlarmStore(context)
        val alarm = store.find(id) ?: return
        store.ringing = alarm
        store.record("fired", id)
        // It has fired once; cancel() also clears the used pending intent.
        AlarmScheduler(context).cancel(id)
        try {
            ContextCompat.startForegroundService(
                context, Intent(context, RingService::class.java)
            )
        } catch (e: RuntimeException) {
            // Visible at least, and recorded so diagnostics can report it.
            store.record("serviceBlocked", id)
            RingNotification.show(context, alarm)
        }
    }

    companion object {
        const val ACTION_RING = "com.fajrrise.RING"
    }
}

/** Registers the alarms again whenever Android has dropped them. */
class RestoreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in ACTIONS) AlarmScheduler(context).restoreAll()
    }

    private companion object {
        val ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_LOCKED_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED",
        )
    }
}
