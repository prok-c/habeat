package io.github.prokc.habeat.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.RemoteViews
import io.github.prokc.habeat.MainActivity
import io.github.prokc.habeat.R
import java.util.Calendar

/** The campfire and its days on the home screen. */
class StreakWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        // Android's own messages to widgets go to the methods below.
        if (intent.action in CLOCK) update(context) else super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, widgets: AppWidgetManager, ids: IntArray) = update(context)

    override fun onAppWidgetOptionsChanged(
        context: Context, widgets: AppWidgetManager, id: Int, options: Bundle,
    ) = update(context)

    override fun onDisabled(context: Context) =
        context.getSystemService(AlarmManager::class.java).cancel(midnight(context))

    companion object {
        private const val MIDNIGHT = "midnight"
        private val CLOCK = setOf(MIDNIGHT, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED)

        /** Draws every one on the home screen, and again when the day is over. */
        fun update(context: Context, now: Long = System.currentTimeMillis()) {
            // Null on the few devices without widgets.
            val widgets = context.getSystemService(AppWidgetManager::class.java) ?: return
            val ids = widgets.getAppWidgetIds(ComponentName(context, StreakWidget::class.java))
            if (ids.isEmpty()) return
            val fire = StreakStore(context).fire(now)
            for (id in ids) {
                // Upright, a widget is as narrow and as high as it gets.
                val options = widgets.getAppWidgetOptions(id)
                val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
                widgets.updateAppWidget(id, views(context, fire, width, height))
            }
            val tomorrow = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DATE, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 1)
            }
            // Doesn't wake the phone: nobody is looking then.
            context.getSystemService(AlarmManager::class.java)
                .set(AlarmManager.RTC, tomorrow.timeInMillis, midnight(context))
        }

        private fun views(context: Context, fire: Fire, width: Int, height: Int) =
            RemoteViews(context.packageName, R.layout.widget_picture).apply {
                // Some home screens don't say how big it is.
                val picture = streakPicture(
                    context, fire,
                    if (width > 0) width.toFloat() else 130f,
                    if (height > 0) height.toFloat() else 220f,
                )
                setImageViewBitmap(R.id.widget_picture, picture)
                setContentDescription(R.id.widget_picture, "Streak: ${fire.streak} days. Opens your camp.")
                setOnClickPendingIntent(R.id.widget_picture, MainActivity.open(context, "camp"))
            }

        private fun midnight(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 0,
            Intent(context, StreakWidget::class.java).setAction(MIDNIGHT),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
