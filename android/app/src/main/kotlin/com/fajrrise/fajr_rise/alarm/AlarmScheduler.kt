package com.fajrrise.fajr_rise.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build

class AlarmFailure(val code: String) : Exception(code)

/** Registers alarms with Android's AlarmManager. */
class AlarmScheduler(private val context: Context) {
    private val manager = context.getSystemService(AlarmManager::class.java)
    private val store = AlarmStore(context)

    fun canScheduleExact(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()

    fun schedule(alarm: StoredAlarm) {
        if (alarm.fireAt <= System.currentTimeMillis()) throw AlarmFailure("IN_THE_PAST")
        // Saved first: if the phone restarts now, the alarm is still restored.
        store.put(alarm)
        try {
            register(alarm, alarm.fireAt)
        } catch (e: AlarmFailure) {
            store.remove(alarm.id)
            throw e
        }
        if (!isRegistered(alarm.id)) {
            store.remove(alarm.id)
            throw AlarmFailure("NOT_CONFIRMED")
        }
    }

    private fun register(alarm: StoredAlarm, at: Long) {
        if (!canScheduleExact()) throw AlarmFailure("NOT_AUTHORIZED")
        val ring = pendingIntent(alarm.id, PendingIntent.FLAG_UPDATE_CURRENT)!!
        val open = PendingIntent.getActivity(
            context, 0,
            context.packageManager.getLaunchIntentForPackage(context.packageName) ?: Intent(),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        try {
            // Exact even in Doze, and shown by Android as the next alarm.
            manager.setAlarmClock(AlarmManager.AlarmClockInfo(at, open), ring)
        } catch (e: SecurityException) {
            throw AlarmFailure("NOT_AUTHORIZED")
        }
    }

    fun cancel(id: String) {
        pendingIntent(id, PendingIntent.FLAG_NO_CREATE)?.let {
            manager.cancel(it)
            it.cancel()
        }
        store.remove(id)
    }

    /** Stops the rest of one morning's alarms after the user is up. */
    fun cancelDay(dayPrefix: String) =
        store.alarms().filter { it.dayPrefix == dayPrefix }.forEach { cancel(it.id) }

    /**
     * Android has no way to list alarms. The pending intent is the best
     * evidence: Android deletes it together with the alarm, for example on a
     * force stop or when we cancel. Without the permission nothing will ring.
     */
    fun registered(): List<StoredAlarm> =
        if (!canScheduleExact()) emptyList()
        else store.alarms().filter { isRegistered(it.id) }

    private fun isRegistered(id: String) =
        pendingIntent(id, PendingIntent.FLAG_NO_CREATE) != null

    /** Alarms are lost on restart, app update and permission changes. */
    fun restoreAll() {
        val now = System.currentTimeMillis()
        for (alarm in store.alarms()) {
            val late = now - alarm.fireAt
            try {
                when {
                    late < 0 -> register(alarm, alarm.fireAt)
                    // The phone was off at wake-up time. Ringing late still helps.
                    late < RING_LATE_MS -> register(alarm, now + 5_000)
                    else -> {
                        store.record("missedWhileOff", alarm.id)
                        cancel(alarm.id)
                    }
                }
            } catch (e: AlarmFailure) {
                store.record("restoreFailed", alarm.id)
            }
        }
    }

    private fun pendingIntent(id: String, flag: Int): PendingIntent? {
        val intent = Intent(context, AlarmReceiver::class.java)
            .setAction(AlarmReceiver.ACTION_RING)
            // The data makes each alarm's intent distinct.
            .setData(Uri.parse("fajrrise://alarm/${id.lowercase()}"))
        return PendingIntent.getBroadcast(
            context, 0, intent, flag or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private companion object {
        const val RING_LATE_MS = 20 * 60_000L
    }
}
