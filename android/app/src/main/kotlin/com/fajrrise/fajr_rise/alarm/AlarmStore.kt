package com.fajrrise.fajr_rise.alarm

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/** One scheduled alarm, with everything needed to ring without Flutter. */
class StoredAlarm(val json: JSONObject) {
    val id: String get() = json.getString("id").lowercase()
    val fireAt: Long get() = json.getLong("fireAt")
    val fingerprint: String get() = json.getString("fingerprint")
    val soundFile: String? get() = json.optString("soundFile").ifEmpty { null }
    val vibrate: Boolean get() = json.optBoolean("vibrate", true)
    val intensity: String get() = json.optString("intensity", "progressive")
    val snoozeMinutes: Int get() = json.optInt("snoozeMinutes", 5)

    /** Null when the user switched the QR challenge off. */
    val qrPayload: String? get() = json.optString("qrPayload").ifEmpty { null }
    val rtl: Boolean get() = json.optBoolean("rtl", false)

    /** All alarms of one morning share this part of the ID. */
    val dayPrefix: String get() = dayPrefixOf(id)

    /** Text already translated by the app into the language the user chose. */
    fun label(key: String): String =
        json.optJSONObject("labels")?.optString(key).orEmpty()

    fun copyWith(id: String, fireAt: Long, fingerprint: String) = StoredAlarm(
        JSONObject(json.toString())
            .put("id", id).put("fireAt", fireAt).put("fingerprint", fingerprint)
    )

    companion object {
        const val SNOOZE_CODE = "0004"
        fun dayPrefixOf(id: String) = id.lowercase().take(32)
    }
}

/**
 * Lives in device-protected storage, so alarms still ring when the phone
 * restarted overnight and has not been unlocked yet.
 */
class AlarmStore(context: Context) {
    private val prefs: SharedPreferences = context
        .createDeviceProtectedStorageContext()
        .getSharedPreferences("alarms", Context.MODE_PRIVATE)

    fun alarms(): List<StoredAlarm> = synchronized(lock) {
        val all = JSONObject(prefs.getString("alarms", "{}")!!)
        all.keys().asSequence().map { StoredAlarm(all.getJSONObject(it)) }
            .sortedBy { it.fireAt }.toList()
    }

    fun find(id: String): StoredAlarm? = alarms().find { it.id == id.lowercase() }

    fun put(alarm: StoredAlarm) = editAlarms { it.put(alarm.id, alarm.json) }

    fun remove(id: String) = editAlarms { it.remove(id.lowercase()) }

    private fun editAlarms(change: (JSONObject) -> Unit) = synchronized(lock) {
        val all = JSONObject(prefs.getString("alarms", "{}")!!)
        change(all)
        // commit(), not apply(): the process may end right after ringing starts.
        prefs.edit().putString("alarms", all.toString()).commit()
        Unit
    }

    /** The alarm that is ringing now, kept so the service can survive a restart. */
    var ringing: StoredAlarm?
        get() = prefs.getString("ringing", null)?.let { StoredAlarm(JSONObject(it)) }
        set(value) {
            prefs.edit().putString("ringing", value?.json?.toString()).commit()
        }

    fun snoozeCount(dayPrefix: String): Int =
        if (prefs.getString("snoozeDay", null) == dayPrefix) prefs.getInt("snoozes", 0) else 0

    fun countSnooze(dayPrefix: String) {
        val next = snoozeCount(dayPrefix) + 1
        prefs.edit().putString("snoozeDay", dayPrefix).putInt("snoozes", next).commit()
    }

    fun record(type: String, alarmId: String, extra: Map<String, Any> = emptyMap()) =
        synchronized(lock) {
            val events = JSONArray(prefs.getString("events", "[]"))
            val event = JSONObject().put("type", type).put("alarmId", alarmId.lowercase())
                .put("at", System.currentTimeMillis())
            extra.forEach { (key, value) -> event.put(key, value) }
            events.put(event)
            prefs.edit().putString("events", events.toString()).commit()
            Unit
        }

    fun events(): List<Map<String, Any>> = synchronized(lock) {
        val events = JSONArray(prefs.getString("events", "[]"))
        (0 until events.length()).map { i ->
            val event = events.getJSONObject(i)
            event.keys().asSequence().associateWith { event.get(it) }
        }
    }

    /** Called only after Dart has saved the first [count] events. */
    fun removeEvents(count: Int) = synchronized(lock) {
        val events = JSONArray(prefs.getString("events", "[]"))
        val rest = JSONArray()
        for (i in count.coerceAtLeast(0) until events.length()) rest.put(events.get(i))
        prefs.edit().putString("events", rest.toString()).commit()
        Unit
    }

    private companion object {
        val lock = Any()
    }
}
