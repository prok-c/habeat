package io.github.prokc.habeat

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.prokc.habeat.reminder.ReminderNotice
import io.github.prokc.habeat.timer.TimerService

class MainActivity : FlutterActivity() {
    private var bridge: PhoneBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bridge = PhoneBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        follow(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        follow(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        bridge?.close()
        bridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun follow(intent: Intent) {
        val place = intent.getStringExtra(PLACE) ?: return
        // So that opening the app again from its icon doesn't go there too.
        intent.removeExtra(PLACE)
        ReminderNotice(this).clear()
        bridge?.open(place)
    }

    /** On older phones the back button closes the app, and its sound with it. */
    override fun onDestroy() {
        if (isFinishing) TimerService.stop(this)
        super.onDestroy()
    }

    companion object {
        private const val PLACE = "place"

        /** Opens the app at [place], which `lib/app.dart` knows. */
        fun open(context: Context, place: String): PendingIntent = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java)
                .setAction("open.$place")
                .putExtra(PLACE, place)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
