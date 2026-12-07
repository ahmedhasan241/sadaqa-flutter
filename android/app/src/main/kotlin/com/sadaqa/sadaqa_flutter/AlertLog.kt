package com.sadaqa.sadaqa_flutter

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * «سجل التنبيهات»: when each alert the app plays really rang, against the minute it was planned for,
 * and how it ended (stopped, snoozed, turned over, a call, its own limit…), so «it rang at the wrong
 * time» can be seen instead of guessed. The last [MAX] entries, oldest first.
 *
 * An entry: at (planned, epoch ms), t (when it started or was handled), end (when the sound ended, if
 * it played), how (stop | snooze | flip | call | done | limit | replaced | busy | late | expired |
 * silent | refused | error | mission | held), kind, title, test (a «جرّب»). See [held] for `n` and `to`.
 */
object AlertLog {
    private const val PREFS = "alert_log"
    private const val KEY = "items"
    private const val MAX = 150

    @Synchronized
    fun add(context: Context, e: JSONObject, at: Long, t: Long, how: String, end: Long = 0L) {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val arr = try {
            JSONArray(p.getString(KEY, null) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        val o = JSONObject()
            .put("at", at)
            .put("t", t)
            .put("how", how)
            .put("kind", e.optString("kind", "adhan"))
            .put("title", e.optString("title"))
        if (end > 0) o.put("end", end)
        if (e.optBoolean("test")) o.put("test", true)
        arr.put(o)
        val out = JSONArray()
        for (i in maxOf(0, arr.length() - MAX) until arr.length()) out.put(arr.get(i))
        p.edit().putString(KEY, out.toString()).apply()
    }

    /**
     * A planned notification (salawat, dhikr, reminder…) that arrived too late and was not shown
     * ([com.dexterous.flutterlocalnotifications.LateNotificationGate]). The ones that arrive together
     * (the phone held them back, the clock was moved on) share one entry: kind `notes`, how `held`,
     * `n` of them, planned from `at` to `to`, the last one handled at `t`.
     */
    @Synchronized
    fun held(context: Context, at: Long, t: Long, title: String) {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val arr = try {
            JSONArray(p.getString(KEY, null) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        // The adhan's own late events (`late`) may be logged in between: look past them.
        var prev: JSONObject? = null
        for (i in arr.length() - 1 downTo maxOf(0, arr.length() - 20)) {
            val o = arr.optJSONObject(i) ?: continue
            if (t - o.optLong("t") !in 0..120_000L) break
            if (o.optString("how") == "held") {
                prev = o
                break
            }
        }
        if (prev != null) {
            prev.put("n", prev.optInt("n", 1) + 1)
                .put("t", t)
                .put("at", minOf(prev.optLong("at"), at))
                .put("to", maxOf(prev.optLong("to", prev.optLong("at")), at))
                .put("title", "")
            p.edit().putString(KEY, arr.toString()).apply()
            return
        }
        add(context, JSONObject().put("kind", "notes").put("title", title), at, t, "held")
    }

    fun all(context: Context): String = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: "[]"

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }
}
