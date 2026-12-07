package com.sadaqa.sadaqa_flutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * After a reboot (or an app update), flutter_local_notifications sets every notification it had
 * planned again — including those whose moment passed while the phone was off, which Android then
 * shows all at once: a burst of salawat, adhkar, «هل صلّيت؟» and reminders right after switching the
 * phone on, at the wrong time (many phones also restart themselves at night). This takes the
 * passed ones out of its list first, then lets it set the rest as before. The app plans everything
 * afresh the next time it opens.
 */
class NotifRestore : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            prune(context)
        } catch (_: Exception) {
        }
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    companion object {
        /** flutter_local_notifications' own store of planned notifications. */
        private const val PREFS = "scheduled_notifications"
        private const val KEY = "scheduled_notifications"

        /** Drops the one-off notifications planned for more than a minute ago. Returns how many. */
        fun prune(context: Context, now: Long = System.currentTimeMillis()): Int {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val raw = p.getString(KEY, null) ?: return 0
            val all = JSONArray(raw)
            val keep = JSONArray()
            for (i in 0 until all.length()) {
                val o = all.optJSONObject(i) ?: continue
                val repeats = !o.isNull("repeatInterval") || !o.isNull("repeatIntervalMilliseconds") || !o.isNull("matchDateTimeComponents")
                val whenText = o.optString("scheduledDateTime")
                val zone = o.optString("timeZoneName")
                if (!repeats && whenText.isNotEmpty() && zone.isNotEmpty()) {
                    val at = try {
                        ZonedDateTime.of(LocalDateTime.parse(whenText), ZoneId.of(zone)).toInstant().toEpochMilli()
                    } catch (_: Exception) {
                        Long.MAX_VALUE
                    }
                    if (at < now - 60_000L) continue
                }
                keep.put(o)
            }
            val dropped = all.length() - keep.length()
            if (dropped > 0) p.edit().putString(KEY, keep.toString()).commit()
            return dropped
        }
    }
}
