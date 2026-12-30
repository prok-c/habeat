package io.github.prokc.habeat.timer

import io.github.prokc.habeat.timer.FocusTimer.Companion.MINUTE
import org.junit.Assert.assertEquals
import org.junit.Test

class FocusTimerTest {
    private val timer = FocusTimer(startedAt = 0, focusMinutes = 25, restMinutes = 5)

    @Test
    fun `goes from focus to break to over`() {
        assertEquals(Phase.FOCUS, timer.phase(25 * MINUTE - 1))
        assertEquals(Phase.REST, timer.phase(25 * MINUTE))
        assertEquals(Phase.OVER, timer.phase(30 * MINUTE))
        assertEquals(25 * MINUTE, timer.phaseEnd(0))
        assertEquals(30 * MINUTE, timer.phaseEnd(25 * MINUTE))
    }

    @Test
    fun `counts the minutes down, rounded up`() {
        assertEquals(25, timer.minutesLeft(0))
        assertEquals(25, timer.minutesLeft(MINUTE - 1))
        assertEquals(24, timer.minutesLeft(MINUTE))
        assertEquals(1, timer.minutesLeft(25 * MINUTE - 1))
        assertEquals(5, timer.minutesLeft(25 * MINUTE))
        for (now in listOf(0, 1, MINUTE - 1, MINUTE, MINUTE + 1)) {
            val next = timer.nextMinute(now)
            assertEquals(timer.minutesLeft(now), timer.minutesLeft(next - 1))
            assertEquals(timer.minutesLeft(now) - 1, timer.minutesLeft(next))
        }
    }

    @Test
    fun `stands still while paused`() {
        val paused = timer.pause(10 * MINUTE)
        assertEquals(15, paused.minutesLeft(99 * MINUTE))
        val resumed = paused.resume(12 * MINUTE)
        assertEquals(15, resumed.minutesLeft(12 * MINUTE))
        assertEquals(27 * MINUTE, resumed.phaseEnd(12 * MINUTE))
    }
}
