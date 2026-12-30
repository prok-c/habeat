package io.github.prokc.habeat.reminder

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import java.util.GregorianCalendar
import org.json.JSONObject

/**
 * One card to come, as `lib/reminders/reminder_phone.dart` writes it. All the
 * choices are made there: this only shows it when it is time.
 */
class Reminder(val json: JSONObject) {
    /** Each kind has at most one card on the screen. */
    val kind: String = json.getString("kind")
    val day: String = json.getString("day")
    val color: String = json.getString("color")
    val title: String = json.getString("title")
    val line: String = json.getString("line")
    val detail = text("detail")
    val sprite = text("sprite")
    val button = text("button")
    val opens = text("opens")
    /** The quest its button ticks off. */
    val ticks = text("ticks")
    val canWait = json.getBoolean("canWait")
    val place: String = json.getString("place")

    val art: Bitmap? = text("art")?.let {
        val bytes = Base64.decode(it, Base64.DEFAULT)
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
    }

    /** When to show it, by the clock of wherever the phone is now. */
    val due: Long
        get() {
            if (json.has(LATER)) return json.getLong(LATER)
            return minute(json.getInt("minute"))
        }

    /** When its day is over, and it would ask about the wrong one. */
    val end get() = minute(24 * 60)

    private fun minute(ofDay: Int): Long {
        val (year, month, date) = day.split("-").map(String::toInt)
        return GregorianCalendar(year, month - 1, date, 0, ofDay).timeInMillis
    }

    private val planned = json.optInt("minute")

    /** Whether this is [other] in a newer plan, maybe with other words. */
    fun replaces(other: Reminder) = kind == other.kind && day == other.day

    /** Whether it also comes at the time that [other] was meant for. */
    fun isOnTimeOf(other: Reminder) = replaces(other) && planned == other.planned

    /** Put off for as long as [other] was, if it was. */
    fun putOffLike(other: Reminder) =
        if (other.json.has(LATER)) later(other.json.getLong(LATER)) else this

    fun later(time: Long) = Reminder(JSONObject(json.toString()).put(LATER, time))

    private fun text(key: String): String? = if (json.has(key)) json.getString(key) else null

    private companion object {
        const val LATER = "later"
    }
}
