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

    /**
     * Takes a new plan, which still has the cards from earlier today. One of
     * those only shows if the old plan was waiting for it, because its alarm is
     * late, or if it is on the screen and has to change.
     */
    fun follow(plan: String, now: Long = System.currentTimeMillis()) {
        val cards = ReminderStore.parse(plan)
        val waiting = store.plan
        for (shown in store.shown.filter { isOnScreen(it) }) {
            val card = cards.find { it.replaces(shown) && it.due <= now }?.putOffLike(shown)
            if (card == null) notifications.cancel(idOf(shown))
            else if (card.json.toString() != shown.json.toString()) show(card, now, isQuiet = true)
        }
        store.plan = cards.mapNotNull { card ->
            val before = waiting.find(card::isOnTimeOf)
            if (before != null) card.putOffLike(before) else card.takeIf { it.due > now }
        }
        refresh(now)
    }

    /** Takes the cards off the screen, once one of them has opened the app. */
    fun clear() = store.shown.forEach { notifications.cancel(idOf(it)) }

    private fun isOnScreen(reminder: Reminder) =
        notifications.activeNotifications.any { it.id == idOf(reminder) }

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
        notifications.cancel(idOf(reminder))
        store.plan += reminder.later(now + HOUR)
        refresh(now)
    }

    /** Ticks off the card's quest. The app files it when it next hears of it. */
    fun tick(reminder: Reminder) {
        notifications.cancel(idOf(reminder))
        reminder.ticks?.let { store.addTap(reminder.day, it) }
    }

    private fun show(reminder: Reminder, now: Long, isQuiet: Boolean = false) {
        store.shown = store.shown.filter { it.kind != reminder.kind && isOnScreen(it) } + reminder
        notifications.makeChannel(
            CHANNEL, "Reminders", "At the times you set in the app", NotificationManager.IMPORTANCE_HIGH,
        )
        if (Build.VERSION.SDK_INT >= 26) {
            // From when they came without popping up, which was easy to miss.
            notifications.deleteNotificationChannel("reminders")
        }
        val id = idOf(reminder)
        // Phones that hide private things on the lock screen hide the quests.
        val builder = notice(context, CHANNEL, reminder.place)
            .setAutoCancel(true)
            .setOnlyAlertOnce(isQuiet)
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
        private const val CHANNEL = "reminder_cards"
        private const val HOUR = 3_600_000L
        private const val STALE = 3 * HOUR

        /** Of the notifications, by the names of `ReminderKind`. The timer has 11 to 13. */
        private val ids = mapOf("morning" to 21, "evening" to 22, "score" to 23)

        /** Quests with a time of their own are of the kind "at540", after the minute of the day. */
        private fun idOf(reminder: Reminder) =
            ids[reminder.kind] ?: (1000 + reminder.kind.removePrefix("at").toInt())

        const val REMINDER = "reminder"
        const val ALARM = "alarm"
        const val LATER = "later"
        const val TICK = "tick"
    }
}
