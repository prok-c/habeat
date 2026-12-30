package io.github.prokc.habeat.reminder

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** The cards to come, and the quests ticked off on cards while the app was closed. */
class ReminderStore(context: Context) {
    private val prefs = context.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    var plan: List<Reminder>
        get() = parse(prefs.getString("plan", null) ?: "[]")
        set(value) = prefs.edit().putString("plan", JSONArray(value.map { it.json }).toString()).apply()

    /** The cards that were shown last, one of each kind. They may be gone from the screen. */
    var shown: List<Reminder>
        get() = parse(prefs.getString("shown", null) ?: "[]")
        set(value) = prefs.edit().putString("shown", JSONArray(value.map { it.json }).toString()).apply()

    fun addTap(day: String, activityId: String) {
        val taps = JSONArray(prefs.getString("taps", null) ?: "[]")
        taps.put(JSONObject().put("day", day).put("activityId", activityId))
        prefs.edit().putString("taps", taps.toString()).apply()
    }

    fun takeTaps(): List<Map<String, String>> {
        val taps = JSONArray(prefs.getString("taps", null) ?: "[]")
        prefs.edit().remove("taps").apply()
        return List(taps.length()) { i ->
            val tap = taps.getJSONObject(i)
            mapOf("day" to tap.getString("day"), "activityId" to tap.getString("activityId"))
        }
    }

    companion object {
        fun parse(json: String): List<Reminder> {
            val cards = JSONArray(json)
            return List(cards.length()) { Reminder(cards.getJSONObject(it)) }
        }
    }
}
