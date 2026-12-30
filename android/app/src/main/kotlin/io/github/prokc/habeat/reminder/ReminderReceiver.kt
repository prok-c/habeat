package io.github.prokc.habeat.reminder

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.github.prokc.habeat.PhoneBridge
import org.json.JSONObject

/** Hears the alarm and the buttons of the cards, and the phone's clock changing. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notice = ReminderNotice(context)
        val reminder = intent.getStringExtra(ReminderNotice.REMINDER)?.let { Reminder(JSONObject(it)) }
        when {
            reminder == null -> notice.refresh()
            intent.action == ReminderNotice.LATER -> notice.later(reminder)
            else -> {
                notice.tick(reminder)
                PhoneBridge.tapped()
            }
        }
    }
}
