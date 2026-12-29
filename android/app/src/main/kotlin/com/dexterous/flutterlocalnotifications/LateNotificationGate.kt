package com.dexterous.flutterlocalnotifications

import android.content.Context
import android.content.Intent
import android.util.Log
import com.dexterous.flutterlocalnotifications.models.NotificationDetails
import com.dexterous.flutterlocalnotifications.models.RepeatInterval
import com.sadaqa.sadaqa_flutter.AdhanAlarm
import com.sadaqa.sadaqa_flutter.AlertLog
import com.sadaqa.sadaqa_flutter.NotifSound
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
 *
 * v1.64: the salawat, the varied adhkar and the reminders come on silent channels and their sound is
 * played here by the app ([NotifSound]): at the volume chosen for them, and not while the phone is busy
 * (a call, a recording, audio playing) or headphones are in. When busy they can also not come at all.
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
            val app = NotifSound.parse(details?.channelId)
            if (details != null && app != null && byApp(context, details, app.first, app.second)) return
            synchronized(NotifPlan.lock) { super.onReceive(context, intent) }
            return
        }
        try {
            synchronized(NotifPlan.lock) { FlutterLocalNotificationsPlugin.scheduleNextNotification(context, details) } // what the plugin does after showing one
        } catch (e: Exception) {
            Log.w(TAG, "next time of ${details.id}: $e")
        }
        try {
            AlertLog.held(context, at, now, details.title ?: "")
        } catch (_: Exception) {
        }
        Log.i(TAG, "held ${details.id} (${details.title}): ${(now - at) / 1000} s late")
    }

    /** Shows a notification of a silent channel and plays its sound. False: let the plugin show it as before. */
    private fun byApp(context: Context, d: NotificationDetails, kind: String, sound: String): Boolean {
        val p = try {
            NotifSound.prefs(context, kind)
        } catch (e: Exception) {
            Log.w(TAG, "prefs: $e")
            return false
        }
        val busy = p.busy != "off" && NotifSound.busy(context)
        val paused = System.currentTimeMillis() < p.pausedUntil
        Log.i(TAG, "${d.id} $kind/$sound: volume ${p.volume}, busy $busy, paused $paused")
        if (paused || (busy && p.busy == "skip")) {
            try {
                synchronized(NotifPlan.lock) { FlutterLocalNotificationsPlugin.scheduleNextNotification(context, d) }
            } catch (e: Exception) {
                Log.w(TAG, "next time of ${d.id}: $e")
            }
            Log.i(TAG, "skipped ${d.id} (${d.title}): ${if (paused) "paused" else "the phone is busy"}")
            return true
        }
        FlutterLocalNotificationsPlugin.showNotification(context, d)
        try {
            synchronized(NotifPlan.lock) { FlutterLocalNotificationsPlugin.scheduleNextNotification(context, d) }
        } catch (e: Exception) {
            Log.w(TAG, "next time of ${d.id}: $e")
        }
        try {
            if (busy) return true
            if (p.vibrate) NotifSound.buzz(context, d.channelId)
            if (!NotifSound.mayPlay(context, d.channelId, p)) return true
            val pending = goAsync()
            NotifSound.play(context.applicationContext, sound, p.volume) {
                try {
                    pending.finish()
                } catch (_: Exception) {
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "sound of ${d.id}: $e")
        }
        return true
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
