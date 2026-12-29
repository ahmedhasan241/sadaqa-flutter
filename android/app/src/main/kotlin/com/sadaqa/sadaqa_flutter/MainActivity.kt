package com.sadaqa.sadaqa_flutter

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import com.dexterous.flutterlocalnotifications.NotifPlan
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import org.json.JSONObject
import java.io.File

// AudioServiceActivity keeps surahs, radio and podcasts playing in the background with media controls.
class MainActivity : AudioServiceActivity() {
    private var channel: MethodChannel? = null
    private var route: String? = null
    private var pickResult: MethodChannel.Result? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        takeRoute(intent, restored = savedInstanceState != null)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takeRoute(intent)
        route?.let { r ->
            channel?.invokeMethod("route", r)
            route = null
        }
    }

    /** A ringing alert's notification (or the alarm over the lock screen) names the screen to open. */
    private fun takeRoute(i: Intent?, restored: Boolean = false) {
        if (i?.action == AdhanService.ACTION_OPEN) i.getStringExtra("route")?.let { route = it }
        // A ghars:// link (lib/services/app_link.dart). Restored, or reopened from the recent apps, the old link comes
        // again: not then.
        if (i?.action == Intent.ACTION_VIEW && !restored && i.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) route = i.dataString
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // v1.63: is a newer version on Google Play? (lib/services/app_update.dart)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/update").setMethodCallHandler { call, result ->
            if (call.method == "check") {
                UpdateCheck.check(applicationContext) { available, code -> result.success(mapOf("available" to available, "code" to code)) }
            } else {
                result.notImplemented()
            }
        }
        // The app saved new prayer times: redraw the home-screen widget.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/widget").setMethodCallHandler { call, result ->
            if (call.method == "update") {
                PrayerWidget.updateAll(applicationContext)
                result.success(null)
            } else if (call.method == "playing") {
                NowPlayingWidget.updateAll(applicationContext)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        // «مقطع من القرآن»: the ayah video is encoded off the main thread; progress goes back as «progress».
        val video = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/video")
        video.setMethodCallHandler { call, result ->
            when (call.method) {
                "make" -> {
                    val segs = (call.argument<List<Map<*, *>>>("segments") ?: emptyList()).map {
                        AyahVideo.Segment(it["image"] as String, it["audio"] as String?, (it["ms"] as Number?)?.toLong() ?: 0L)
                    }
                    val out = call.argument<String>("out")!!
                    val w = call.argument<Number>("width")?.toInt() ?: 1080
                    val h = call.argument<Number>("height")?.toInt() ?: 1920
                    val fps = call.argument<Number>("fps")?.toInt() ?: 15
                    Thread {
                        try {
                            AyahVideo.make(segs, out, w, h, fps) { f -> main.post { video.invokeMethod("progress", f) } }
                            main.post { result.success(out) }
                        } catch (e: AyahVideo.Cancelled) {
                            main.post { result.error("cancelled", null, null) }
                        } catch (e: Throwable) {
                            main.post { result.error("video", e.toString(), null) }
                        }
                    }.start()
                }
                "cancel" -> {
                    AyahVideo.cancelled = true
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // The reminders' plan, written on a background queue (one call at a time): on the main thread it froze
        // slow phones; see NotifPlan.
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val batch = ArrayList<Map<String, Any?>>()
        MethodChannel(messenger, "sadaqa/plan", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            val ctx = applicationContext
            try {
                when (call.method) {
                    "adhan" -> {
                        AdhanAlarm.setPlan(ctx, call.argument<List<Map<*, *>>>("items") ?: emptyList())
                        result.success(AdhanAlarm.canExact(ctx))
                    }
                    "begin" -> {
                        batch.clear()
                        result.success(null)
                    }
                    "add" -> {
                        batch.addAll(call.argument<List<Map<String, Any?>>>("items") ?: emptyList())
                        result.success(null)
                    }
                    "commit" -> {
                        val n = NotifPlan.replace(ctx, batch)
                        batch.clear()
                        result.success(n)
                    }
                    "cancel" -> {
                        NotifPlan.cancel(ctx, call.argument<List<Int>>("ids") ?: emptyList())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("plan", e.toString(), null)
            }
        }
        // The adhan and the sounding alerts are played by AdhanService (a foreground service), not as
        // notification sounds; see lib/services/adhan.dart.
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/adhan")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            val ctx = applicationContext
            when (call.method) {
                "test" -> {
                    val e = JSONObject(call.argument<Map<*, *>>("event") ?: emptyMap<String, Any>()).put("test", true)
                    AdhanAlarm.test(ctx, call.argument<Number>("at")?.toLong() ?: System.currentTimeMillis(), e)
                    result.success(true)
                }
                "stop" -> {
                    AdhanService.stop(ctx, call.argument<String>("how") ?: "stop")
                    result.success(null)
                }
                "log" -> result.success(AlertLog.all(ctx))
                "clearLog" -> {
                    AlertLog.clear(ctx)
                    result.success(null)
                }
                "snooze" -> {
                    val on = AdhanService.playing
                    AdhanService.snooze(ctx)
                    result.success(on)
                }
                "clearSnoozes" -> {
                    AdhanAlarm.clearSnoozes(ctx)
                    result.success(null)
                }
                "playing" -> result.success(AdhanService.playing)
                "current" -> result.success(AdhanService.current)
                "next" -> result.success(AdhanAlarm.next(ctx, System.currentTimeMillis())?.toString())
                "takeRoute" -> {
                    result.success(route)
                    route = null
                }
                "preview" -> {
                    Preview.play(ctx, call.argument<String>("sound") ?: "raw:adhan", call.argument<Number>("volume")?.toInt() ?: -1) { state -> main.post { channel?.invokeMethod("preview", state) } }
                    result.success(null)
                }
                "stopPreview" -> {
                    Preview.stop(ctx)
                    result.success(null)
                }
                "pickTone" -> pickTone(call.argument<String>("type") ?: "alarm", call.argument<String>("current"), result)
                "pickFile" -> pickFile(result)
                "toneTitle" -> result.success(toneTitle(call.argument<String>("uri") ?: ""))
                "status" -> result.success(status())
                "setAlarmVolume" -> {
                    val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                    try {
                        am.setStreamVolume(AudioManager.STREAM_ALARM, Math.round(max * (call.argument<Number>("percent")?.toInt() ?: 80) / 100f), AudioManager.FLAG_SHOW_UI)
                    } catch (_: Exception) {
                    }
                    result.success(null)
                }
                "open" -> {
                    result.success(open(call.argument<String>("what") ?: "app"))
                }
                else -> result.notImplemented()
            }
        }
    }

    // ---- What can silence an alert: the «فحص التنبيهات» screen ----

    private fun status(): Map<String, Any?> {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val filter = nm.currentInterruptionFilter
        // Do Not Disturb: off, or on but letting alarms through.
        var dndAlarms = filter == NotificationManager.INTERRUPTION_FILTER_ALL || filter == NotificationManager.INTERRUPTION_FILTER_ALARMS || filter == NotificationManager.INTERRUPTION_FILTER_UNKNOWN
        if (filter == NotificationManager.INTERRUPTION_FILTER_PRIORITY && Build.VERSION.SDK_INT >= 28) {
            dndAlarms = try {
                nm.notificationPolicy.priorityCategories and NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS != 0
            } catch (_: Exception) {
                true
            }
        }
        return mapOf(
            "notifications" to nm.areNotificationsEnabled(),
            "exact" to AdhanAlarm.canExact(this),
            "fullScreen" to (if (Build.VERSION.SDK_INT >= 34) nm.canUseFullScreenIntent() else true),
            "battery" to pm.isIgnoringBatteryOptimizations(packageName),
            "alarmVolume" to am.getStreamVolume(AudioManager.STREAM_ALARM),
            "alarmMax" to am.getStreamMaxVolume(AudioManager.STREAM_ALARM),
            "dnd" to (filter != NotificationManager.INTERRUPTION_FILTER_ALL && filter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN),
            "dndAlarms" to dndAlarms,
            "powerSave" to pm.isPowerSaveMode,
            "channel" to (if (Build.VERSION.SDK_INT >= 26) (nm.getNotificationChannel("alert_sound")?.importance ?: -1) != NotificationManager.IMPORTANCE_NONE else true),
            "manufacturer" to Build.MANUFACTURER,
            "sdk" to Build.VERSION.SDK_INT,
            // LateNotificationGate is in place (v1.64: it plays the sounds of the salawat, adhkar and reminders).
            "gate" to (Build.VERSION.SDK_INT >= 28 && applicationInfo.appComponentFactory == NotifGateFactory::class.java.name),
        )
    }

    private fun open(what: String): Boolean {
        val pkg = Uri.parse("package:$packageName")
        val tries = when (what) {
            "battery" -> listOf(
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            )
            "exact" -> if (Build.VERSION.SDK_INT >= 31) listOf(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, pkg)) else emptyList()
            "fullScreen" -> if (Build.VERSION.SDK_INT >= 34) listOf(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, pkg)) else emptyList()
            "notifications" -> if (Build.VERSION.SDK_INT >= 26) listOf(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)) else emptyList()
            "channel" -> if (Build.VERSION.SDK_INT >= 26) listOf(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName).putExtra(Settings.EXTRA_CHANNEL_ID, "alert_sound")) else emptyList()
            "dnd" -> listOf(Intent(Settings.ACTION_ZEN_MODE_PRIORITY_SETTINGS), Intent(Settings.ACTION_SOUND_SETTINGS))
            "sound" -> listOf(Intent(Settings.ACTION_SOUND_SETTINGS))
            else -> emptyList()
        } + Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)
        for (i in tries) {
            try {
                startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }

    // ---- Choosing a sound: the phone's tones, or any audio file ----

    private fun pickTone(type: String, current: String?, result: MethodChannel.Result) {
        val t = when (type) {
            "ringtone" -> RingtoneManager.TYPE_RINGTONE
            "notification" -> RingtoneManager.TYPE_NOTIFICATION
            else -> RingtoneManager.TYPE_ALARM
        }
        val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, t)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "اختر النغمة")
        if (current != null) i.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(current))
        pickResult?.success(null)
        pickResult = result
        try {
            startActivityForResult(i, REQ_TONE)
        } catch (_: Exception) {
            pickResult = null
            result.success(null)
        }
    }

    private fun pickFile(result: MethodChannel.Result) {
        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*")
        pickResult?.success(null)
        pickResult = result
        try {
            startActivityForResult(i, REQ_FILE)
        } catch (_: Exception) {
            pickResult = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_TONE && requestCode != REQ_FILE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val r = pickResult ?: return
        pickResult = null
        if (resultCode != RESULT_OK || data == null) {
            r.success(null)
            return
        }
        if (requestCode == REQ_TONE) {
            @Suppress("DEPRECATION")
            val uri: Uri? = if (Build.VERSION.SDK_INT >= 33) data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java) else data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            r.success(uri?.let { mapOf("ref" to "uri:$it", "name" to toneTitle(it.toString())) })
            return
        }
        // A copy in the app's own files: the picked file may move, and the service plays it with no
        // permission to the original.
        val uri = data.data ?: return r.success(null)
        Thread {
            val out = try {
                var name = "صوت"
                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c -> if (c.moveToFirst()) name = c.getString(0) ?: name }
                val dir = File(filesDir, "sounds").apply { mkdirs() }
                val safe = name.replace(Regex("[^\\p{L}\\p{N}._ -]"), "_").take(80)
                val f = File(dir, "${System.currentTimeMillis()}_$safe")
                contentResolver.openInputStream(uri)?.use { input -> f.outputStream().use { input.copyTo(it) } }
                if (f.length() == 0L) null else mapOf("ref" to "file:${f.absolutePath}", "name" to name.substringBeforeLast('.'))
            } catch (_: Exception) {
                null
            }
            main.post { r.success(out) }
        }.start()
    }

    private fun toneTitle(uri: String): String = try {
        RingtoneManager.getRingtone(this, Uri.parse(uri))?.getTitle(this) ?: "نغمة"
    } catch (_: Exception) {
        "نغمة"
    }

    companion object {
        private const val REQ_TONE = 7201
        private const val REQ_FILE = 7202
    }
}

/** «استمع»: one sound at a time, on the alarm stream at the volume being chosen (put back after). */
object Preview {
    private var player: MediaPlayer? = null
    private var saved = -1
    private var set = -1

    fun play(context: Context, sound: String, volume: Int, onState: (String) -> Unit) {
        stop(context)
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (volume > 0) {
            val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            saved = am.getStreamVolume(AudioManager.STREAM_ALARM)
            set = maxOf(1, Math.round(max * volume / 100f))
            try {
                am.setStreamVolume(AudioManager.STREAM_ALARM, set, 0)
            } catch (_: Exception) {
                saved = -1
            }
        }
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            val v = sound.substringAfter(':', "")
            when (sound.substringBefore(':')) {
                "raw" -> {
                    val id = context.resources.getIdentifier(v, "raw", context.packageName).takeIf { it != 0 } ?: R.raw.adhan
                    context.resources.openRawResourceFd(id).use { fd -> mp.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length) }
                }
                "file" -> mp.setDataSource(v)
                "uri", "url" -> mp.setDataSource(context, Uri.parse(v))
                "tone" -> mp.setDataSource(context, AdhanService.toneUri(context, v))
                else -> throw IllegalArgumentException(sound)
            }
            mp.setOnPreparedListener {
                it.start()
                onState("playing")
            }
            mp.setOnCompletionListener {
                stop(context)
                onState("ended")
            }
            mp.setOnErrorListener { _, _, _ ->
                stop(context)
                onState("error")
                true
            }
            player = mp
            onState("loading")
            mp.prepareAsync()
        } catch (_: Exception) {
            stop(context)
            onState("error")
        }
    }

    fun stop(context: Context) {
        player?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }
            it.release()
        }
        player = null
        if (saved >= 0) {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            try {
                if (am.getStreamVolume(AudioManager.STREAM_ALARM) == set) am.setStreamVolume(AudioManager.STREAM_ALARM, saved, 0)
            } catch (_: Exception) {
            }
        }
        saved = -1
        set = -1
    }
}
