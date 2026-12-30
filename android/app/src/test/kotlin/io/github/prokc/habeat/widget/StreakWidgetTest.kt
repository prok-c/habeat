package io.github.prokc.habeat.widget

import android.app.AlarmManager
import android.app.Application
import android.appwidget.AppWidgetManager
import android.content.Context
import java.util.GregorianCalendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import io.github.prokc.habeat.R

/** On the oldest Android the app runs on, and on a recent one. */
@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [24, 36])
class StreakWidgetTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val store = StreakStore(context)

    private fun on(date: Int, hour: Int = 12) = GregorianCalendar(2027, 0, date, hour, 0).timeInMillis

    @Test
    fun `knows the fire on the days the app isn't opened`() {
        assertEquals(Fire(0, false), store.fire(on(4)))
        store.save("""{"from": "2027-01-04", "days": [[8, true], [8, false], [0, false]]}""")
        assertEquals(Fire(8, true), store.fire(on(4)))
        assertEquals(Fire(8, false), store.fire(on(5, hour = 0)))
        assertEquals(Fire(0, false), store.fire(on(6)))
        assertEquals(Fire(0, false), store.fire(on(30)))
        // The clock was set back.
        assertEquals(Fire(8, true), store.fire(on(3)))
    }

    @Test
    fun `is drawn, and again at midnight`() {
        val alarms = shadowOf(context.getSystemService(AlarmManager::class.java))
        StreakWidget.update(context, on(4))
        assertTrue(alarms.scheduledAlarms.isEmpty())

        val widgets = shadowOf(context.getSystemService(AppWidgetManager::class.java))
        val id = widgets.createWidget(StreakWidget::class.java, R.layout.widget_picture)
        store.save("""{"from": "2027-01-04", "days": [[8, true]]}""")
        StreakWidget.update(context, on(4))
        val view = widgets.getViewFor(id).findViewById<android.view.View>(R.id.widget_picture)
        assertEquals("Streak: 8 days. Opens your camp.", view.contentDescription)
        assertEquals(on(5, hour = 0) + 1000, alarms.scheduledAlarms.last().triggerAtMs / 1000 * 1000)
    }
}
