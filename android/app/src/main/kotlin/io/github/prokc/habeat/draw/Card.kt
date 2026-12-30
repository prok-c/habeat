package io.github.prokc.habeat.draw

import android.app.Notification
import android.content.Context
import android.graphics.Bitmap
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import io.github.prokc.habeat.R

/** Counts down to [end] in the phone's own font, at the left of a card. */
class Clock(val end: Long, val color: Int)

/**
 * A colourful notification: pictures on a patterned background, inside the
 * frame that Android puts around every notification.
 */
class Card(
    private val background: Int,
    /** While closed: [CLOSED_HEIGHT] high, [closedArt] at the right. */
    private val closedText: Bitmap,
    private val closedArt: Bitmap,
    /** Opened: [WIDTH] by [HEIGHT]. */
    private val opened: Bitmap,
    private val description: String,
    private val clock: Clock? = null,
) {
    fun putInto(context: Context, notification: Notification.Builder) {
        val small = RemoteViews(context.packageName, R.layout.card_closed).apply {
            setImageViewBitmap(R.id.card_text, closedText)
            setImageViewBitmap(R.id.card_art, closedArt)
            fill()
        }
        val large = RemoteViews(context.packageName, R.layout.card_opened).apply {
            setImageViewBitmap(R.id.card_picture, opened)
            fill()
        }
        notification
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(small)
            .setCustomHeadsUpContentView(small)
            .setCustomBigContentView(large)
            // For watches, cars and the like, which leave the pictures out.
            .setContentTitle(description)
    }

    private fun RemoteViews.fill() {
        setImageViewResource(R.id.card_background, background)
        setContentDescription(R.id.card, description)
        if (clock == null) return
        setViewVisibility(R.id.card_clock, View.VISIBLE)
        setTextColor(R.id.card_clock, clock.color)
        setChronometerCountDown(R.id.card_clock, true)
        val base = clock.end - System.currentTimeMillis() + SystemClock.elapsedRealtime()
        setChronometer(R.id.card_clock, base, null, true)
    }

    companion object {
        const val WIDTH = 312f
        const val HEIGHT = 138f
        const val CLOSED_HEIGHT = 48f
    }
}

/** A title and a line below it, for a closed card. */
fun closedText(context: Context, title: String, line: String, color: Int, lineColor: Int = color): Bitmap =
    PixelCanvas(context, 206f, Card.CLOSED_HEIGHT).apply {
        text(title, 12f, 1f, 27f, color)
        text(line, 12f, 25f, 20f, lineColor)
    }.bitmap
