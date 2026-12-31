package io.github.prokc.habeat.reminder

import android.app.AlarmManager
import android.app.Application
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import java.util.GregorianCalendar
import org.junit.Assert.assertEquals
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
class ReminderNoticeTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val notice = ReminderNotice(context)
    private val store = ReminderStore(context)
    private val shown = shadowOf(context.getSystemService(NotificationManager::class.java))
    private val alarms = shadowOf(context.getSystemService(AlarmManager::class.java))

    /** As `lib/reminders/reminder_phone.dart` writes it. */
    private val plan = """[
        {"kind": "morning", "day": "2027-01-04", "minute": 480, "color": "teal",
         "title": "Good morning!", "line": "Two quests today", "detail": "Gym and FRM",
         "sprite": "fox", "button": "See quests", "opens": "today", "canWait": true, "place": "today"},
        {"kind": "evening", "day": "2027-01-04", "minute": 1200, "color": "purple",
         "title": "One quest to go", "line": "Just Gym left",
         "sprite": "owl", "button": "Mark done", "ticks": "gym", "canWait": true, "place": "today"}
    ]"""

    @Before
    fun allowAlarms() = ShadowAlarmManager.setCanScheduleExactAlarms(true)

    private fun at(hour: Int, minute: Int = 0) =
        GregorianCalendar(2027, 0, 4, hour, minute).timeInMillis

    private val texts get() = shown.allNotifications
        .map { it.extras.getString(Notification.EXTRA_TITLE) }

    private val buttons get() = shown.allNotifications.single().actions.map { it.title.toString() }

    private val nextAlarm get() = alarms.scheduledAlarms.map { it.triggerAtMs }

    @Test
    fun `shows each card at its time`() {
        notice.follow(plan, at(7))
        assertTrue(texts.isEmpty())
        assertEquals(listOf(at(8)), nextAlarm)

        notice.refresh(at(8))
        assertEquals(listOf("Good morning! Two quests today Gym and FRM"), texts)
        assertEquals(listOf("See quests", "Later"), buttons)
        assertEquals(listOf(at(20)), nextAlarm)

        notice.refresh(at(20))
        assertEquals(2, texts.size)
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun `quests with their own times each have a card`() {
        fun card(minute: Int, title: String, ticks: String) =
            """{"kind": "at$minute", "day": "2027-01-04", "minute": $minute, "color": "teal",
             "title": "$title", "line": "Worth 5 XP", "sprite": "fox", "button": "Mark done",
             "ticks": "$ticks", "canWait": true, "place": "today"}"""
        notice.follow("[${card(540, "Read", "read")}, ${card(545, "Call", "tasks/a")}]", at(8))
        notice.refresh(at(9))
        notice.refresh(at(9, 5))
        assertEquals(2, texts.size)
        notice.tick(store.shown.last())
        assertEquals(listOf(mapOf("day" to "2027-01-04", "activityId" to "tasks/a")), store.takeTaps())
        assertEquals(listOf("Read Worth 5 XP"), texts)
        notice.clear()
        assertTrue(texts.isEmpty())
    }

    @Test
    fun `leaves out a card that comes hours late`() {
        notice.follow(plan, at(7))
        notice.refresh(at(12))
        assertTrue(texts.isEmpty())
        assertEquals(listOf(at(20)), nextAlarm)
    }

    @Test
    fun `brings a card back an hour later`() {
        notice.follow(plan, at(7))
        val card = store.plan.first()
        notice.refresh(at(8))
        notice.later(card, at(8, 5))
        assertTrue(texts.isEmpty())
        assertEquals(listOf(at(9, 5)), nextAlarm)
        notice.refresh(at(9, 5))
        assertEquals(1, texts.size)
        assertEquals(listOf(at(20)), nextAlarm)
    }

    @Test
    fun `can't wait past midnight`() {
        notice.follow(plan.replace("1200", "1390"), at(12))
        notice.refresh(at(23, 10))
        assertEquals(listOf("Mark done"), buttons)
    }

    @Test
    fun `keeps a ticked quest for the app`() {
        notice.follow(plan, at(12))
        val card = store.plan.last()
        notice.refresh(at(20))
        notice.tick(card)
        assertTrue(texts.isEmpty())
        assertEquals(listOf(mapOf("day" to "2027-01-04", "activityId" to "gym")), store.takeTaps())
        assertTrue(store.takeTaps().isEmpty())
    }

    @Test
    fun `a new plan takes the old cards away`() {
        notice.follow(plan, at(7))
        notice.refresh(at(8))
        notice.follow("[]", at(8, 1))
        assertTrue(texts.isEmpty())
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun `opening the app doesn't lose a card whose alarm is late`() {
        notice.follow(plan, at(7))
        notice.follow(plan, at(8, 5))
        assertEquals(listOf("Good morning! Two quests today Gym and FRM"), texts)
        // The app plans again with every change.
        notice.follow(plan, at(8, 6))
        assertEquals(1, texts.size)
    }

    @Test
    fun `a time that has passed starts tomorrow`() {
        notice.follow("[]", at(8, 55))
        notice.follow(plan, at(9))
        assertTrue(texts.isEmpty())
        assertEquals(listOf(at(20)), nextAlarm)
    }

    @Test
    fun `a card on the screen follows what gets done`() {
        notice.follow(plan, at(12))
        notice.refresh(at(20))
        notice.follow(plan.replace("Just Gym left", "Just FRM left"), at(20, 5))
        assertEquals(listOf("One quest to go Just FRM left"), texts)
        notice.follow("[]", at(20, 6))
        assertTrue(texts.isEmpty())
    }

    @Test
    fun `a card that was swiped away doesn't return`() {
        notice.follow(plan, at(7))
        notice.refresh(at(8))
        context.getSystemService(NotificationManager::class.java).cancelAll()
        notice.follow(plan.replace("Gym and FRM", "Gym"), at(8, 5))
        assertTrue(texts.isEmpty())
    }

    @Test
    fun `a card put off for later survives a new plan`() {
        notice.follow(plan, at(7))
        val card = store.plan.first()
        notice.refresh(at(8))
        notice.later(card, at(8, 5))
        notice.follow(plan, at(8, 10))
        assertTrue(texts.isEmpty())
        assertEquals(listOf(at(9, 5)), nextAlarm)
    }
}
