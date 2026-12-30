package io.github.prokc.habeat.timer

import android.app.AlarmManager
import android.app.Application
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import io.github.prokc.habeat.timer.FocusTimer.Companion.MINUTE
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

/** On the oldest Android the app runs on, and on a recent one. */
@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [24, 36])
class TimerNoticeTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val notice = TimerNotice(context)
    private val store = TimerStore(context)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val shown = shadowOf(notifications)
    private val alarms = shadowOf(context.getSystemService(AlarmManager::class.java))

    private val start = System.currentTimeMillis()
    private val timer = FocusTimer(start, focusMinutes = 25, restMinutes = 5, quest = "LeetCode")

    @Before
    fun allowAlarms() = ShadowAlarmManager.setCanScheduleExactAlarms(true)

    private fun at(minute: Int) = start + minute * MINUTE

    private val texts get() = shown.allNotifications
        .map { it.extras.getString(Notification.EXTRA_TITLE) }.toSet()

    private fun buttons(title: String) = shown.allNotifications
        .single { it.extras.getString(Notification.EXTRA_TITLE) == title }
        .actions.map { it.title.toString() }

    @Test
    fun `burns down every minute and rings when focus is over`() {
        notice.follow(timer, at(0))
        assertEquals(setOf("25 min left, LeetCode"), texts)
        assertEquals(listOf("Pause", "Give up"), buttons("25 min left, LeetCode"))
        assertEquals(setOf(at(1), at(25)), alarms.scheduledAlarms.map { it.triggerAtMs }.toSet())

        notice.refresh(at(10))
        assertEquals(setOf("15 min left, LeetCode"), texts)

        notice.refresh(at(25))
        assertEquals(setOf("5 min of break, Go for a run", "Focus done! +2 XP"), texts)

        notice.refresh(at(30))
        assertEquals(setOf("Break over. Ready for the next session?"), texts)
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun `keeps the quest off a lock screen that hides private things`() {
        notice.follow(timer, at(0))
        val open = shown.allNotifications.single().publicVersion
        assertEquals("25 min left, Focus time", open.extras.getString(Notification.EXTRA_TITLE))
    }

    @Test
    fun `a phase rings once`() {
        notice.follow(timer, at(0))
        notice.refresh(at(25))
        notifications.cancelAll()
        notice.refresh(at(26))
        notice.follow(timer, at(27))
        assertEquals(setOf("3 min of break, Go for a run"), texts)
    }

    @Test
    fun `rings even if the app clears the timer first`() {
        notice.follow(timer, at(0))
        notice.follow(null, at(30))
        assertEquals(setOf("Break over. Ready for the next session?"), texts)
    }

    @Test
    fun `says nothing about a timer that ended long ago`() {
        notice.follow(timer, at(0))
        notice.refresh(at(300))
        assertTrue(texts.isEmpty())
    }

    @Test
    fun `giving up takes it away without ringing`() {
        notice.follow(timer, at(0))
        notice.follow(null, at(10))
        assertTrue(texts.isEmpty())
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun `buttons work at once and wait for the app`() {
        notice.follow(timer, at(0))
        assertTrue(notice.tap(TimerNotice.PAUSE, start, at(5)))
        assertEquals(setOf("20 min left, Paused"), texts)
        assertEquals(listOf("Resume", "Give up"), buttons("20 min left, Paused"))
        assertTrue(alarms.scheduledAlarms.isEmpty())

        assertTrue(notice.tap(TimerNotice.RESUME, start, at(8)))
        assertEquals(setOf("20 min left, LeetCode"), texts)
        // Focus now ends at 28.
        notice.refresh(at(28))
        assertTrue(notice.tap(TimerNotice.SKIP_BREAK, start, at(29)))
        assertTrue(texts.isEmpty())

        val taps = store.takeTaps()
        assertEquals(listOf("pause", "resume", "skipBreak"), taps.map { it["action"] })
        assertEquals(listOf(at(5), at(8), at(29)), taps.map { it["at"] })
        assertTrue(store.takeTaps().isEmpty())
    }

    @Test
    fun `starts another one like the last`() {
        notice.follow(timer, at(0))
        notice.follow(null, at(30))
        assertTrue(notice.tap(TimerNotice.START, start, at(40)))
        assertEquals(setOf("25 min left, LeetCode"), texts)
        assertEquals(at(40), store.timer?.startedAt)
        // A second tap doesn't start it over.
        assertFalse(notice.tap(TimerNotice.START, start, at(41)))
        assertEquals(at(40), store.timer?.startedAt)
    }

    @Test
    fun `ignores buttons that come too late`() {
        notice.follow(timer, at(0))
        assertFalse(notice.tap(TimerNotice.SKIP_BREAK, start, at(5)))
        assertFalse(notice.tap(TimerNotice.PAUSE, start, at(25)))
        assertFalse(notice.tap(TimerNotice.PAUSE, start - 1, at(5)))
        assertTrue(store.takeTaps().isEmpty())
    }

    @Test
    fun `stays away after a swipe until the next phase`() {
        notice.follow(timer, at(0))
        notifications.cancelAll()
        notice.dismiss()
        notice.refresh(at(1))
        assertTrue(texts.isEmpty())
        notice.refresh(at(25))
        assertEquals(setOf("5 min of break, Go for a run", "Focus done! +2 XP"), texts)
    }

    @Test
    @Config(sdk = [36])
    fun `lets the phone count when it may not redraw on time`() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        notice.follow(timer, at(0))
        assertEquals(setOf("Focus, LeetCode"), texts)
    }
}
