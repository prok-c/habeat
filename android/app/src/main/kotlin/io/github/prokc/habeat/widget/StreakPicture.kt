package io.github.prokc.habeat.widget

import android.content.Context
import android.graphics.Bitmap
import io.github.prokc.habeat.draw.PixelCanvas
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.min

/** Draws the campfire and its days, to fit a widget of any size in dp. */
fun streakPicture(context: Context, fire: Fire, width: Float, height: Float): Bitmap {
    val art = if (fire.streak > 0) "fire" else "fire_out"
    val days = "${fire.streak}"
    return PixelCanvas(context, width, height, corner = 24f).apply {
        when {
            // One cell wide.
            width < 100 -> {
                val unit = min(width / 57, height / 102)
                val top = (height - 86 * unit) / 2
                rays(width / 2, top + 24 * unit)
                sprite(art, (width - 48 * unit) / 2, top, 3 * unit)
                centered(days, width / 2, top + 48 * unit, 36 * unit)
            }
            height >= width -> {
                val unit = min(width / 130, height / 220)
                val top = (height - 194 * unit) / 2
                rays(width / 2, top + 52 * unit)
                sprite(art, (width - 96 * unit) / 2, top, 6 * unit)
                centered(days, width / 2, top + 100 * unit, 72 * unit)
                centered(
                    when {
                        fire.streak == 0 -> "Light it today"
                        !fire.isFed -> "Feed it today"
                        fire.streak == 1 -> "day so far"
                        else -> "days in a row"
                    },
                    width / 2, top + 170 * unit, 22 * unit,
                )
            }
            else -> {
                val unit = min(width / 130, height / 102)
                val left = (width - 108 * unit) / 2
                val top = (height - 82 * unit) / 2
                rays(left + 84 * unit, top + 40 * unit)
                centered(days, left + 28 * unit, top, 64 * unit, 58 * unit)
                centered(if (fire.streak == 1) "day" else "days", left + 28 * unit, top + 58 * unit, 24 * unit)
                sprite(art, left + 60 * unit, top + 14 * unit, 3 * unit)
            }
        }
    }.bitmap
}

private fun PixelCanvas.centered(
    text: String, x: Float, y: Float, size: Float, maxWidth: Float = width - 8,
) {
    // A streak of a thousand days still has to fit.
    val fitting = min(size, size * maxWidth / measure(text, size))
    text(text, x - measure(text, fitting) / 2, y + (size - fitting) / 2, fitting, INK, Float.MAX_VALUE)
}

/** Sunbeams from [x] and [y], in pixels of 3 dp. */
private fun PixelCanvas.rays(x: Float, y: Float) {
    box(0f, 0f, width, height, SUN)
    for (row in 0..(height / 3).toInt()) for (column in 0..(width / 3).toInt()) {
        val angle = atan2(row * 3 + 1.5f - y, column * 3 + 1.5f - x) / (2 * PI) + .5
        if ((angle * 24 + .5).toInt() % 2 == 1) box(column * 3f, row * 3f, 3f, 3f, BEAM)
    }
}

private const val INK = 0xFF4A0F2C.toInt()
private const val SUN = 0xFFFFCF33.toInt()
private const val BEAM = 0xFFFFBB14.toInt()
