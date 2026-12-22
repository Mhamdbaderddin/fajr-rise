package com.fajrrise.fajr_rise.alarm

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject

/**
 * Lets tool/emulator_test.sh drive the real alarm code from outside the app.
 * It exists only in debug builds and is never part of a released app.
 */
class DebugReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val store = AlarmStore(context)
        val scheduler = AlarmScheduler(context)
        val outcome = try {
            when (intent.action) {
                "schedule" -> {
                    val at = System.currentTimeMillis() + intent.getIntExtra("seconds", 30) * 1000L
                    val labels = JSONObject()
                    for (key in listOf("title", "subtitle", "channel", "tapToOpen", "scan",
                        "snooze", "emergency")) labels.put(key, "Test $key")
                    scheduler.schedule(StoredAlarm(JSONObject()
                        .put("id", DAY + intent.getStringExtra("kind"))
                        .put("fireAt", at)
                        .put("fingerprint", "$at|dawn|true|progressive|test")
                        .put("soundFile", "dawn.wav").put("vibrate", true)
                        .put("intensity", "progressive").put("snoozeMinutes", 1)
                        .put("qrPayload", CODE).put("rtl", false).put("labels", labels)))
                    "ok"
                }
                "scan" -> RingActions.submitScan(context, intent.getStringExtra("text")).toString()
                "snooze" -> RingActions.snooze(context).toString()
                "clear" -> {
                    scheduler.cancelDay(DAY)
                    RingService.stop(context)
                    store.removeEvents(Int.MAX_VALUE)
                    "ok"
                }
                else -> "ok"
            }
        } catch (e: AlarmFailure) {
            e.code
        }
        val events = JSONArray()
        for (event in store.events()) events.put(event["type"])
        // Single quotes keep the reply easy to read in the shell.
        resultData = JSONObject()
            .put("outcome", outcome)
            .put("ringing", store.ringing?.id?.takeLast(4) ?: "none")
            .put("registered", scheduler.registered().joinToString(",") { it.id.takeLast(4) })
            .put("exact", scheduler.canScheduleExact())
            .put("notifications", context.getSystemService(NotificationManager::class.java)
                .areNotificationsEnabled())
            .put("events", events)
            .put("lateMs", lateness(store))
            .toString().replace('"', '\'')
    }

    /** How long after its planned time the last alarm fired. */
    private fun lateness(store: AlarmStore): Long {
        val fired = store.events().lastOrNull { it["type"] == "fired" } ?: return -1
        val alarm = store.ringing ?: return -1
        return (fired["at"] as Long) - alarm.fireAt
    }

    private companion object {
        const val DAY = "f4a14153-0000-4000-8000-20000101"
        const val CODE = "fajrrise:v1:emulator-test"
    }
}
