package com.fajrrise.fajr_rise.alarm

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextClock
import android.widget.TextView

/**
 * The ringing screen, shown over the lock screen.
 *
 * It is native on purpose: it must appear at once, even right after a restart,
 * and must not depend on Flutter starting correctly.
 */
class AlarmActivity : Activity() {
    private lateinit var message: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreen()
        val alarm = AlarmStore(this).ringing ?: return finish()
        setContentView(buildView(alarm))
    }

    override fun onResume() {
        super.onResume()
        if (AlarmStore(this).ringing == null) finish()
    }

    @Suppress("DEPRECATION")
    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun buildView(alarm: StoredAlarm) = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER
        setBackgroundColor(NAVY)
        setPadding(dp(28), dp(48), dp(28), dp(48))
        layoutDirection =
            if (alarm.rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR

        addView(TextClock(context).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 72f)
            typeface = Typeface.create("sans-serif-light", Typeface.NORMAL)
            gravity = Gravity.CENTER
        })
        addView(text(alarm.label("title"), 24f, GOLD))
        message = text(alarm.label("subtitle"), 16f, Color.LTGRAY)
        addView(message)

        val primary =
            if (alarm.qrPayload != null) button(alarm.label("scan"), true) {
                startActivityForResult(
                    Intent(context, ScanActivity::class.java)
                        .putExtra(ScanActivity.HINT, alarm.label("scanHint"))
                        .putExtra(ScanActivity.NO_CAMERA, alarm.label("noCamera")),
                    SCAN
                )
            } else button(alarm.label("awake"), true) {
                RingActions.confirmWithoutQr(context)
                finish()
            }
        addView(primary)

        if (RingActions.canSnooze(context, alarm)) {
            addView(button(alarm.label("snooze"), false) {
                if (RingActions.snooze(context)) finish()
                else message.text = alarm.label("snoozeFailed")
            })
        }
        addView(button(alarm.label("emergency"), false) { askOverride(alarm) })
    }

    /** Two deliberate steps, so a half-asleep tap is not enough. */
    private fun askOverride(alarm: StoredAlarm) {
        fun ask(text: String, onYes: () -> Unit) = AlertDialog.Builder(this)
            .setMessage(text)
            .setPositiveButton(alarm.label("yes")) { _, _ -> onYes() }
            .setNegativeButton(alarm.label("no"), null)
            .show()
        ask(alarm.label("emergencyAsk")) {
            ask(alarm.label("emergencyConfirm")) {
                RingActions.override(this)
                finish()
            }
        }
    }

    @Deprecated("Activity result API needs a larger base class")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SCAN || resultCode != RESULT_OK) return
        val alarm = AlarmStore(this).ringing ?: return finish()
        if (RingActions.submitScan(this, data?.getStringExtra(ScanActivity.TEXT))) {
            // Opens the app on the morning routine; may ask for an unlock.
            packageManager.getLaunchIntentForPackage(packageName)?.let(::startActivity)
            finish()
        } else {
            message.text = alarm.label("wrongCode")
        }
    }

    /** Back must not hide the alarm while it is still ringing. */
    @Deprecated("Deliberately ignored")
    @Suppress("MissingSuperCall", "OVERRIDE_DEPRECATION")
    override fun onBackPressed() = Unit

    private fun text(value: String, size: Float, color: Int) = TextView(this).apply {
        text = value
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
        gravity = Gravity.CENTER
        setPadding(0, dp(8), 0, dp(8))
    }

    private fun button(label: String, primary: Boolean, onClick: () -> Unit) =
        Button(this).apply {
            text = label
            isAllCaps = false
            setTextSize(TypedValue.COMPLEX_UNIT_SP, if (primary) 20f else 16f)
            setTextColor(if (primary) NAVY else Color.WHITE)
            background = GradientDrawable().apply {
                cornerRadius = dp(28).toFloat()
                setColor(if (primary) GOLD else Color.TRANSPARENT)
                if (!primary) setStroke(dp(1), Color.GRAY)
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(if (primary) 64 else 52)
            ).apply { topMargin = dp(16) }
            setOnClickListener { onClick() }
        }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()

    private companion object {
        const val SCAN = 1
        val NAVY = Color.rgb(10, 20, 40)
        val GOLD = Color.rgb(212, 168, 84)
    }
}
