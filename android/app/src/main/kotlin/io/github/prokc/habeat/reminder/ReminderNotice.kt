package io.github.prokc.habeat.reminder

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import io.github.prokc.habeat.MainActivity
import io.github.prokc.habeat.makeChannel
import io.github.prokc.habeat.notice
import io.github.prokc.habeat.noticeButton

/** Shows the cards at their time, one alarm after another. */
class ReminderNotice(private val context: Context) {
    private val store = ReminderStore(context)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val alarms = context.getSystemService(AlarmManager::class.java)

    /** Takes a new plan. What is on the screen was made for the old one. */
    fun follow(plan: String, now: Long = System.currentTimeMillis()) {
        ids.values.forEach(notifications::cancel)
        store.plan = ReminderStore.parse(plan)
        refresh(now)
    }

    /** Shows what is due, and sets the alarm for what comes next. */
    fun refresh(now: Long = System.currentTimeMillis()) {
        val (due, coming) = store.plan.partition { it.due <= now }
        // After the phone was off for long, a morning card would only confuse.
        due.filter { now - it.due < STALE }.forEach { show(it, now) }
        if (due.isNotEmpty()) store.plan = coming

        val alarm = broadcast(ALARM, 0)
        alarms.cancel(alarm)
        val next = coming.minOfOrNull { it.due } ?: return
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, alarm)
        } else {
            // A little late is fine.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, alarm)
        }
    }

    /** Brings the card back in an hour. */
    fun later(reminder: Reminder, now: Long = System.currentTimeMillis()) {
        notifications.cancel(ids.getValue(reminder.kind))
        store.plan += reminder.later(now + HOUR)
        refresh(now)
    }

    /** Ticks off the card's quest. The app files it when it next hears of it. */
    fun tick(reminder: Reminder) {
        notifications.cancel(ids.getValue(reminder.kind))
        reminder.ticks?.let { store.addTap(reminder.day, it) }
    }

    private fun show(reminder: Reminder, now: Long) {
        notifications.makeChannel(
            CHANNEL, "Reminders", "At the times you set in the app", NotificationManager.IMPORTANCE_DEFAULT,
        )
        val id = ids.getValue(reminder.kind)
        // Phones that hide private things on the lock screen hide the quests.
        val builder = notice(context, CHANNEL, reminder.place)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
        if (reminder.button != null) {
            val tap =
                if (reminder.ticks != null) broadcast(TICK, id, reminder)
                else MainActivity.open(context, reminder.opens ?: reminder.place)
            builder.addAction(noticeButton(reminder.button, tap))
        }
        if (reminder.canWait && now + HOUR < reminder.end) {
            builder.addAction(noticeButton("Later", broadcast(LATER, id, reminder)))
        }
        reminderCard(context, reminder).putInto(context, builder)
        notifications.notify(id, builder.build())
    }

    private fun broadcast(action: String, id: Int, reminder: Reminder? = null): PendingIntent =
        PendingIntent.getBroadcast(
            context, id,
            Intent(context, ReminderReceiver::class.java).setAction(action)
                .putExtra(REMINDER, reminder?.json?.toString()),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    companion object {
        private const val CHANNEL = "reminders"
        private const val HOUR = 3_600_000L
        private const val STALE = 3 * HOUR

        /** Of the notifications, by the names of `ReminderKind`. The timer has 11 to 13. */
        private val ids = mapOf("morning" to 21, "evening" to 22, "score" to 23)

        const val REMINDER = "reminder"
        const val ALARM = "alarm"
        const val LATER = "later"
        const val TICK = "tick"
    }
}
