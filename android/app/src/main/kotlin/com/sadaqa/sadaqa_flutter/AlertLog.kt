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
 * silent | refused | error | mission), kind, title, test (a «جرّب»).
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

    fun all(context: Context): String = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: "[]"

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }
}
