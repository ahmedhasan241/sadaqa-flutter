package com.dexterous.flutterlocalnotifications

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.app.AlarmManagerCompat
import androidx.core.app.NotificationManagerCompat
import com.dexterous.flutterlocalnotifications.models.NotificationDetails
import org.json.JSONArray
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * The whole plan of notifications (up to ~470) handed to Android in one go, off the main thread.
 *
 * The plugin does it on the main thread: `cancelAllPendingNotifications` takes every alarm down in one
 * uninterrupted loop, and each `zonedSchedule` reads and writes its whole stored list again. On slow phones
 * the app stopped answering (most of Google Play's ANRs up to v1.66). Here only the alarms no longer
 * planned are taken down, the stored list is written once, and an alarm set again replaces itself.
 *
 * It sits in the plugin's package to use the plugin's own models and Gson: the alarms, their intents and
 * the stored list are exactly the plugin's, so its receivers, [LateNotificationGate] and NotifRestore go
 * on as before. Call it from one background thread (MainActivity's «sadaqa/plan» queue).
 */
object NotifPlan {
    private const val TAG = "NotifPlan"
    private const val STORE = "scheduled_notifications"

    /** Held while the plugin's stored list is read and written, here and in [LateNotificationGate]. */
    val lock = Any()

    /** Replaces every planned notification with [items] (the arguments of the plugin's `zonedSchedule`). Returns how many are set. */
    fun replace(context: Context, items: List<Map<String, Any?>>): Int {
        val gson = FlutterLocalNotificationsPlugin.buildGson()
        val now = System.currentTimeMillis()
        val plan = LinkedHashMap<Int, Triple<NotificationDetails, Long, String>>()
        for (m in items) {
            try {
                val d = NotificationDetails.from(m)
                val at = ZonedDateTime.of(LocalDateTime.parse(d.scheduledDateTime), ZoneId.of(d.timeZoneName)).toInstant().toEpochMilli()
                if (at > now) plan[d.id] = Triple(d, at, gson.toJson(d))
            } catch (e: Exception) {
                Log.w(TAG, "skipped ${m["id"]}: $e")
            }
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        // The new list is stored before its alarms are set: stopped half way, nothing is set that a later plan can't find.
        val old = synchronized(lock) {
            val ids = ids(prefs.getString(STORE, null))
            prefs.edit().putString(STORE, plan.values.joinToString(",", "[", "]") { it.third }).commit()
            ids
        }
        for (id in old) if (id !in plan) drop(context, am, id)
        var set = 0
        for ((id, p) in plan) {
            val (d, at, json) = p
            try {
                val pi = PendingIntent.getBroadcast(
                    context, id,
                    Intent(context, ScheduledNotificationReceiver::class.java).putExtra(FlutterLocalNotificationsPlugin.NOTIFICATION_DETAILS, json),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                val mode = d.scheduleMode
                when {
                    mode.useAlarmClock() -> AlarmManagerCompat.setAlarmClock(am, at, pi, pi)
                    mode.useExactAlarm() -> AlarmManagerCompat.setExactAndAllowWhileIdle(am, AlarmManager.RTC_WAKEUP, at, pi)
                    else -> AlarmManagerCompat.setAndAllowWhileIdle(am, AlarmManager.RTC_WAKEUP, at, pi)
                }
                set++
            } catch (e: Exception) { // exact alarms taken back meanwhile, or the phone's limit of alarms
                Log.w(TAG, "not set $id: $e")
            }
        }
        Log.i(TAG, "$set set of ${items.size}, ${old.count { it !in plan }} dropped, ${System.currentTimeMillis() - now} ms on ${Thread.currentThread().name}")
        return set
    }

    /** Takes these notifications down, shown or still planned. */
    fun cancel(context: Context, ids: List<Int>) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val nm = NotificationManagerCompat.from(context)
        for (id in ids) {
            drop(context, am, id)
            nm.cancel(id)
        }
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        synchronized(lock) {
            val all = JSONArray(prefs.getString(STORE, null) ?: return)
            val keep = JSONArray()
            for (i in 0 until all.length()) all.optJSONObject(i)?.let { if (it.optInt("id") !in ids) keep.put(it) }
            if (keep.length() != all.length()) prefs.edit().putString(STORE, keep.toString()).commit()
        }
    }

    private fun drop(context: Context, am: AlarmManager, id: Int) {
        val pi = PendingIntent.getBroadcast(
            context, id, Intent(context, ScheduledNotificationReceiver::class.java),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        am.cancel(pi)
        pi.cancel()
    }

    private fun ids(raw: String?): List<Int> = try {
        val a = JSONArray(raw ?: "[]")
        (0 until a.length()).mapNotNull { a.optJSONObject(it)?.optInt("id") }
    } catch (_: Exception) {
        emptyList()
    }
}
