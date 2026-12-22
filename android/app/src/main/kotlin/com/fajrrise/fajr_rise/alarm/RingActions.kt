package com.fajrrise.fajr_rise.alarm

import android.content.Context

/** What the user can do about a ringing alarm. Every outcome is recorded. */
object RingActions {
    private const val MAX_SNOOZES = 2

    /** Returns true only for the user's own code. */
    fun submitScan(context: Context, text: String?): Boolean {
        val alarm = AlarmStore(context).ringing ?: return false
        if (alarm.qrPayload == null || text?.trim() != alarm.qrPayload) return false
        finishDay(context, alarm, "qrCompleted")
        return true
    }

    /** Offered only when the user switched the QR challenge off. */
    fun confirmWithoutQr(context: Context) {
        val alarm = AlarmStore(context).ringing ?: return
        if (alarm.qrPayload == null) finishDay(context, alarm, "confirmedWithoutQr")
    }

    /** For illness, a lost code or a broken camera. Never counted as a scan. */
    fun override(context: Context) {
        val alarm = AlarmStore(context).ringing ?: return
        finishDay(context, alarm, "overridden")
    }

    fun canSnooze(context: Context, alarm: StoredAlarm) =
        AlarmStore(context).snoozeCount(alarm.dayPrefix) < MAX_SNOOZES

    /** Stops ringing only if the next alarm is really registered. */
    fun snooze(context: Context): Boolean {
        val store = AlarmStore(context)
        val alarm = store.ringing ?: return false
        if (!canSnooze(context, alarm)) return false
        val until = System.currentTimeMillis() + alarm.snoozeMinutes * 60_000L
        // Same format as PlannedAlarm.fingerprint in Dart.
        val parts = alarm.fingerprint.split('|')
        val sound = parts.getOrElse(1) { "" }
        val tag = parts.getOrElse(4) { "" }
        val next = alarm.copyWith(
            id = alarm.dayPrefix + StoredAlarm.SNOOZE_CODE,
            fireAt = until,
            fingerprint = "$until|$sound|${alarm.vibrate}|strong|$tag",
        )
        next.json.put("intensity", "strong")
        try {
            AlarmScheduler(context).schedule(next)
        } catch (e: AlarmFailure) {
            return false
        }
        store.countSnooze(alarm.dayPrefix)
        store.record("snoozed", alarm.id, mapOf("until" to until))
        RingService.stop(context)
        return true
    }

    private fun finishDay(context: Context, alarm: StoredAlarm, event: String) {
        AlarmStore(context).record(event, alarm.id)
        AlarmScheduler(context).cancelDay(alarm.dayPrefix)
        RingService.stop(context)
    }
}
