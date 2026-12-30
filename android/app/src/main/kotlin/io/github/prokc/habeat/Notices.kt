package io.github.prokc.habeat

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

private const val EMBER = 0xFFFF8A2B.toInt()

/** A notification of Habeat's that opens the app at [place]. */
fun notice(context: Context, channel: String, place: String): Notification.Builder {
    @Suppress("DEPRECATION")
    val builder =
        if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channel)
        else Notification.Builder(context)
    return builder
        .setSmallIcon(R.drawable.ic_stat_fire)
        .setColor(EMBER)
        .setContentIntent(MainActivity.open(context, place))
}

fun noticeButton(label: String, intent: PendingIntent): Notification.Action =
    Notification.Action.Builder(null as Icon?, label, intent).build()

/**
 * Makes a channel, which the person can change or turn off in the phone's
 * settings. Without [sound] it has the phone's usual one, if it makes any.
 */
fun NotificationManager.makeChannel(
    id: String, name: String, about: String, importance: Int, sound: Uri? = null,
) {
    if (Build.VERSION.SDK_INT < 26) return
    createNotificationChannel(
        NotificationChannel(id, name, importance).apply {
            description = about
            setShowBadge(importance > NotificationManager.IMPORTANCE_LOW)
            if (sound != null) {
                val use = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build()
                setSound(sound, use)
            }
        },
    )
}
