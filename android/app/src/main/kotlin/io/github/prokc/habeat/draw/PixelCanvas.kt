package io.github.prokc.habeat.draw

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Typeface
import android.text.TextPaint
import android.text.TextUtils

/**
 * Draws pixel art and Jersey 10 into a picture. Android lets notifications and
 * widgets show pictures, but not an app's own font. Sizes are in dp.
 */
class PixelCanvas(private val context: Context, val width: Float, val height: Float) {
    private val dp = context.resources.displayMetrics.density
    val bitmap: Bitmap = Bitmap.createBitmap(
        (width * dp).toInt(), (height * dp).toInt(), Bitmap.Config.ARGB_8888,
    )
    private val canvas = Canvas(bitmap).apply { scale(dp, dp) }
    /** Pixels stay sharp only without smoothing, which is on by default. */
    private val shapes = Paint().apply { isFilterBitmap = false; isAntiAlias = false }

    fun box(x: Float, y: Float, width: Float, height: Float, color: Int) {
        shapes.color = color
        canvas.drawRect(x, y, x + width, y + height, shapes)
    }

    /** One of the app's drawings from `assets/sprites`, each pixel [scale] wide. */
    fun sprite(name: String, x: Float, y: Float, scale: Float) {
        val image = sprites.getOrPut(name) {
            context.assets.open("flutter_assets/assets/sprites/$name.png")
                .use(BitmapFactory::decodeStream)
        }
        canvas.drawBitmap(image, Matrix().apply { setScale(scale, scale); postTranslate(x, y) }, shapes)
    }

    /**
     * Writes one line in a box as high as [size], and returns where it ends.
     * Longer text is cut off at [maxWidth].
     */
    fun text(
        text: String, x: Float, y: Float, size: Float, color: Int,
        maxWidth: Float = width - x,
    ): Float {
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = font(context)
            textSize = size
            this.color = color
        }
        val shown = TextUtils.ellipsize(text, paint, maxWidth, TextUtils.TruncateAt.END).toString()
        val font = paint.fontMetrics
        val baseline = y + (size - (font.descent - font.ascent)) / 2 - font.ascent
        canvas.drawText(shown, x, baseline, paint)
        return x + paint.measureText(shown)
    }

    private companion object {
        val sprites = mutableMapOf<String, Bitmap>()
        var font: Typeface? = null

        fun font(context: Context) = font ?: Typeface.createFromAsset(
            context.assets, "flutter_assets/assets/fonts/Jersey10-Regular.ttf",
        ).also { font = it }
    }
}
