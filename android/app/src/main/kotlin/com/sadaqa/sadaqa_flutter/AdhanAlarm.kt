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
 * When the adhan plays. The app hands over the coming adhans (two weeks, re-planned whenever it plans
 * its reminders); only the next one holds an AlarmManager alarm, because Android caps an app at about
 * 500 alarms and the reminders use most of them. Each adhan arms the one after it, and a reboot, an app
 * update or a clock change arms the next one again. Alarm clocks are exact, ring through Doze and may
 * start the foreground service ([AdhanService]) while the app is in the background.
 */
object AdhanAlarm {
    private const val PREFS = "adhan_plan"
    private const val KEY = "items"
    private const val REQ_NEXT = 7100
    private const val REQ_TEST = 7101
    const val ACTION_FIRE = "com.sadaqa.sadaqa_flutter.ADHAN_FIRE"

    /** An adhan alarm that arrives this late (the clock was moved on, the phone was off) is skipped. */
    const val STALE_MS = 5 * 60 * 1000L

    /** [items]: `{at: epoch ms, title, body}` for each coming adhan; an empty list turns the adhan off. */
    fun setPlan(context: Context, items: List<Map<*, *>>) {
        val arr = JSONArray()
        for (m in items) {
            val at = (m["at"] as? Number)?.toLong() ?: continue
            arr.put(JSONObject().put("at", at).put("title", m["title"]?.toString() ?: "").put("body", m["body"]?.toString() ?: ""))
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, arr.toString()).apply()
        armNext(context, System.currentTimeMillis())
    }

    /** Arms the first adhan after [after]; with none left, takes the alarm down. */
    fun armNext(context: Context, after: Long) {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
        var next: JSONObject? = null
        if (raw != null) {
            val arr = try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                val at = o.getLong("at")
                if (at > after && (next == null || at < next.getLong("at"))) next = o
            }
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (next == null) {
            pending(context, REQ_NEXT, 0, "", "", false, PendingIntent.FLAG_NO_CREATE)?.let { am.cancel(it); it.cancel() }
            return
        }
        val at = next.getLong("at")
        arm(context, am, at, pending(context, REQ_NEXT, at, next.optString("title"), next.optString("body"), false, PendingIntent.FLAG_UPDATE_CURRENT)!!)
    }

    /** «جرّب»: one adhan at [at], outside the plan. */
    fun test(context: Context, at: Long, title: String, body: String) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        arm(context, am, at, pending(context, REQ_TEST, at, title, body, true, PendingIntent.FLAG_UPDATE_CURRENT)!!)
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

    private fun pending(context: Context, req: Int, at: Long, title: String, body: String, test: Boolean, flag: Int): PendingIntent? {
        val i = Intent(context, AdhanReceiver::class.java).setAction(ACTION_FIRE)
            .putExtra("at", at).putExtra("title", title).putExtra("body", body).putExtra("test", test)
        return PendingIntent.getBroadcast(context, req, i, flag or PendingIntent.FLAG_IMMUTABLE)
    }

    /**
     * Only if Android refuses to start the service (it shouldn't from an alarm clock): the old way,
     * the adhan as the notification's sound, so the prayer time is never silent.
     */
    fun fallback(context: Context, title: String, body: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val id = "adhan_fallback"
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(id) == null) {
            val ch = NotificationChannel(id, "الأذان (احتياطي)", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(
                Uri.parse("android.resource://${context.packageName}/${R.raw.adhan}"),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
            )
            nm.createNotificationChannel(ch)
        }
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, id) else @Suppress("DEPRECATION") Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        b.setSmallIcon(R.drawable.ic_stat_sadaqa).setContentTitle(title).setContentText(body).setAutoCancel(true)
        nm.notify(4200001, b.build())
    }
}

/** The adhan's alarm, and re-arming it after a reboot, an app update or a clock or time-zone change. */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AdhanAlarm.ACTION_FIRE) {
            AdhanAlarm.armNext(context, System.currentTimeMillis())
            return
        }
        val at = intent.getLongExtra("at", 0L)
        val now = System.currentTimeMillis()
        val title = intent.getStringExtra("title") ?: "🕌 الأذان"
        val body = intent.getStringExtra("body") ?: ""
        if (now - at <= AdhanAlarm.STALE_MS) {
            try {
                AdhanService.start(context, title, body)
            } catch (_: Exception) {
                AdhanAlarm.fallback(context, title, body)
            }
        }
        if (!intent.getBooleanExtra("test", false)) AdhanAlarm.armNext(context, maxOf(at, now))
    }
}
