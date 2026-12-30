package io.github.prokc.habeat.timer

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** What the notification has to remember while the app is closed. */
class TimerStore(context: Context) {
    private val prefs = context.getSharedPreferences("timer", Context.MODE_PRIVATE)

    var timer: FocusTimer?
        get() = prefs.getString("timer", null)?.let { fromJson(JSONObject(it)) }
        set(value) = put("timer", value?.let(::toJson)?.toString())

    /** The timer before, for starting another one like it. */
    var last: FocusTimer?
        get() = prefs.getString("last", null)?.let { fromJson(JSONObject(it)) }
        set(value) = put("last", value?.let(::toJson)?.toString())

    /** The last phase that rang, so that none rings twice. */
    var rung: Phase
        get() = Phase.valueOf(prefs.getString("rung", null) ?: Phase.FOCUS.name)
        set(value) = put("rung", value.name)

    /** Whether the person swiped the notification away. */
    var dismissed: Boolean
        get() = prefs.getBoolean("dismissed", false)
        set(value) = prefs.edit().putBoolean("dismissed", value).apply()

    /** Adds a tapped button, for the app to file in the records. */
    fun addTap(action: String, timer: FocusTimer, now: Long) {
        val taps = JSONArray(prefs.getString("taps", null) ?: "[]")
        taps.put(toJson(timer).put("action", action).put("at", now))
        put("taps", taps.toString())
    }

    fun takeTaps(): List<Map<String, Any?>> {
        val taps = JSONArray(prefs.getString("taps", null) ?: "[]")
        put("taps", null)
        return List(taps.length()) { i ->
            val tap = taps.getJSONObject(i)
            tap.keys().asSequence().associateWith { tap.get(it) }
        }
    }

    private fun put(key: String, value: String?) = prefs.edit().putString(key, value).apply()

    private fun toJson(timer: FocusTimer) = JSONObject()
        .put("startedAt", timer.startedAt)
        .put("focus", timer.focusMinutes)
        .put("rest", timer.restMinutes)
        .put("paused", timer.paused)
        // Empty values are left out.
        .putOpt("pausedAt", timer.pausedAt)
        .putOpt("activityId", timer.activityId)
        .putOpt("quest", timer.quest)

    private fun fromJson(json: JSONObject) = FocusTimer(
        startedAt = json.getLong("startedAt"),
        focusMinutes = json.getInt("focus"),
        restMinutes = json.getInt("rest"),
        paused = json.getLong("paused"),
        pausedAt = if (json.has("pausedAt")) json.getLong("pausedAt") else null,
        activityId = if (json.has("activityId")) json.getString("activityId") else null,
        quest = if (json.has("quest")) json.getString("quest") else null,
    )
}
