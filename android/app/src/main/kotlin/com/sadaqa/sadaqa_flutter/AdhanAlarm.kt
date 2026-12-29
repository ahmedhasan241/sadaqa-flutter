package com.sadaqa.sadaqa_flutter

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * When the adhan and the other sounding alerts ring. The app hands over the coming events (two weeks,
 * re-planned whenever it plans its reminders; see [AdhanService] for an event's fields); only the next
 * one holds an AlarmManager alarm, because Android caps an app at about 500 alarms and the reminders use
 * most of them. Each event arms the one after it, and a reboot, an app update or a clock change arms the
 * next one again. Alarm clocks are exact, ring through Doze and may start the foreground service while
 * the app is in the background.
 */
object AdhanAlarm {
    private const val PREFS = "adhan_plan"
    private const val KEY = "items"
    private const val SNOOZED = "snoozed"
    private const val REQ_NEXT = 7100
    private const val REQ_TEST = 7101
    private const val REQ_SOFT = 7102
    private const val LAST = "last"
    const val ACTION_FIRE = "com.sadaqa.sadaqa_flutter.ADHAN_FIRE"

    /** An alarm that arrives this late (the clock was moved on, the phone was off) is skipped. */
    const val STALE_MS = 5 * 60 * 1000L

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun read(context: Context, key: String): JSONArray = try {
        JSONArray(prefs(context).getString(key, null) ?: "[]")
    } catch (_: Exception) {
        JSONArray()
    }

    /** [items]: the coming events (each with `at`, epoch ms); an empty list turns them all off. */
    @Synchronized
    fun setPlan(context: Context, items: List<Map<*, *>>) {
        val arr = JSONArray()
        for (m in items) {
            if ((m["at"] as? Number) == null) continue
            arr.put(JSONObject(m))
        }
        prefs(context).edit().putString(KEY, arr.toString()).apply()
        // From the last one handled (at most a few seconds back), not from now: an event due while the
        // app was handing the plan over is armed in the past, so it rings at once instead of being lost.
        val now = System.currentTimeMillis()
        armNext(context, maxOf(handledUpTo(context), now - 10_000L))
    }

    /** Planned and snoozed events together, the snoozes that are long gone dropped. */
    private fun all(context: Context): List<JSONObject> {
        val out = ArrayList<JSONObject>()
        val plan = read(context, KEY)
        for (i in 0 until plan.length()) plan.optJSONObject(i)?.let { out.add(it) }
        val snoozed = read(context, SNOOZED)
        val keep = JSONArray()
        val now = System.currentTimeMillis()
        for (i in 0 until snoozed.length()) {
            val o = snoozed.optJSONObject(i) ?: continue
            if (o.optLong("at") > now - STALE_MS) {
                out.add(o)
                keep.put(o)
            }
        }
        if (keep.length() != snoozed.length()) prefs(context).edit().putString(SNOOZED, keep.toString()).apply()
        return out
    }

    /**
     * Real alarms — the adhan, the prayer alarms and the person's alerts that ring until stopped — are
     * alarm clocks (Android shows the next one by the clock and in the shade). The quiet ones (before
     * the adhan, the iqama, a short alert of one's own) are plain exact alarms: as alarm clocks they
     * showed in the status bar as «the next alarm» at times that looked wrong.
     */
    private fun loud(e: JSONObject) = when (e.optString("kind", "adhan")) {
        "adhan", "alarm" -> true
        "custom" -> e.optBoolean("loop")
        else -> false
    }

    fun rank(e: JSONObject) = when (e.optString("kind", "adhan")) {
        "adhan", "alarm" -> 3
        "custom" -> 2
        else -> 1
    }

    /** The next event after [after] (of one kind of chain, or any), if any. */
    fun next(context: Context, after: Long, loudOnly: Boolean? = null): JSONObject? =
        all(context).filter { it.optLong("at") > after && (loudOnly == null || loud(it) == loudOnly) }.minByOrNull { it.optLong("at") }

    /** Arms the first loud and the first quiet event after [after]; with none left, takes the alarm down. */
    @Synchronized
    fun armNext(context: Context, after: Long) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for ((req, isLoud) in listOf(REQ_NEXT to true, REQ_SOFT to false)) {
            val next = next(context, after, isLoud)
            if (next == null) {
                pending(context, req, 0, null, PendingIntent.FLAG_NO_CREATE)?.let { am.cancel(it); it.cancel() }
                continue
            }
            val at = next.getLong("at")
            val pi = pending(context, req, at, null, PendingIntent.FLAG_UPDATE_CURRENT)!!
            if (isLoud) arm(context, am, at, pi) else armQuiet(am, at, pi)
        }
    }

    /**
     * What to play when an alarm goes off at [now]: every event not handled yet, from the last
     * [STALE_MS] — not only the one at the alarm's own moment. Before v1.35 an alarm Android held back
     * (battery saving on some phones) played the old event and skipped the one really due: the alarm
     * rang after the adhan and the adhan was lost. An alarm whose time to ring is over is left out.
     * Louder kinds first, then by time, so the latest of equal rank is the one heard.
     */
    fun due(context: Context, now: Long): List<JSONObject> {
        val p = prefs(context)
        val last = p.getLong(LAST, 0L)
        val from = maxOf(last, now - STALE_MS)
        val list = ArrayList<JSONObject>()
        var upTo = maxOf(last, now)
        for (e in all(context)) {
            val at = e.optLong("at")
            if (at <= last || at > now + 1500) continue
            upTo = maxOf(upTo, at)
            if (at <= from) {
                AlertLog.add(context, e, at, now, "late") // came too late to be worth a sound
                continue
            }
            val until = e.optLong("until", 0L)
            if (until > 0 && now > until - 30_000L) {
                AlertLog.add(context, e, at, now, "expired")
                continue
            }
            list.add(e)
        }
        p.edit().putLong(LAST, upTo).apply()
        return list.sortedWith(compareByDescending<JSONObject> { rank(it) }.thenBy { it.optLong("at") })
    }

    /** Where the planned events stand: the latest moment already handled (see [due]). */
    fun handledUpTo(context: Context): Long = prefs(context).getLong(LAST, 0L)

    /** The clock was moved back: events after the new time may still be due. */
    fun clockChanged(context: Context) {
        val now = System.currentTimeMillis()
        val p = prefs(context)
        if (p.getLong(LAST, 0L) > now) p.edit().putLong(LAST, now).apply()
    }

    /** «جرّب»: one event at [at], outside the plan. */
    fun test(context: Context, at: Long, event: JSONObject) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        event.put("at", at)
        arm(context, am, at, pending(context, REQ_TEST, at, event.toString(), PendingIntent.FLAG_UPDATE_CURRENT)!!)
    }

    /**
     * «غفوة»: the same event again in its `snooze` minutes, unless that is past its `until`
     * (an alarm never rings into the adhan). Kept apart from the plan, so re-planning keeps it.
     */
    fun snooze(context: Context, event: JSONObject): Boolean {
        val mins = event.optInt("snooze", 0)
        if (mins <= 0) return false
        val at = System.currentTimeMillis() + mins * 60_000L
        val until = event.optLong("until", 0L)
        if (until > 0 && at > until - 60_000L) return false
        val e = JSONObject(event.toString()).put("at", at).put("snoozed", true)
        if (until > 0) e.put("maxMs", until - at)
        val t = e.optString("title")
        if (!t.contains("غفوة")) e.put("title", "$t (بعد الغفوة)")
        val arr = read(context, SNOOZED).put(e)
        prefs(context).edit().putString(SNOOZED, arr.toString()).apply()
        armNext(context, System.currentTimeMillis())
        return true
    }

    /** Drops the snoozes (the person stopped the alarm from the app). */
    fun clearSnoozes(context: Context) {
        prefs(context).edit().remove(SNOOZED).apply()
        armNext(context, System.currentTimeMillis())
    }

    fun canExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < 31 || (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()

    private fun arm(context: Context, am: AlarmManager, at: Long, pi: PendingIntent) {
        val show = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, REQ_NEXT, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), pi)
        } catch (_: SecurityException) {
            // Exact alarms not allowed (Android 12 with the permission taken back): late is better than never.
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    /** Exact and through Doze, without the alarm-clock icon; it may start the service too. */
    private fun armQuiet(am: AlarmManager, at: Long, pi: PendingIntent) {
        try {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    private fun pending(context: Context, req: Int, at: Long, event: String?, flag: Int): PendingIntent? {
        val i = Intent(context, AdhanReceiver::class.java).setAction(ACTION_FIRE).putExtra("at", at)
        if (event != null) i.putExtra("event", event)
        return PendingIntent.getBroadcast(context, req, i, flag or PendingIntent.FLAG_IMMUTABLE)
    }

    /**
     * Only if Android refuses to start the service (it shouldn't from an alarm clock): the old way,
     * the sound as the notification's, so the moment is never silent.
     */
    /** May the app sound an alert: its notifications and its ringing channel are on in the phone's settings. */
    fun mayRing(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = nm.getNotificationChannel("alert_sound")
            if (ch != null && ch.importance == NotificationManager.IMPORTANCE_NONE) return false
        }
        return true
    }

    fun fallback(context: Context, e: JSONObject) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val adhan = e.optString("kind", "adhan") == "adhan"
        val id = if (adhan) "adhan_fallback" else "alert_fallback"
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(id) == null) {
            val ch = NotificationChannel(id, if (adhan) "الأذان (احتياطي)" else "التنبيهات (احتياطي)", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(
                if (adhan) Uri.parse("android.resource://${context.packageName}/${R.raw.adhan}") else AdhanService.toneUri(context, "alarm"),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
            )
            nm.createNotificationChannel(ch)
        }
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, id) else @Suppress("DEPRECATION") Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        b.setSmallIcon(R.drawable.ic_stat_sadaqa).setContentTitle(e.optString("title")).setContentText(e.optString("body")).setAutoCancel(true)
        nm.notify(4200001, b.build())
    }
}

/** The events' alarm, and re-arming it after a reboot, an app update or a clock or time-zone change. */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AdhanAlarm.ACTION_FIRE) {
            if (intent.action == Intent.ACTION_TIME_CHANGED || intent.action == Intent.ACTION_TIMEZONE_CHANGED) AdhanAlarm.clockChanged(context)
            AdhanAlarm.armNext(context, maxOf(System.currentTimeMillis(), AdhanAlarm.handledUpTo(context)))
            return
        }
        val at = intent.getLongExtra("at", 0L)
        val now = System.currentTimeMillis()
        val test = intent.getStringExtra("event")
        // v1.33.3 alarms carried the adhan's title and body instead of an event.
        val legacy = intent.getStringExtra("title")?.let { JSONObject().put("at", at).put("kind", "adhan").put("title", it).put("body", intent.getStringExtra("body") ?: "") }
        val events = when {
            test != null -> if (now - at <= AdhanAlarm.STALE_MS) listOf(JSONObject(test)) else emptyList()
            else -> AdhanAlarm.due(context, now).ifEmpty { if (legacy != null && now - at <= AdhanAlarm.STALE_MS) listOf(legacy) else emptyList() }
        }
        // Notifications turned off for the app (or its ringing channel) in the phone's settings: nothing
        // sounds. Until v1.63 the adhan still played then, with no way to stop it from the tray.
        val muted = !AdhanAlarm.mayRing(context)
        for (e in events) {
            if (muted) {
                AlertLog.add(context, e, e.optLong("at", at), now, "blocked")
                continue
            }
            try {
                AdhanService.start(context, e.toString())
            } catch (_: Exception) {
                AlertLog.add(context, e, e.optLong("at", at), now, "refused")
                AdhanAlarm.fallback(context, e)
            }
        }
        if (test == null) AdhanAlarm.armNext(context, maxOf(now, AdhanAlarm.handledUpTo(context)))
        // A newer version on Google Play: one notification per version (v1.63).
        if (test == null && events.any { it.optString("kind") == "adhan" }) {
            val pending = goAsync()
            UpdateCheck.notifyIfNew(context) { pending.finish() }
        }
    }
}
