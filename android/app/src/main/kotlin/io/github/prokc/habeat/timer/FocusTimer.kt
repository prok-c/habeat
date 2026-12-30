package io.github.prokc.habeat.timer

enum class Phase { FOCUS, REST, OVER }

/**
 * The running Pomodoro, as the notification knows it. It follows the rules of
 * `FocusRun` in `lib/focus/focus_models.dart`, because the app may be closed
 * when a phase ends or a button is tapped. All times are in milliseconds.
 */
data class FocusTimer(
    val startedAt: Long,
    val focusMinutes: Int,
    val restMinutes: Int,
    val pausedAt: Long? = null,
    val paused: Long = 0,
    val activityId: String? = null,
    val quest: String? = null,
) {
    private val focus get() = focusMinutes * MINUTE
    private val total get() = (focusMinutes + restMinutes) * MINUTE

    val xp get() = focusMinutes * 2 / 25

    private fun elapsed(now: Long) = maxOf(0, (pausedAt ?: now) - startedAt - paused)

    fun phase(now: Long) = when {
        elapsed(now) < focus -> Phase.FOCUS
        elapsed(now) < total -> Phase.REST
        else -> Phase.OVER
    }

    /** When the current phase ends, if it isn't paused again. */
    fun phaseEnd(now: Long) =
        startedAt + paused + if (phase(now) == Phase.FOCUS) focus else total

    fun left(now: Long) = when (phase(now)) {
        Phase.FOCUS -> focus - elapsed(now)
        Phase.REST -> total - elapsed(now)
        Phase.OVER -> 0
    }

    /** Rounded up, so it starts at the full time and never says 0. */
    fun minutesLeft(now: Long) = ((left(now) + MINUTE - 1) / MINUTE).toInt()

    /** How much of the current phase is done, from 0 to 1. */
    fun progress(now: Long): Float {
        val length = if (phase(now) == Phase.FOCUS) focus else total - focus
        return 1 - left(now).toFloat() / length
    }

    /** When [minutesLeft] changes next. */
    fun nextMinute(now: Long) = now + (left(now) - 1) % MINUTE + 1

    fun pause(now: Long) = if (pausedAt == null) copy(pausedAt = now) else this

    fun resume(now: Long) =
        if (pausedAt == null) this else copy(paused = paused + now - pausedAt, pausedAt = null)

    fun again(now: Long) = copy(startedAt = now, pausedAt = null, paused = 0)

    companion object {
        const val MINUTE = 60_000L
    }
}
