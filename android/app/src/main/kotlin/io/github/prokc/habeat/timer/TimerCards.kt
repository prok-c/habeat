package io.github.prokc.habeat.timer

import android.content.Context
import android.graphics.Bitmap
import io.github.prokc.habeat.R
import io.github.prokc.habeat.draw.Card
import io.github.prokc.habeat.draw.Clock
import io.github.prokc.habeat.draw.PixelCanvas
import java.util.Random

/** The timer's notifications: a log that burns down, and a fox that runs in the break. */
class TimerCards(private val context: Context) {
    /**
     * With [ticking], the picture is drawn again every minute. Without it, the
     * phone counts down by itself, because the picture's minutes would go stale.
     */
    fun running(timer: FocusTimer, now: Long, ticking: Boolean): Card {
        val focusing = timer.phase(now) == Phase.FOCUS
        val isPaused = timer.pausedAt != null
        val minutes = timer.minutesLeft(now)
        val progress = timer.progress(now)
        val ink = if (focusing) MAROON else WHITE
        val showsMinutes = ticking || isPaused
        val note = when {
            isPaused -> "Paused"
            focusing -> timer.quest ?: "Focus time"
            else -> "Go for a run"
        }

        val opened = canvas().apply {
            // The clock's own digits take the place of the minutes.
            val x = 14 + if (showsMinutes) text("$minutes", 14f, 8f, 72f, ink) else CLOCK_WIDTH
            text(
                when {
                    !showsMinutes -> if (focusing) "left" else "of break"
                    focusing -> "min left"
                    else -> "min of break"
                },
                x, 16f, 28f, ink,
            )
            text(note, x, 44f, 24f, if (focusing) MAROON else CREAM, width - x - 14)
            if (focusing) log(12f, 58f, 96, progress, isBurning = !isPaused)
            else sprite("fox_run", 12 + (width - 24 - 88) * progress, 76f, 4f)
        }.bitmap
        return Card(
            if (focusing) R.drawable.card_yellow else R.drawable.card_break,
            closedText = PixelCanvas(context, if (showsMinutes) 84f else CLOCK_WIDTH, Card.CLOSED_HEIGHT)
                .apply { if (showsMinutes) text("$minutes min", 12f, 9f, 32f, ink) }.bitmap,
            closedArt = PixelCanvas(context, 174f, Card.CLOSED_HEIGHT).apply {
                if (focusing) log(0f, -15f, 56, progress, isBurning = !isPaused)
                else sprite("fox_run", (width - 72) * progress, 8f, 3f)
            }.bitmap,
            opened = opened,
            description = listOf(
                if (!showsMinutes) if (focusing) "Focus" else "Break"
                else if (focusing) "$minutes min left" else "$minutes min of break",
                note,
            ).joinToString(", "),
            clock = if (showsMinutes) null else Clock(timer.phaseEnd(now), ink),
        )
    }

    fun focusDone(timer: FocusTimer): Card {
        val reward = if (timer.xp > 0) "+${timer.xp} XP" else "Time for a break"
        return Card(
            R.drawable.card_red,
            closedText = title("Focus done!", reward, DARK_RED),
            closedArt = PixelCanvas(context, 48f, Card.CLOSED_HEIGHT)
                .apply { sprite("star", 2f, 8f, 3f) }.bitmap,
            opened = canvas().apply {
                text("Focus done!", 16f, 18f, 40f, DARK_RED)
                text(reward, 16f, 60f, 32f, DARK_RED, 190f)
                sprite("star", 210f, 28f, 8f)
            }.bitmap,
            description = "Focus done! $reward",
        )
    }

    fun breakOver() = Card(
        R.drawable.card_yellow,
        closedText = title("Break over", "Here is a fresh log.", MAROON),
        closedArt = PixelCanvas(context, 60f, Card.CLOSED_HEIGHT)
            .apply { log(0f, -15f, 18, 0f, isBurning = false) }.bitmap,
        opened = canvas().apply {
            text("Break over", 16f, 14f, 40f, MAROON)
            text("Here is a fresh log.", 16f, 54f, 24f, MAROON)
            log(12f, 66f, 96, 0f, isBurning = false)
        }.bitmap,
        description = "Break over. Ready for the next session?",
    )

    private fun canvas() = PixelCanvas(context, Card.WIDTH, Card.HEIGHT)

    private fun title(title: String, line: String, color: Int): Bitmap =
        PixelCanvas(context, 184f, Card.CLOSED_HEIGHT).apply {
            text(title, 12f, 1f, 27f, color)
            text(line, 12f, 25f, 20f, color)
        }.bitmap

    /** A log of [length] pixels, burned from the left. It takes 24 pixels of height. */
    private fun PixelCanvas.log(x: Float, y: Float, length: Int, progress: Float, isBurning: Boolean) {
        val pixel = 3f
        fun box(left: Int, top: Int, width: Int, height: Int, color: Int) =
            box(x + left * pixel, y + top * pixel, width * pixel, height * pixel, color)
        box(1, 14, length - 2, 7, BARK)
        box(2, 13, length - 4, 9, BARK)
        box(2, 14, length - 4, 3, LIGHT_BARK)
        val random = Random(1)
        for (i in 6 until length - 8 step 9) box(i + random.nextInt(4), 18, 5, 1, DARK_BARK)
        // The cut end.
        box(length - 8, 13, 6, 9, WOOD)
        box(length - 9, 14, 8, 7, WOOD)
        box(length - 7, 15, 4, 5, LIGHT_BARK)
        if (progress == 0f && !isBurning) return

        val burned = 4 + ((length - 12) * progress).toInt()
        box(1, 14, burned, 7, COAL)
        repeat(burned) {
            val glow = GLOW[random.nextInt(GLOW.size)]
            box(1 + random.nextInt(burned), 15 + random.nextInt(6), 1, 1, glow)
        }
        if (isBurning) {
            sprite("flame", x + (burned - 6).coerceIn(0, length - 11) * pixel, y + 4 * pixel, pixel)
        }
    }

    private companion object {
        /** Room for the phone's own clock at the left of a card. */
        const val CLOCK_WIDTH = 126f
        const val WHITE = -0x1
        const val CREAM = 0xFFFFF08A.toInt()
        const val MAROON = 0xFF4A0F2C.toInt()
        const val DARK_RED = 0xFF2B0610.toInt()
        const val BARK = 0xFF6B4226.toInt()
        const val LIGHT_BARK = 0xFFA86A3C.toInt()
        const val DARK_BARK = 0xFF4A2B1A.toInt()
        const val WOOD = 0xFFE0B070.toInt()
        const val COAL = 0xFF3A2230.toInt()
        val GLOW = intArrayOf(
            0xFFE8443A.toInt(), 0xFFFF8A2B.toInt(), 0xFF5A3340.toInt(), 0xFF5A3340.toInt(),
        )
    }
}
