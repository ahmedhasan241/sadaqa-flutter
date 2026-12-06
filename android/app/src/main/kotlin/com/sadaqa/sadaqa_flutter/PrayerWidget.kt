package com.sadaqa.sadaqa_flutter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

/**
 * Home-screen widget «مواقيت الصلاة»: next prayer with a live countdown and the day's five times.
 * The app writes the coming days' times (already worked out with the user's method, Asr and
 * adjustments) into its shared preferences as `flutter.widgetData`; the widget only reads them,
 * and wakes itself at each prayer time to move on to the next one.
 */
class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context, manager, ids)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == TICK || intent.action == Intent.ACTION_TIME_CHANGED || intent.action == Intent.ACTION_TIMEZONE_CHANGED) updateAll(context)
    }

    companion object {
        private const val TICK = "com.sadaqa.sadaqa_flutter.WIDGET_TICK"
        private val names = arrayOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
        private val five = intArrayOf(0, 2, 3, 4, 5) // indexes of the five prayers in a day's six times
        private val nameIds = intArrayOf(R.id.n0, R.id.n1, R.id.n2, R.id.n3, R.id.n4)
        private val timeIds = intArrayOf(R.id.t0, R.id.t1, R.id.t2, R.id.t3, R.id.t4)
        private val cellIds = intArrayOf(R.id.c0, R.id.c1, R.id.c2, R.id.c3, R.id.c4)

        fun updateAll(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, PrayerWidget::class.java))
            if (ids.isNotEmpty()) render(context, m, ids)
        }

        private fun ar(s: String) = s.map { if (it in '0'..'9') '٠' + (it - '0') else it }.joinToString("")

        private fun clock(ms: Long, withSuffix: Boolean): String {
            val c = Calendar.getInstance().apply { timeInMillis = ms }
            val h = c.get(Calendar.HOUR_OF_DAY)
            val h12 = if (h % 12 == 0) 12 else h % 12
            val t = ar("$h12:${c.get(Calendar.MINUTE).toString().padStart(2, '0')}")
            return if (withSuffix) "$t ${if (h < 12) "ص" else "م"}" else t
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (open != null) {
                views.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
            val now = System.currentTimeMillis()
            var nextAt = -1L
            try {
                val raw = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.widgetData", null)
                    ?: throw IllegalStateException("no data")
                val data = JSONObject(raw)
                val days = data.getJSONArray("days")
                // The day whose prayers are still ahead (today until Isha, then tomorrow).
                var day: JSONObject? = null
                var next = -1
                loop@ for (i in 0 until days.length()) {
                    val d = days.getJSONObject(i)
                    val t = d.getJSONArray("t")
                    for (k in five) if (t.getLong(k) > now) { day = d; next = k; break@loop }
                }
                if (day == null) throw IllegalStateException("old data")
                val t = day.getJSONArray("t")
                nextAt = t.getLong(next)
                views.setTextViewText(R.id.title, "الصلاة القادمة")
                views.setTextViewText(R.id.next_time, "${names[next]} ${clock(nextAt, true)}")
                views.setTextViewText(R.id.date, day.optString("h"))
                views.setTextViewText(R.id.city, data.optString("city"))
                val left = nextAt - now
                views.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + left, "بعد %s", true)
                if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(R.id.countdown, true)
                views.setViewVisibility(R.id.countdown, View.VISIBLE)
                for (i in five.indices) {
                    val k = five[i]
                    views.setTextViewText(nameIds[i], names[k])
                    views.setTextViewText(timeIds[i], clock(t.getLong(k), false))
                    views.setInt(cellIds[i], "setBackgroundResource", if (k == next) R.drawable.widget_chip else 0)
                }
            } catch (e: Exception) {
                views.setTextViewText(R.id.title, "مواقيت الصلاة")
                views.setTextViewText(R.id.next_time, "افتح التطبيق")
                views.setTextViewText(R.id.date, "")
                views.setTextViewText(R.id.city, "لتحديث المواقيت")
                views.setViewVisibility(R.id.countdown, View.GONE)
            }
            manager.updateAppWidget(ids, views)
            if (nextAt > 0) schedule(context, nextAt + 1500)
        }

        /** Wakes the widget just after the next prayer so it moves on to the one after. */
        private fun schedule(context: Context, at: Long) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = PendingIntent.getBroadcast(
                context, 7301,
                Intent(context, PrayerWidget::class.java).setAction(TICK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            try {
                am.setExact(AlarmManager.RTC, at, pi)
            } catch (e: SecurityException) {
                am.set(AlarmManager.RTC, at, pi)
            }
        }
    }
}
