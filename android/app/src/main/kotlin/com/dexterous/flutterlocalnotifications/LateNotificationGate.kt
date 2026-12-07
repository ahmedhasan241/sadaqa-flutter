package com.dexterous.flutterlocalnotifications

import android.content.Context
import android.content.Intent
import android.util.Log
import com.dexterous.flutterlocalnotifications.models.NotificationDetails
import com.dexterous.flutterlocalnotifications.models.RepeatInterval
import com.sadaqa.sadaqa_flutter.AdhanAlarm
import com.sadaqa.sadaqa_flutter.AlertLog
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * flutter_local_notifications' receiver for its planned notifications, with one check first: a
 * notification that arrives more than [AdhanAlarm.STALE_MS] after its moment is not shown and makes
 * no sound. A repeating one is still set for its next time, and a one-off leaves the plugin's list,
 * exactly as if it had been shown.
 *
 * The plugin shows whatever arrives, however late. When a phone holds the app's alarms back (battery
 * saving on some phones) or the clock is moved forward, every passed salawat, dhikr and reminder came
 * at once: dozens of sounds, until Android's cap of 50 notifications per app.
 *
 * The plugin's alarms name its own class, so [com.sadaqa.sadaqa_flutter.NotifGateFactory] hands
 * Android this one in its place (Android 9+). It sits in the plugin's package to call the plugin's own
 * steps, which are package-private, instead of copies of them.
 */
class LateNotificationGate : ScheduledNotificationReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val now = System.currentTimeMillis()
        val details = try {
            intent.getStringExtra(FlutterLocalNotificationsPlugin.NOTIFICATION_DETAILS)
                ?.takeIf { it.isNotEmpty() }
                ?.let { FlutterLocalNotificationsPlugin.buildGson().fromJson(it, NotificationDetails::class.java) }
        } catch (_: Exception) {
            null
        }
        val at = details?.let { dueAt(it, now) }
        if (details == null || at == null || now - at <= AdhanAlarm.STALE_MS) {
            super.onReceive(context, intent)
            return
        }
        try {
            FlutterLocalNotificationsPlugin.scheduleNextNotification(context, details) // what the plugin does after showing one
        } catch (e: Exception) {
            Log.w(TAG, "next time of ${details.id}: $e")
        }
        try {
            AlertLog.held(context, at, now, details.title ?: "")
        } catch (_: Exception) {
        }
        Log.i(TAG, "held ${details.id} (${details.title}): ${(now - at) / 1000} s late")
    }

    companion object {
        private const val TAG = "LateNotificationGate"

        /** The moment this alarm was for, as the plugin set it; null where that can't be told. */
        fun dueAt(d: NotificationDetails, now: Long): Long? = try {
            when {
                // periodicallyShow: every interval from when it was asked for (none without a start).
                d.repeatInterval != null || d.repeatIntervalMilliseconds != null -> {
                    val every = d.repeatIntervalMilliseconds?.toLong() ?: when (d.repeatInterval) {
                        RepeatInterval.EveryMinute -> 60_000L
                        RepeatInterval.Hourly -> 3_600_000L
                        RepeatInterval.Daily -> 86_400_000L
                        RepeatInterval.Weekly -> 604_800_000L
                        else -> 0L
                    }
                    val start = d.calledAt
                    if (every <= 0L || start == null || d.repeatTime != null || now < start) null
                    else now - (now - start) % every
                }
                // zonedSchedule (all of the app's): the planned local time in its zone. A repeating one
                // carries the time of this occurrence; the plugin moves it on as it sets the next.
                d.scheduledDateTime != null && d.timeZoneName != null ->
                    ZonedDateTime.of(LocalDateTime.parse(d.scheduledDateTime), ZoneId.of(d.timeZoneName)).toInstant().toEpochMilli()
                else -> d.millisecondsSinceEpoch
            }
        } catch (_: Exception) {
            null
        }
    }
}
