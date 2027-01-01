package com.sadaqa.sadaqa_flutter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.concurrent.Executors
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Home-screen widget «مواقيت الصلاة»: the header of the app's home page on the phone's own screen
 * (drawn by [PrayerWidgetArt]) with a live countdown in its ring.
 * The app writes the coming days' times (already worked out with the user's method, Asr and
 * adjustments) into its shared preferences as `flutter.widgetData`, and the ticked prayers as
 * `flutter.tracker`; the widget only reads them. It redraws at each prayer time, and every few
 * minutes while the phone is awake so the ring and the sky move on.
 */
class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = later(context, ids)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = later(context, intArrayOf(id))

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == TICK || intent.action == Intent.ACTION_TIME_CHANGED || intent.action == Intent.ACTION_TIMEZONE_CHANGED) later(context, null)
    }

    /** Draws off the main thread; the broadcast stays open until it is done. */
    private fun later(context: Context, ids: IntArray?) {
        val pending = goAsync()
        draw(context.applicationContext, ids) { pending?.finish() }
    }

    companion object {
        private const val TICK = "com.sadaqa.sadaqa_flutter.WIDGET_TICK"
        private const val MINUTE = 60_000L
        private val keys = arrayOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha")
        private val worker = Executors.newSingleThreadExecutor()

        fun updateAll(context: Context) = draw(context.applicationContext, null) {}

        private fun draw(context: Context, ids: IntArray?, done: () -> Unit) {
            worker.execute {
                try {
                    val m = AppWidgetManager.getInstance(context)
                    val all = ids ?: m.getAppWidgetIds(ComponentName(context, PrayerWidget::class.java))
                    if (all.isNotEmpty()) render(context, m, all)
                } catch (e: Exception) {
                    android.util.Log.w("PrayerWidget", "not drawn", e)
                } finally {
                    done()
                }
            }
        }

        fun ar(s: String) = s.map { if (it in '0'..'9') '٠' + (it - '0') else it }.joinToString("")

        private fun clock(ms: Long): String {
            val c = Calendar.getInstance().apply { timeInMillis = ms }
            val h = c.get(Calendar.HOUR_OF_DAY)
            val h12 = if (h % 12 == 0) 12 else h % 12
            return "${ar("$h12:${c.get(Calendar.MINUTE).toString().padStart(2, '0')}")} ${if (h < 12) "ص" else "م"}"
        }

        private fun dayKey(ms: Long): String {
            val c = Calendar.getInstance().apply { timeInMillis = ms }
            fun two(n: Int) = n.toString().padStart(2, '0')
            return "${c.get(Calendar.YEAR)}-${two(c.get(Calendar.MONTH) + 1)}-${two(c.get(Calendar.DAY_OF_MONTH))}"
        }

        private fun times(d: JSONObject): LongArray { val t: JSONArray = d.getJSONArray("t"); return LongArray(6) { t.getLong(it) } }

        /** The state to draw and the time of the next prayer; null when the app's times have run out. */
        private fun read(context: Context, now: Long): Pair<PrayerWidgetState, Long>? {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val data = JSONObject(prefs.getString("flutter.widgetData", null) ?: return null)
            val list = data.getJSONArray("days")
            val days = List(list.length()) { list.getJSONObject(it) }
            var next = -1
            var nextAt = 0L
            var prevAt = 0L
            find@ for (d in days) for ((i, at) in times(d).withIndex()) {
                if (at <= now) prevAt = at else if (i != 1) { next = i; nextAt = at; break@find }
            }
            if (next < 0) return null
            val key = dayKey(now)
            // As in the app, today's times stay until midnight (the ticks too), though Fajr is next.
            val day = days.firstOrNull { dayKey(times(it)[2]) == key } ?: days.first { times(it)[5] >= nextAt }
            val t = times(day)
            if (prevAt == 0L) prevAt = t[5] - 24 * 60 * MINUTE // before Fajr of the first saved day
            val sky = when {
                now < t[0] || now >= t[5] -> 3
                now < t[1] + 20 * MINUTE -> 0
                now < t[3] -> 1
                now < t[4] + 25 * MINUTE -> 2
                else -> 3
            }
            val done = try {
                val p = JSONObject(prefs.getString("flutter.tracker", null) ?: "{}").optJSONObject(key)?.optJSONObject("prayers")
                keys.indices.filter { p != null && p.optInt(keys[it]) > 0 && dayKey(t[2]) == key }.toSet()
            } catch (_: Exception) { emptySet() }
            return PrayerWidgetState(
                city = data.optString("city"),
                date = day.optString("h"),
                nextName = PrayerWidgetArt.names[next],
                nextClock = clock(nextAt),
                next = next,
                soon = nextAt - now < 15 * MINUTE,
                progress = ((now - prevAt).toFloat() / (nextAt - prevAt)).coerceIn(0f, 1f),
                sky = sky,
                reached = t.indexOfLast { it <= now },
                clocks = t.map { clock(it) },
                done = done,
            ) to nextAt
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val now = System.currentTimeMillis()
            val found = try { read(context, now) } catch (_: Exception) { null }
            for (id in ids) {
                val o = manager.getAppWidgetOptions(id)
                manager.updateAppWidget(id, sized(o) { w, h, share -> views(context, w, h, share, found) })
            }
            val nextAt = found?.second ?: return
            // The prayer itself, the «soon» quarter of an hour before it, or a few minutes on.
            val soonAt = nextAt - 15 * MINUTE + 500
            schedule(context, listOf(nextAt + 1500, soonAt, now + 5 * MINUTE).filter { it > now }.min())
        }

        /** One picture per shape the launcher may show (upright, on its side, folded…). */
        private fun sized(o: Bundle, make: (Float, Float, Int) -> RemoteViews): RemoteViews {
            if (Build.VERSION.SDK_INT >= 31) {
                @Suppress("DEPRECATION")
                val sizes = o.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)?.filter { it.width > 0 && it.height > 0 }?.distinct()?.take(4)
                if (!sizes.isNullOrEmpty()) return RemoteViews(sizes.associateWith { make(it.width, it.height, sizes.size) })
            }
            fun dp(key: String, or: Int) = o.getInt(key).let { if (it > 0) it else or }.toFloat()
            val minW = dp(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 320)
            val maxW = dp(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 480)
            val minH = dp(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 120)
            val maxH = dp(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 180)
            return RemoteViews(make(maxW, minH, 2), make(minW, maxH, 2)) // landscape, portrait
        }

        private fun views(context: Context, w: Float, h: Float, share: Int, found: Pair<PrayerWidgetState, Long>?): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            val dm = context.resources.displayMetrics
            // Android refuses widgets whose pictures pass one and a half screens together: stay near one.
            val room = dm.widthPixels.toFloat() * dm.heightPixels / share
            val scale = min(dm.density, sqrt(room / (w * h)))
            val radius = if (Build.VERSION.SDK_INT >= 31) context.resources.getDimension(android.R.dimen.system_app_widget_background_radius) / dm.density else 24f
            val art = PrayerWidgetArt.draw(context, w, h, scale, radius, found?.first)
            views.setImageViewBitmap(R.id.art, art.bitmap)
            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                views.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
            if (found == null) {
                views.setContentDescription(R.id.art, "مواقيت الصلاة، افتح التطبيق لتحديث المواقيت")
                views.setViewVisibility(R.id.countdown, View.GONE)
                return views
            }
            val (s, nextAt) = found
            views.setContentDescription(R.id.art, "الصلاة القادمة ${s.nextName}، الأذان ${s.nextClock}، ${s.city}، ${s.date}")
            val d = art.digits
            fun px(v: Float) = (v * dm.density).toInt().coerceAtLeast(0)
            views.setViewPadding(R.id.clock, px(d.left), px(d.top), px(w - d.right), px(h - d.bottom))
            views.setTextViewTextSize(R.id.countdown, TypedValue.COMPLEX_UNIT_DIP, art.digitSize)
            views.setTextColor(R.id.countdown, if (s.soon) PrayerWidgetArt.SOON else -1)
            views.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + nextAt - System.currentTimeMillis(), null, true)
            views.setChronometerCountDown(R.id.countdown, true)
            views.setViewVisibility(R.id.countdown, View.VISIBLE)
            return views
        }

        /** Not a waking alarm: while the screen is off it waits, and the widget is right when it is next seen. */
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
