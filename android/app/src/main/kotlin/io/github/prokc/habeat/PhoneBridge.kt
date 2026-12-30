package io.github.prokc.habeat

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.prokc.habeat.reminder.ReminderNotice
import io.github.prokc.habeat.reminder.ReminderStore
import io.github.prokc.habeat.timer.FocusTimer
import io.github.prokc.habeat.timer.TimerNotice
import io.github.prokc.habeat.timer.TimerService
import io.github.prokc.habeat.timer.TimerStore
import io.github.prokc.habeat.widget.StreakStore
import io.github.prokc.habeat.widget.StreakWidget

/** The line between the app and its notifications. `lib/core/phone.dart` is the other end. */
class PhoneBridge(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "habeat/phone")

    /** The screen a notification asked for, until the app takes it. */
    private var place: String? = null

    init {
        channel.setMethodCallHandler { call, result -> result.success(answer(call)) }
        current = this
    }

    private fun answer(call: MethodCall): Any? {
        when (call.method) {
            "followTimer" -> TimerNotice(context).follow(call.arguments?.let { timer(call) })
            "takeTaps" -> return TimerStore(context).takeTaps()
            "followReminders" -> ReminderNotice(context).follow(call.arguments as String)
            "takeQuestTaps" -> return ReminderStore(context).takeTaps()
            "followStreak" -> {
                StreakStore(context).save(call.arguments as String)
                StreakWidget.update(context)
            }
            "takePlace" -> return place.also { place = null }
            "holdSound" -> TimerService.start(context, call.arguments as String)
            "releaseSound" -> TimerService.stop(context)
            else -> throw IllegalArgumentException(call.method)
        }
        return null
    }

    private fun timer(call: MethodCall) = FocusTimer(
        // Small numbers arrive as Int.
        startedAt = call.argument<Number>("startedAt")!!.toLong(),
        focusMinutes = call.argument<Int>("focus")!!,
        restMinutes = call.argument<Int>("rest")!!,
        pausedAt = call.argument<Number>("pausedAt")?.toLong(),
        paused = call.argument<Number>("paused")!!.toLong(),
        activityId = call.argument<String>("activityId"),
        quest = call.argument<String>("quest"),
    )

    fun open(place: String) {
        this.place = place
        channel.invokeMethod("opened", null)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        if (current == this) current = null
    }

    companion object {
        private var current: PhoneBridge? = null

        /** Tells the app, if it is open, that a button was tapped. */
        fun tapped() {
            current?.channel?.invokeMethod("tapped", null)
        }
    }
}
