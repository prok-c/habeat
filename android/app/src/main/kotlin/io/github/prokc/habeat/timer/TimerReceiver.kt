package io.github.prokc.habeat.timer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.github.prokc.habeat.PhoneBridge

/** Hears the timer's alarms and buttons, and the phone starting. */
class TimerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notice = TimerNotice(context)
        when (val action = intent.action) {
            TimerNotice.DISMISS -> notice.dismiss()
            TimerNotice.DONE -> notice.closeBreakOver()
            TimerNotice.START, TimerNotice.PAUSE, TimerNotice.RESUME, TimerNotice.SKIP_BREAK -> {
                if (notice.tap(action, intent.getLongExtra(TimerNotice.STARTED_AT, 0))) {
                    PhoneBridge.tapped()
                }
            }
            // An alarm, or the phone or the app is new.
            else -> notice.refresh()
        }
    }
}
