package io.github.prokc.habeat.reminder

import android.content.Context
import io.github.prokc.habeat.R
import io.github.prokc.habeat.draw.Card
import io.github.prokc.habeat.draw.PixelCanvas
import io.github.prokc.habeat.draw.closedText

/** A bright card with an animal on it, for a [Reminder]. */
fun reminderCard(context: Context, reminder: Reminder): Card {
    val colors = colors.getValue(reminder.color)
    val picture = reminder.art ?: PixelCanvas.sprite(context, reminder.sprite!!)
    // Most animals are 16 by 16. Smaller drawings get bigger pixels, larger ones have to fit.
    val size = maxOf(picture.width, picture.height)
    val scale = if (size < 14) 8f else minOf(6f, 96f / size)
    val small = minOf(3f, 48f / size)
    return Card(
        colors.background,
        closedText = closedText(context, reminder.title, reminder.line, colors.title, colors.line),
        closedArt = PixelCanvas(context, 52f, Card.CLOSED_HEIGHT).apply {
            picture(picture, (width - picture.width * small) / 2, (height - picture.height * small) / 2, small)
        }.bitmap,
        opened = PixelCanvas(context, Card.WIDTH, Card.HEIGHT).apply {
            val texts = listOfNotNull(
                paragraph(reminder.title, 36f, colors.title, TEXT_WIDTH, 2),
                paragraph(reminder.line, 23f, colors.line, TEXT_WIDTH, 2),
                reminder.detail?.let { paragraph(it, 20f, colors.title, TEXT_WIDTH, 2) },
            )
            var y = (height - texts.sumOf { it.height.toDouble() }.toFloat() - GAP * (texts.size - 1)) / 2
            for (text in texts) {
                draw(text, 16f, y)
                y += text.height + GAP
            }
            picture(picture, 300 - picture.width * scale, (height - picture.height * scale) / 2, scale)
        }.bitmap,
        description = listOfNotNull(reminder.title, reminder.line, reminder.detail).joinToString(" "),
    )
}

private const val TEXT_WIDTH = 180
private const val GAP = 4f

private class Colors(val background: Int, val title: Int, val line: Int = title)

/** By the names in `CardColor` in `lib/reminders/reminder_plan.dart`. */
private val colors = mapOf(
    "teal" to Colors(R.drawable.card_teal, 0xFF062B2A.toInt()),
    "purple" to Colors(R.drawable.card_purple, -0x1, 0xFFFFE27A.toInt()),
    "yellow" to Colors(R.drawable.card_yellow, 0xFF4A0F2C.toInt()),
    "pink" to Colors(R.drawable.card_pink, 0xFF38061C.toInt()),
    "red" to Colors(R.drawable.card_red, 0xFF2B0610.toInt()),
)
