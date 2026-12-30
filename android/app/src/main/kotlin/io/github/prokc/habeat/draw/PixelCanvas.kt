package io.github.prokc.habeat.draw

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils

/**
 * Draws pixel art and Jersey 10 into a picture. Android lets notifications and
 * widgets show pictures, but not an app's own font. Sizes are in dp.
 */
class PixelCanvas(
    private val context: Context, val width: Float, val height: Float,
    /** How round the corners are. */
    corner: Float = 0f,
) {
    private val dp = context.resources.displayMetrics.density
    val bitmap: Bitmap = Bitmap.createBitmap(
        (width * dp).toInt(), (height * dp).toInt(), Bitmap.Config.ARGB_8888,
    )
    private val canvas = Canvas(bitmap)
    /** Pixels stay sharp only without smoothing, which is on by default. */
    private val shapes = Paint().apply { isFilterBitmap = false; isAntiAlias = false }

    init {
        canvas.scale(dp, dp)
        if (corner > 0) {
            canvas.clipPath(Path().apply { addRoundRect(0f, 0f, width, height, corner, corner, Path.Direction.CW) })
        }
    }

    fun box(x: Float, y: Float, width: Float, height: Float, color: Int) {
        shapes.color = color
        canvas.drawRect(x, y, x + width, y + height, shapes)
    }

    /** One of the app's drawings from `assets/sprites`, each pixel [scale] wide. */
    fun sprite(name: String, x: Float, y: Float, scale: Float) {
        picture(sprite(context, name), x, y, scale)
    }

    fun picture(image: Bitmap, x: Float, y: Float, scale: Float) {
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
        val paint = paint(size, color)
        val shown = TextUtils.ellipsize(text, paint, maxWidth, TextUtils.TruncateAt.END).toString()
        val font = paint.fontMetrics
        val baseline = y + (size - (font.descent - font.ascent)) / 2 - font.ascent
        canvas.drawText(shown, x, baseline, paint)
        return x + paint.measureText(shown)
    }

    fun measure(text: String, size: Float) = paint(size, 0).measureText(text)

    /** Text that goes on in up to [lines] lines of [size] high, starting at the top. */
    fun paragraph(text: String, size: Float, color: Int, maxWidth: Int, lines: Int): Paragraph {
        val paint = paint(size, color)
        val font = paint.fontMetrics
        val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, maxWidth)
            .setMaxLines(lines)
            .setEllipsize(TextUtils.TruncateAt.END)
            .setIncludePad(false)
            // No single word on the last line.
            .setBreakStrategy(Layout.BREAK_STRATEGY_BALANCED)
            .setLineSpacing(size - (font.descent - font.ascent), 1f)
            .build()
        return Paragraph(layout, layout.lineCount * size)
    }

    fun draw(paragraph: Paragraph, x: Float, y: Float) {
        canvas.save()
        canvas.translate(x, y)
        paragraph.layout.draw(canvas)
        canvas.restore()
    }

    class Paragraph(val layout: StaticLayout, val height: Float)

    private fun paint(size: Float, color: Int) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = font(context)
        textSize = size
        this.color = color
    }

    companion object {
        /** One of the app's drawings from `assets/sprites`. */
        fun sprite(context: Context, name: String): Bitmap = sprites.getOrPut(name) {
            context.assets.open("flutter_assets/assets/sprites/$name.png")
                .use(BitmapFactory::decodeStream)
        }

        private val sprites = mutableMapOf<String, Bitmap>()
        private var font: Typeface? = null

        private fun font(context: Context) = font ?: Typeface.createFromAsset(
            context.assets, "flutter_assets/assets/fonts/Jersey10-Regular.ttf",
        ).also { font = it }
    }
}
