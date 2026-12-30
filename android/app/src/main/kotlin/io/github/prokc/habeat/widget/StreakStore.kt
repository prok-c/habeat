package io.github.prokc.habeat.widget

import android.content.Context
import java.util.Calendar
import java.util.GregorianCalendar
import org.json.JSONObject

/** The fire on one day. */
data class Fire(val streak: Int, val isFed: Boolean)

/**
 * What the app last said about the fire, for that day and the ones after it.
 * `lib/home_screen/streak_widget.dart` writes it.
 */
class StreakStore(context: Context) {
    private val prefs = context.getSharedPreferences("streak", Context.MODE_PRIVATE)

    fun save(json: String) = prefs.edit().putString("streak", json).apply()

    /** After the last day the app thought of, the fire stays as it was then. */
    fun fire(now: Long): Fire {
        val json = JSONObject(prefs.getString("streak", null) ?: return Fire(0, false))
        val (year, month, date) = json.getString("from").split("-").map(String::toInt)
        val days = json.getJSONArray("days")
        val day = GregorianCalendar(year, month - 1, date)
        var index = 0
        while (index < days.length() - 1) {
            day.add(Calendar.DATE, 1)
            if (day.timeInMillis > now) break
            index++
        }
        val fire = days.getJSONArray(index)
        return Fire(fire.getInt(0), fire.getBoolean(1))
    }
}
