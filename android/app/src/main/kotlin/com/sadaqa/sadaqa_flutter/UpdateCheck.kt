package com.sadaqa.sadaqa_flutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Asks Google Play whether a newer version of the app is out (v1.63). The app asks on opening
 * (lib/services/app_update.dart shows its own sheet); [notifyIfNew] runs when an adhan is due, so a
 * person who rarely opens the app still hears of it: one notification per new version, looked up at
 * most every six hours. Play answers only for an app installed from Play; otherwise nothing happens.
 */
object UpdateCheck {
    private const val CHANNEL = "app_update"
    private const val NOTIFICATION_ID = 4400000
    private const val PREFS = "update_check"
    private const val EVERY_MS = 6 * 3600 * 1000L

    /** [done] gets (is a newer version on Play, its version code). Always called, once. */
    fun check(context: Context, done: (Boolean, Int) -> Unit) {
        val once = AtomicBoolean(false)
        fun answer(a: Boolean, code: Int) {
            if (once.compareAndSet(false, true)) done(a, code)
        }
        Handler(Looper.getMainLooper()).postDelayed({ answer(false, 0) }, 8000)
        try {
            AppUpdateManagerFactory.create(context).appUpdateInfo
                .addOnSuccessListener { i -> answer(i.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE, i.availableVersionCode()) }
                .addOnFailureListener { answer(false, 0) }
        } catch (_: Exception) {
            answer(false, 0)
        }
    }

    fun notifyIfNew(context: Context, done: () -> Unit) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        if (now - prefs.getLong("lookedAt", 0L) < EVERY_MS) {
            done()
            return
        }
        prefs.edit().putLong("lookedAt", now).apply()
        check(context) { available, code ->
            if (available && code > 0 && prefs.getInt("notified", 0) != code) {
                try {
                    show(context)
                    prefs.edit().putInt("notified", code).apply()
                } catch (_: Exception) {
                }
            }
            done()
        }
    }

    private fun show(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            val ch = NotificationChannel(CHANNEL, "تحديثات التطبيق", NotificationManager.IMPORTANCE_DEFAULT)
            ch.description = "إشعار واحد عند صدور نسخة جديدة من غَرْس"
            ch.setSound(null, null)
            ch.enableVibration(false)
            nm.createNotificationChannel(ch)
        }
        val store = Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=${context.packageName}"))
            .setPackage("com.android.vending")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val target = if (store.resolveActivity(context.packageManager) != null) store else Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pi = PendingIntent.getActivity(context, 44, target, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(context)
        b.setSmallIcon(R.drawable.ic_stat_sadaqa)
            .setLargeIcon(BitmapFactory.decodeResource(context.resources, R.drawable.notif_prayer))
            .setColor(0xFF4A5D23.toInt())
            .setContentTitle("نسخة جديدة من «غَرْس»")
            .setContentText("اضغط هنا لتحديث التطبيق من Google Play")
            .setAutoCancel(true)
            .setContentIntent(pi)
        nm.notify(NOTIFICATION_ID, b.build())
    }
}
