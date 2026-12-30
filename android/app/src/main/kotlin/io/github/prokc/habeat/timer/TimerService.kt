package io.github.prokc.habeat.timer

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Keeps the app awake while a background sound plays with the screen off, which
 * Android allows only with a notification: the timer's. The service itself does
 * nothing, the app's player does the playing.
 */
class TimerService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = TimerNotice(this).running()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(
                TimerNotice.RUNNING_ID, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(TimerNotice.RUNNING_ID, notification)
        }
        // The sound may have stopped before the service got to start.
        if (sound == null) stopSelf()
        // If Android ends the app, the sound is gone, so the service stays gone.
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        sound = null
        // Leaves the notification to the timer, which may still be running.
        stopForeground(STOP_FOREGROUND_DETACH)
        TimerNotice(this).refresh()
        super.onDestroy()
    }

    companion object {
        /** What is playing, or null. */
        var sound: String? = null
            private set

        /** Has to be called with the app open. */
        fun start(context: Context, sound: String) {
            this.sound = sound
            val service = Intent(context, TimerService::class.java)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(service)
            else context.startService(service)
        }

        fun stop(context: Context) {
            if (sound == null) return
            sound = null
            context.stopService(Intent(context, TimerService::class.java))
        }
    }
}
