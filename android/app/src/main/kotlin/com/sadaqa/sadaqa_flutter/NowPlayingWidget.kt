package com.sadaqa.sadaqa_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Home-screen widget «يُتلى الآن»: the surah, episode or radio playing (or last played), with
 * previous / play-pause / next. The app writes `flutter.nowPlaying` into its shared preferences
 * (lib/services/player.dart); the buttons are media-button presses for the app's audio service,
 * the same as a headset's. Tapping the title opens the app, which comes back where it stopped.
 */
class NowPlayingWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context, manager, ids)

    companion object {
        fun updateAll(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, NowPlayingWidget::class.java))
            if (ids.isNotEmpty()) render(context, m, ids)
        }

        private fun mediaButton(context: Context, code: Int): PendingIntent {
            val i = Intent(Intent.ACTION_MEDIA_BUTTON)
                .setComponent(ComponentName(context, "com.ryanheise.audioservice.MediaButtonReceiver"))
                .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, code))
            return PendingIntent.getBroadcast(context, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val views = RemoteViews(context.packageName, R.layout.now_playing_widget)
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (open != null) {
                views.setOnClickPendingIntent(R.id.np_info, PendingIntent.getActivity(context, 1, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
            val raw = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.nowPlaying", null)
            val j = try { if (raw == null || raw == "null") null else JSONObject(raw) } catch (_: Exception) { null }
            if (j == null) {
                views.setTextViewText(R.id.np_title, "لا شيء يُتلى الآن")
                views.setTextViewText(R.id.np_sub, "اضغط لتختار قارئًا أو سورة")
                views.setViewVisibility(R.id.np_controls, View.GONE)
            } else {
                views.setTextViewText(R.id.np_title, j.optString("title"))
                views.setTextViewText(R.id.np_sub, j.optString("subtitle"))
                views.setViewVisibility(R.id.np_controls, View.VISIBLE)
                val playing = j.optBoolean("playing")
                views.setImageViewResource(R.id.np_play, if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play)
                views.setContentDescription(R.id.np_play, if (playing) "إيقاف مؤقت" else "تشغيل")
                views.setOnClickPendingIntent(R.id.np_play, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
                views.setOnClickPendingIntent(R.id.np_prev, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS))
                views.setOnClickPendingIntent(R.id.np_next, mediaButton(context, KeyEvent.KEYCODE_MEDIA_NEXT))
            }
            for (id in ids) manager.updateAppWidget(id, views)
        }
    }
}
