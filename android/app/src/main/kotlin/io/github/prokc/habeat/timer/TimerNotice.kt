package io.github.prokc.habeat.timer

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import io.github.prokc.habeat.MainActivity
import io.github.prokc.habeat.R
import io.github.prokc.habeat.draw.Card

/**
 * The timer outside the app: a notification while it runs, and an alert when
 * focus and the break are over. It works with the app closed, so it keeps its
 * own copy of the timer. Buttons take effect at once, and wait in the
 * [TimerStore] until the app has filed them.
 */
class TimerNotice(private val context: Context) {
    private val store = TimerStore(context)
    private val cards = TimerCards(context)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val alarms = context.getSystemService(AlarmManager::class.java)

    /** Shows what the app says is running now. */
    fun follow(timer: FocusTimer?, now: Long = System.currentTimeMillis()) {
        val before = store.timer
        // The app clears a finished timer, maybe just before the alarm goes off.
        if (timer == null && before != null) ring(before, now)
        set(timer, now)
    }

    /** Called by the alarms, and after the phone restarts. */
    fun refresh(now: Long = System.currentTimeMillis()) {
        store.timer?.let { ring(it, now) }
        update(now)
    }

    /** The person swiped the running timer away. It stays away until something changes. */
    fun dismiss() {
        store.dismissed = true
    }

    fun closeBreakOver() = notifications.cancel(BREAK_OVER_ID)

    /** A button on the notification. Returns whether it still made sense. */
    fun tap(action: String, startedAt: Long, now: Long = System.currentTimeMillis()): Boolean {
        val timer = store.timer
        if (action == START) {
            val last = store.last ?: return false
            notifications.cancel(BREAK_OVER_ID)
            if (timer != null && timer.phase(now) != Phase.OVER) return false
            val next = last.again(now)
            store.addTap(action, next, now)
            set(next, now)
            return true
        }
        if (timer == null || timer.startedAt != startedAt) return false
        val next = when (action) {
            PAUSE -> timer.pause(now)
            RESUME -> timer.resume(now)
            // Too late to skip a break that is over, or one that hasn't begun.
            SKIP_BREAK -> if (timer.phase(now) == Phase.REST) null else return false
            else -> return false
        }
        // The focus time may have run out while the finger was moving.
        if (action == PAUSE && timer.phase(now) != Phase.FOCUS) return false
        store.addTap(action, timer, now)
        set(next, now)
        return true
    }

    private fun set(timer: FocusTimer?, now: Long) {
        val before = store.timer
        if (timer?.startedAt != before?.startedAt) {
            // A phase that was over before the phone heard of this timer is no news.
            store.rung = timer?.phase(now) ?: Phase.FOCUS
            if (timer != null) {
                notifications.cancel(FOCUS_DONE_ID)
                notifications.cancel(BREAK_OVER_ID)
            }
        }
        if (timer == null || timer.pausedAt != before?.pausedAt || timer.startedAt != before?.startedAt) {
            store.dismissed = false
        }
        store.timer = timer
        if (timer != null) store.last = timer
        if (timer == null) notifications.cancel(FOCUS_DONE_ID)
        refresh(now)
    }

    /** Alerts when a phase has just ended. */
    private fun ring(timer: FocusTimer, now: Long) {
        val phase = timer.phase(now)
        if (phase <= store.rung) return
        store.rung = phase
        store.dismissed = false
        // After a phone was off for long, an alert would only confuse.
        val end = if (phase == Phase.OVER) timer.phaseEnd(now) else timer.phaseEnd(now) - timer.restMinutes * FocusTimer.MINUTE
        if (now - end > FocusTimer.MINUTE * 60) return
        if (phase == Phase.REST) {
            alert(FOCUS_DONE_ID, FOCUS_DONE, cards.focusDone(timer)) {
                addAction(button("Skip break", SKIP_BREAK, timer))
                if (Build.VERSION.SDK_INT >= 26) setTimeoutAfter(timer.left(now))
            }
        } else {
            notifications.cancel(FOCUS_DONE_ID)
            alert(BREAK_OVER_ID, BREAK_OVER, cards.breakOver()) {
                addAction(button("Start focus", START, timer))
                addAction(button("Done for today", DONE, timer))
            }
        }
    }

    private fun update(now: Long) {
        val timer = store.timer
        val phase = timer?.phase(now)
        val minute = alarm(TICK)
        val phaseEnd = alarm(PHASE_END)
        alarms.cancel(minute)
        alarms.cancel(phaseEnd)
        if (timer == null || phase == Phase.OVER) {
            // The service's own notification goes when the sound stops.
            if (TimerService.sound == null) notifications.cancel(RUNNING_ID)
            return
        }
        if (!store.dismissed || TimerService.sound != null) {
            notifications.notify(RUNNING_ID, running(now))
        }
        if (timer.pausedAt != null) return
        if (isExact) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, timer.phaseEnd(now), phaseEnd)
            // Doesn't wake the phone: nobody sees the minutes while it sleeps.
            if (!store.dismissed) alarms.setExact(AlarmManager.RTC, timer.nextMinute(now), minute)
        } else {
            // Late beats never. The log then burns in bigger steps.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, timer.phaseEnd(now), phaseEnd)
            if (!store.dismissed) alarms.set(AlarmManager.RTC, timer.nextMinute(now), minute)
        }
    }

    private val isExact get() = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

    /** The notification of the running timer. The [TimerService] needs one even without. */
    fun running(now: Long = System.currentTimeMillis()) =
        running(store.timer?.takeIf { it.phase(now) != Phase.OVER }, now)

    private fun running(timer: FocusTimer?, now: Long): Notification {
        channel(RUNNING, "Pomodoro timer", "Shown while the timer runs", null)
        val builder = builder(RUNNING)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setDeleteIntent(broadcast(DISMISS, 0))
            .setSubText(TimerService.sound)
        if (Build.VERSION.SDK_INT >= 31) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        if (timer == null) return builder.setContentTitle("Focus time").build()
        val isPaused = timer.pausedAt != null
        builder.setShowWhen(!isPaused)
        if (!isPaused) {
            builder.setWhen(timer.phaseEnd(now)).setUsesChronometer(true).setChronometerCountDown(true)
        }
        if (timer.phase(now) == Phase.REST) {
            builder.addAction(button("Skip break", SKIP_BREAK, timer))
        } else {
            builder.addAction(
                if (isPaused) button("Resume", RESUME, timer) else button("Pause", PAUSE, timer),
            )
            builder.addAction(action("Give up", open("giveUp")))
        }
        // On a lock screen that hides private things, the quest stays out.
        if (timer.quest != null) {
            builder.setVisibility(Notification.VISIBILITY_PRIVATE)
                .setPublicVersion(running(timer.copy(quest = null), now))
        }
        cards.running(timer, now, ticking = isExact).putInto(context, builder)
        return builder.build()
    }

    private fun alert(id: Int, kind: String, card: Card, more: Notification.Builder.() -> Unit) {
        val isFocus = kind == FOCUS_DONE
        val sound = Uri.parse("${ContentResolver.SCHEME_ANDROID_RESOURCE}://${context.packageName}/raw/$kind")
        // The names from before: Android keeps a channel's sound and the person's settings.
        channel(
            kind,
            if (isFocus) "Focus over" else "Break over",
            if (isFocus) "When a focus session is over" else "When a break is over",
            sound,
        )
        val builder = builder(kind).setAutoCancel(true).setCategory(Notification.CATEGORY_ALARM)
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            builder.setSound(sound).setPriority(Notification.PRIORITY_HIGH)
        }
        builder.more()
        card.putInto(context, builder)
        notifications.notify(id, builder.build())
    }

    private fun builder(channel: String): Notification.Builder {
        @Suppress("DEPRECATION")
        val builder =
            if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channel)
            else Notification.Builder(context)
        return builder
            .setSmallIcon(R.drawable.ic_stat_fire)
            .setColor(EMBER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open("focus"))
    }

    private fun channel(id: String, name: String, about: String, sound: Uri?) {
        if (Build.VERSION.SDK_INT < 26) return
        val importance =
            if (sound == null) NotificationManager.IMPORTANCE_LOW else NotificationManager.IMPORTANCE_HIGH
        notifications.createNotificationChannel(
            NotificationChannel(id, name, importance).apply {
                description = about
                setShowBadge(sound != null)
                if (sound != null) {
                    val use = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION).build()
                    setSound(sound, use)
                }
            },
        )
        // From when it was only shown with a background sound.
        notifications.deleteNotificationChannel("focus_sound")
    }

    private fun button(label: String, action: String, timer: FocusTimer) =
        action(label, broadcast(action, timer.startedAt))

    private fun action(label: String, intent: PendingIntent) =
        Notification.Action.Builder(null as Icon?, label, intent).build()

    private fun open(place: String) = MainActivity.open(context, place)

    private fun alarm(action: String) = broadcast(action, 0)

    private fun broadcast(action: String, startedAt: Long): PendingIntent =
        PendingIntent.getBroadcast(
            context, 0,
            Intent(context, TimerReceiver::class.java).setAction(action).putExtra(STARTED_AT, startedAt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    companion object {
        const val RUNNING_ID = 13
        private const val FOCUS_DONE_ID = 11
        private const val BREAK_OVER_ID = 12
        private const val EMBER = 0xFFFF8A2B.toInt()

        private const val RUNNING = "focus_timer"
        /** Each names a channel and its sound in `res/raw`. */
        private const val FOCUS_DONE = "focus_done"
        private const val BREAK_OVER = "break_over"

        const val STARTED_AT = "startedAt"
        const val TICK = "tick"
        const val PHASE_END = "phaseEnd"
        const val DISMISS = "dismiss"
        const val DONE = "done"

        // `FocusRepository.file` in lib/focus knows these too.
        const val START = "start"
        const val PAUSE = "pause"
        const val RESUME = "resume"
        const val SKIP_BREAK = "skipBreak"
    }
}
