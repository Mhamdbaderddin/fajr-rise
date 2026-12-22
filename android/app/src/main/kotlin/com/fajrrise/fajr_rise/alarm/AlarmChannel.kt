package com.fajrrise.fajr_rise.alarm

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/** Connects Dart to the native alarm code. Contains no alarm logic itself. */
class AlarmChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val scheduler = AlarmScheduler(activity)
    private val store = AlarmStore(activity)
    private var waiting: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "fajrrise/alarm").setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "engine" -> result.success("androidAlarm")
                "signingExpiry", "takePendingChallenge" -> result.success(null)
                "events" -> result.success(store.events())
                "removeEvents" -> {
                    store.removeEvents(call.arguments as Int)
                    result.success(null)
                }
                "authorization" -> result.success(authorization())
                "requestAuthorization" -> requestAuthorization(result)
                "list" -> result.success(scheduler.registered().map {
                    mapOf("id" to it.id, "fingerprint" to it.fingerprint, "alerting" to false)
                })
                "schedule" -> {
                    scheduler.schedule(StoredAlarm(JSONObject(call.arguments as Map<*, *>)))
                    result.success(null)
                }
                "cancel" -> {
                    scheduler.cancel(call.arguments as String)
                    result.success(null)
                }
                "isRinging" -> result.success(store.ringing != null)
                "openRinging" -> {
                    activity.startActivity(Intent(activity, AlarmActivity::class.java))
                    result.success(null)
                }
                "diagnostics" -> result.success(diagnostics())
                "openSettings" -> {
                    openSettings(call.arguments as String)
                    result.success(null)
                }
                "scan" -> scan(call, result)
                "locate" -> locate(result)
                "setReminders" -> {
                    @Suppress("UNCHECKED_CAST")
                    Reminders.replaceAll(activity, call.arguments as List<Map<String, Any>>)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: AlarmFailure) {
            result.error(e.code, null, null)
        } catch (e: Exception) {
            result.error("SYSTEM_ERROR", e.toString(), null)
        }
    }

    private fun authorization() =
        if (scheduler.canScheduleExact() && notificationsOn()) "authorized" else "denied"

    private fun notificationsOn() =
        activity.getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun requestAuthorization(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !notificationsOn()) {
            if (!claim(result)) return
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATIONS
            )
            return
        }
        if (!scheduler.canScheduleExact()) openSettings("exactAlarm")
        result.success(authorization())
    }

    private fun diagnostics(): Map<String, Any> {
        val notifications = activity.getSystemService(NotificationManager::class.java)
        val audio = activity.getSystemService(AudioManager::class.java)
        val power = activity.getSystemService(PowerManager::class.java)
        return mapOf(
            "exactAlarm" to scheduler.canScheduleExact(),
            "notifications" to notificationsOn(),
            "fullScreen" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
                notifications.canUseFullScreenIntent()),
            "battery" to power.isIgnoringBatteryOptimizations(activity.packageName),
            "alarmVolume" to (audio.getStreamVolume(AudioManager.STREAM_ALARM) > 0),
            "camera" to granted(Manifest.permission.CAMERA),
        )
    }

    private fun openSettings(which: String) {
        val app = Uri.parse("package:${activity.packageName}")
        val intent = when {
            which == "exactAlarm" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, app)
            which == "fullScreen" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE ->
                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, app)
            which == "notifications" ->
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            which == "battery" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            which == "alarmVolume" -> Intent(Settings.ACTION_SOUND_SETTINGS)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
        }
        activity.startActivity(intent)
    }

    @Suppress("DEPRECATION")
    private fun scan(call: MethodCall, result: MethodChannel.Result) {
        if (!claim(result)) return
        activity.startActivityForResult(
            Intent(activity, ScanActivity::class.java)
                .putExtra(ScanActivity.HINT, call.argument<String>("hint"))
                .putExtra(ScanActivity.NO_CAMERA, call.argument<String>("noCamera")),
            SCAN
        )
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SCAN) return false
        val text = data?.getStringExtra(ScanActivity.TEXT)
        release()?.success(if (resultCode == Activity.RESULT_OK) text else null)
        return true
    }

    fun onPermissionResult(requestCode: Int, results: IntArray): Boolean {
        when (requestCode) {
            NOTIFICATIONS -> release()?.success(authorization())
            LOCATION -> release()?.let {
                if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) currentPlace(it)
                else it.error("LOCATION_DENIED", null, null)
            }
            else -> return false
        }
        return true
    }

    private fun locate(result: MethodChannel.Result) {
        if (granted(Manifest.permission.ACCESS_COARSE_LOCATION)) return currentPlace(result)
        if (!claim(result)) return
        activity.requestPermissions(
            arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), LOCATION
        )
    }

    /** One approximate reading. The location is never followed over time. */
    @SuppressLint("MissingPermission")
    private fun currentPlace(result: MethodChannel.Result) {
        val manager = activity.getSystemService(LocationManager::class.java)
        val provider = listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)
            .firstOrNull { it in manager.allProviders && manager.isProviderEnabled(it) }
            ?: return result.error("LOCATION_OFF", null, null)
        val cancel = CancellationSignal()
        var answered = false
        fun answer(latitude: Double?, longitude: Double?) {
            if (answered) return
            answered = true
            cancel.cancel()
            if (latitude == null || longitude == null) {
                result.error("LOCATION_UNAVAILABLE", null, null)
            } else result.success(mapOf("latitude" to latitude, "longitude" to longitude))
        }
        LocationManagerCompat.getCurrentLocation(
            manager, provider, cancel, ContextCompat.getMainExecutor(activity)
        ) { answer(it?.latitude, it?.longitude) }
        Handler(Looper.getMainLooper()).postDelayed({ answer(null, null) }, 30_000)
    }

    private fun granted(permission: String) =
        activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    /** Only one screen or permission question can be open at a time. */
    private fun claim(result: MethodChannel.Result): Boolean {
        if (waiting != null) {
            result.error("BUSY", null, null)
            return false
        }
        waiting = result
        return true
    }

    private fun release() = waiting.also { waiting = null }

    private companion object {
        const val SCAN = 71
        const val NOTIFICATIONS = 72
        const val LOCATION = 73
    }
}
