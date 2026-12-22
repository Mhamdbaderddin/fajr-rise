package com.fajrrise.fajr_rise.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import androidx.core.app.NotificationCompat
import java.io.File

object RingNotification {
    const val ID = 1
    private const val CHANNEL = "fajr_alarm"

    fun build(context: Context, alarm: StoredAlarm): Notification {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL, alarm.label("channel").ifEmpty { "Fajr alarm" },
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                // RingService plays the sound, so it can grow louder.
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
        )
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, AlarmActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        return NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(alarm.label("title"))
            .setContentText(alarm.label("tapToOpen"))
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            // Android 12+ may otherwise hold it back, and the alarm screen with
            // it, for up to 10 seconds.
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(open)
            // Without full-screen access Android shows a heads-up banner instead.
            .setFullScreenIntent(open, true)
            .build()
    }

    fun show(context: Context, alarm: StoredAlarm) =
        context.getSystemService(NotificationManager::class.java)
            .notify(ID, build(context, alarm))
}

/** Rings until the user scans, snoozes or uses the emergency option. */
class RingService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var volumeToRestore: Int? = null
    private lateinit var audio: AudioManager

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val alarm = AlarmStore(this).ringing
        if (alarm == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        val notification = RingNotification.build(this, alarm)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                RingNotification.ID, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED
            )
        } else {
            startForeground(RingNotification.ID, notification)
        }
        ring(alarm)
        // Sticky: if Android kills the process, ringing resumes.
        return START_STICKY
    }

    private fun ring(alarm: StoredAlarm) {
        stopSound()
        audio = getSystemService(AudioManager::class.java)
        if (wakeLock == null) {
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FajrRise:ring")
                .apply { acquire(MAX_RING_MS + 60_000) }
        }
        ensureAudible()
        player = createPlayer(alarm)

        for (step in stepsFor(alarm.intensity)) {
            handler.postDelayed({
                player?.setVolume(step.volume, step.volume)
                if (step.vibrate && alarm.vibrate) vibrate()
            }, step.afterMs)
        }
        // Later alarms stay scheduled, so stopping here is not the last chance.
        handler.postDelayed({
            AlarmStore(this).record("timedOut", alarm.id)
            stop(this)
        }, MAX_RING_MS)
    }

    private class Step(val afterMs: Long, val volume: Float, val vibrate: Boolean)

    private fun stepsFor(intensity: String) = when (intensity) {
        "gentle" -> listOf(Step(0, 0.3f, false), Step(30_000, 0.5f, false), Step(60_000, 0.7f, true))
        "strong" -> listOf(Step(0, 1f, true))
        else -> listOf(Step(0, 0.4f, false), Step(30_000, 0.7f, false), Step(60_000, 1f, true))
    }

    /** A muted alarm volume would make the alarm silent; restored afterwards. */
    private fun ensureAudible() {
        val stream = AudioManager.STREAM_ALARM
        val minimum = (audio.getStreamMaxVolume(stream) + 1) / 2
        val current = audio.getStreamVolume(stream)
        if (current >= minimum) return
        try {
            audio.setStreamVolume(stream, minimum, 0)
            if (volumeToRestore == null) volumeToRestore = current
        } catch (e: SecurityException) {
            // Some Do Not Disturb setups forbid this. Vibration still runs.
        }
    }

    /** Tries the chosen sound, then the bundled one, then the phone's own. */
    private fun createPlayer(alarm: StoredAlarm): MediaPlayer? {
        val sources = listOfNotNull(
            alarm.soundFile?.let(::soundUri),
            soundUri("dawn.wav"),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
        )
        for ((index, uri) in sources.withIndex()) {
            val candidate = MediaPlayer()
            try {
                candidate.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                candidate.setDataSource(this, uri)
                candidate.isLooping = true
                candidate.prepare()
                candidate.start()
                if (index > 0) AlarmStore(this).record("soundFallback", alarm.id)
                return candidate
            } catch (e: Exception) {
                candidate.release()
            }
        }
        AlarmStore(this).record("noSound", alarm.id)
        vibrate()
        return null
    }

    private fun soundUri(file: String): Uri? {
        val custom = File(soundFolder(this), file)
        if (custom.isFile) return Uri.fromFile(custom)
        val id = resources.getIdentifier(file.substringBeforeLast('.'), "raw", packageName)
        return if (id == 0) null else Uri.parse("android.resource://$packageName/$id")
    }

    @Suppress("DEPRECATION")
    private fun vibrate() {
        val pattern = longArrayOf(0, 800, 500, 800, 1200)
        getSystemService(Vibrator::class.java).vibrate(
            VibrationEffect.createWaveform(pattern, 0),
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
        )
    }

    private fun stopSound() {
        handler.removeCallbacksAndMessages(null)
        player?.run {
            try { stop() } catch (e: IllegalStateException) { /* never started */ }
            release()
        }
        player = null
        getSystemService(Vibrator::class.java).cancel()
    }

    override fun onDestroy() {
        stopSound()
        volumeToRestore?.let {
            try { audio.setStreamVolume(AudioManager.STREAM_ALARM, it, 0) } catch (e: SecurityException) { }
        }
        wakeLock?.takeIf { it.isHeld }?.release()
        super.onDestroy()
    }

    companion object {
        const val MAX_RING_MS = 10 * 60_000L

        /** Readable before the first unlock, like the alarm data. */
        fun soundFolder(context: Context) =
            File(context.createDeviceProtectedStorageContext().filesDir, "sounds")

        fun stop(context: Context) {
            AlarmStore(context).ringing = null
            context.stopService(Intent(context, RingService::class.java))
            context.getSystemService(NotificationManager::class.java)
                .cancel(RingNotification.ID)
        }
    }
}
