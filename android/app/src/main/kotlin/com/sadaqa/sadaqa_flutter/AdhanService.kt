package com.sadaqa.sadaqa_flutter

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import org.json.JSONObject
import java.io.File

/**
 * Plays the adhan and every alert that has a sound of its own (the alarm before the prayer, the
 * reminder before the adhan, the iqama, the person's own alerts), each with its own sound and volume.
 *
 * Until v1.33.2 these were notification sounds. Android plays a notification's sound itself and cuts
 * it the moment the user pays the notification any attention (the shade, a touch, a swipe, a volume
 * key, unlocking on many phones), and the app's re-planning took the ringing alert down too.
 * Here the app plays them in a foreground service on the alarm stream: taps, the shade, other apps
 * and other sounds don't stop them. They stop on «إيقاف», when the sound ends (unless it repeats
 * until stopped), at the event's own limit (an alarm stops a minute before the adhan), when the phone
 * is turned face down (if chosen), or for a phone call. Do Not Disturb still mutes the alarm stream
 * when it doesn't allow alarms.
 *
 * An event (JSON, built by the app in lib/services/sounds.dart):
 *   at, kind (adhan | alarm | pre | iqama | custom), title, body, extra (shown under the body),
 *   sound (raw:<name> | file:<path> | uri:<content uri> | tone:alarm|ringtone|notification | url:<https> | none),
 *   volume (-1 = the phone's alarm volume, else 1..100 % of the maximum, set while it plays and put back after),
 *   fade (seconds to rise from low to full), loop (repeat until stopped), maxMs (stop after; 0 = none),
 *   vibrate, flip (face down stops it), route (screen to open), fullScreen, snooze (minutes; 0 = none),
 *   until (no snooze past this moment), keep (leave a plain notification behind when the sound ends).
 */
class AdhanService : Service() {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var event = JSONObject()
    private var savedVolume = -1
    private var setVolume = -1
    private var stopping = false

    /**
     * How loud the player itself plays, on top of the stream volume. When the alert follows the phone's
     * alarm volume (often at its loudest), the adhan and the alarm play a little below it and the short
     * reminders lower still: people found them too loud (v1.63). A volume the person set is kept as is.
     */
    private var gain = 1f
    private val handler = Handler(Looper.getMainLooper())
    private val audio by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }
    private val vibrator by lazy { getSystemService(Context.VIBRATOR_SERVICE) as Vibrator }
    private var sensors: SensorManager? = null

    private val attrs: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    /** Other apps taking the audio don't stop it; only a phone or VoIP call does. */
    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) handler.postDelayed({ if (inCall()) finish("call") }, 800)
    }

    private val callWatch = object : Runnable {
        override fun run() {
            if (!playing) return
            if (inCall()) finish("call") else handler.postDelayed(this, 1000)
        }
    }

    /** «اقلب الهاتف»: turned face down (after having been face up) for most of a second. */
    private val flip = object : SensorEventListener {
        var wasUp = false
        var downSince = 0L
        override fun onSensorChanged(e: SensorEvent) {
            val z = e.values[2]
            if (z > 4f) {
                wasUp = true
                downSince = 0L
            } else if (z < -8f && wasUp) {
                if (downSince == 0L) downSince = System.currentTimeMillis()
                if (System.currentTimeMillis() - downSince > 700) handler.post { finish("flip") }
            } else {
                downSince = 0L
            }
        }

        override fun onAccuracyChanged(s: Sensor?, a: Int) {}
    }

    private fun inCall() = audio.mode == AudioManager.MODE_IN_CALL || audio.mode == AudioManager.MODE_IN_COMMUNICATION || audio.mode == AudioManager.MODE_RINGTONE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                finish(intent.getStringExtra("how") ?: "stop")
                return START_NOT_STICKY
            }
            ACTION_SNOOZE -> {
                // Too close to the adhan for another ring: say so, rather than go quiet with no word.
                if (playing && !AdhanAlarm.snooze(this, event)) {
                    leaveNotification(JSONObject(event.toString()).put("body", "لا غفوة هذه المرة: الأذان قريب، فلن يرن المنبه مرة أخرى").put("extra", ""))
                }
                finish("snooze")
                return START_NOT_STICKY
            }
            // The user swiped the notification away (allowed for foreground services on Android 14+):
            // that stops it, like «إيقاف». Only an alarm with a wake-up task comes back, since it stops
            // once the task is done in the app.
            ACTION_RESHOW -> {
                if (playing && event.optString("mission").isNotEmpty()) notifyNow() else if (playing) finish("dismiss") else stopSelf()
                return START_NOT_STICKY
            }
        }
        val next = try {
            JSONObject(intent?.getStringExtra(EXTRA_EVENT) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        if (!next.has("kind")) next.put("kind", "adhan")
        val now = System.currentTimeMillis()
        // A quieter kind never cuts a louder one off: it only leaves its notification.
        if (playing && AdhanAlarm.rank(next) < AdhanAlarm.rank(event)) {
            foreground(event)
            leaveNotification(next)
            AlertLog.add(this, next, next.optLong("at", now), now, "busy")
            return START_NOT_STICKY
        }
        if (playing) {
            if (startedAt > 0) AlertLog.add(this, event, event.optLong("at", startedAt), startedAt, "replaced", now)
            stopSound()
        }
        event = next
        stopping = false
        startedAt = now
        // Within seconds of startForegroundService, before anything else.
        foreground(event)
        if (inCall()) {
            finish("call")
            return START_NOT_STICKY
        }
        if (event.optString("sound") == "none" || (event.optInt("volume", -1) == 0 && !event.optBoolean("vibrate"))) {
            finish("silent")
            return START_NOT_STICKY
        }
        play()
        return START_NOT_STICKY
    }

    /** When the current sound started (0 = nothing to log). */
    private var startedAt = 0L

    private fun foreground(e: JSONObject) {
        val n = build(e)
        if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIFICATION_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK) else startForeground(NOTIFICATION_ID, n)
    }

    private fun play() {
        playing = true
        current = event.toString()
        requestFocus()
        val vol = event.optInt("volume", -1)
        gain = if (vol >= 0) 1f else when (event.optString("kind")) {
            "adhan", "alarm" -> 0.6f
            else -> 0.45f
        }
        if (vol > 0) {
            try {
                val max = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                savedVolume = audio.getStreamVolume(AudioManager.STREAM_ALARM)
                setVolume = maxOf(1, Math.round(max * vol / 100f))
                audio.setStreamVolume(AudioManager.STREAM_ALARM, setVolume, 0)
            } catch (_: Exception) {
                savedVolume = -1
            }
        }
        if (event.optBoolean("vibrate")) vibrate()
        if (event.optBoolean("flip")) {
            sensors = getSystemService(Context.SENSOR_SERVICE) as SensorManager
            sensors?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { sensors?.registerListener(flip, it, SensorManager.SENSOR_DELAY_NORMAL) }
        }
        if (vol != 0) startPlayer(event.optString("sound"), true)
        else if (!event.optBoolean("loop")) handler.postDelayed({ finish("done") }, 20_000) // vibration only
        handler.postDelayed(callWatch, 1000)
        val maxMs = event.optLong("maxMs", 0L)
        if (maxMs > 0) {
            // A short fade at the end, so «أول الأذان» doesn't stop mid-word.
            handler.postDelayed({ fadeTo(0f, 1500, from = gain) { finish("limit") } }, maxOf(0L, maxMs - 1500))
        } else if (!event.optBoolean("loop")) {
            handler.postDelayed({ finish("limit") }, 15 * 60 * 1000L) // safety net for a sound that never ends
        }
    }

    private fun startPlayer(sound: String, fallbackAllowed: Boolean) {
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            setSource(mp, sound)
            // Keeps the CPU awake while it plays with the screen off.
            mp.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setOnCompletionListener {
                if (event.optBoolean("loop") && !stopping) {
                    handler.postDelayed({ if (playing && !stopping) player?.let { p -> p.seekTo(0); p.start() } }, 1500)
                } else {
                    finish("done")
                }
            }
            mp.setOnErrorListener { _, _, _ ->
                release()
                if (fallbackAllowed) startPlayer(fallback(), false) else finish("error")
                true
            }
            mp.setOnPreparedListener {
                val fade = event.optInt("fade", 0)
                if (fade > 0) {
                    it.setVolume(0.08f * gain, 0.08f * gain)
                    it.start()
                    fadeTo(gain, fade * 1000L, from = 0.08f * gain) {}
                } else {
                    it.setVolume(gain, gain)
                    it.start()
                }
            }
            player = mp
            mp.prepareAsync()
        } catch (e: Exception) {
            release()
            if (fallbackAllowed) startPlayer(fallback(), false) else finish("error")
        }
    }

    private fun fallback() = if (event.optString("kind") == "adhan") "raw:adhan" else "tone:alarm"

    private fun setSource(mp: MediaPlayer, sound: String) {
        val v = sound.substringAfter(':', "")
        when (sound.substringBefore(':')) {
            "raw" -> {
                val id = resources.getIdentifier(v, "raw", packageName).takeIf { it != 0 } ?: R.raw.adhan
                resources.openRawResourceFd(id).use { fd -> mp.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length) }
            }
            "file" -> {
                if (!File(v).exists()) throw IllegalStateException("missing $v")
                mp.setDataSource(v)
            }
            "uri", "url" -> mp.setDataSource(this, Uri.parse(v))
            "tone" -> mp.setDataSource(this, toneUri(this, v))
            else -> resources.openRawResourceFd(R.raw.adhan).use { fd -> mp.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length) }
        }
    }

    /** Gently moves the player's own volume (on top of the stream volume) to [to] over [ms]. */
    private fun fadeTo(to: Float, ms: Long, from: Float = 1f, done: () -> Unit) {
        val steps = maxOf(1, (ms / 200).toInt())
        for (i in 1..steps) {
            handler.postDelayed({
                val v = from + (to - from) * i / steps
                try {
                    player?.setVolume(v, v)
                } catch (_: Exception) {
                }
                if (i == steps) done()
            }, i * 200L)
        }
    }

    private fun vibrate() {
        val pattern = longArrayOf(0, 700, 500, 700, 1500)
        try {
            if (Build.VERSION.SDK_INT >= 26) vibrator.vibrate(VibrationEffect.createWaveform(pattern, 0), attrs) else @Suppress("DEPRECATION") vibrator.vibrate(pattern, 0, attrs)
        } catch (_: Exception) {
        }
    }

    private fun requestFocus() {
        // Transient: music or a podcast pauses and carries on after.
        if (Build.VERSION.SDK_INT >= 26) {
            val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(focusListener, handler)
                .build()
            focus = r
            audio.requestAudioFocus(r)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(focusListener, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= 26) {
            focus?.let { audio.abandonAudioFocusRequest(it) }
            focus = null
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(focusListener)
        }
    }

    private fun release() {
        player?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }
            it.release()
        }
        player = null
    }

    /** Stops the sound and puts back what it changed (volume, vibration, sensor, focus). */
    private fun stopSound() {
        stopping = true
        handler.removeCallbacksAndMessages(null)
        release()
        try {
            vibrator.cancel()
        } catch (_: Exception) {
        }
        sensors?.unregisterListener(flip)
        sensors = null
        flip.wasUp = false
        // Put the alarm volume back, unless the person moved it meanwhile.
        if (savedVolume >= 0) {
            try {
                if (audio.getStreamVolume(AudioManager.STREAM_ALARM) == setVolume) audio.setStreamVolume(AudioManager.STREAM_ALARM, savedVolume, 0)
            } catch (_: Exception) {
            }
        }
        savedVolume = -1
        setVolume = -1
        abandonFocus()
        playing = false
        current = null
    }

    /** [how] it ended, for «سجل التنبيهات». */
    private fun finish(how: String) {
        val wasPlaying = playing || player != null
        if (startedAt > 0) AlertLog.add(this, event, event.optLong("at", startedAt), startedAt, how, System.currentTimeMillis())
        startedAt = 0L
        stopSound()
        if (event.optBoolean("keep") || (!wasPlaying && event.optString("kind") != "adhan" && event.optString("kind") != "alarm")) leaveNotification(event)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        stopSound()
        super.onDestroy()
    }

    private fun notifyNow() {
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(NOTIFICATION_ID, build(event))
    }

    private fun openIntent(e: JSONObject, req: Int): PendingIntent {
        val i = Intent(this, MainActivity::class.java).setAction(ACTION_OPEN).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val r = e.optString("route")
        if (r.isNotEmpty()) i.putExtra("route", r)
        return PendingIntent.getActivity(this, req, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun label(kind: String) = when (kind) {
        "adhan" -> "الأذان"
        "alarm" -> "منبه الصلاة"
        "pre" -> "قبل الصلاة"
        "iqama" -> "الإقامة"
        else -> "تنبيهاتي"
    }

    private fun build(e: JSONObject): Notification {
        ensureChannels(this)
        val kind = e.optString("kind", "adhan")
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val stop = PendingIntent.getService(this, 1, Intent(this, AdhanService::class.java).setAction(ACTION_STOP), flags)
        val reshow = PendingIntent.getService(this, 2, Intent(this, AdhanService::class.java).setAction(ACTION_RESHOW), flags)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)
        val body = e.optString("body")
        val extra = e.optString("extra")
        b.setSmallIcon(R.drawable.ic_stat_sadaqa)
            .setLargeIcon(BitmapFactory.decodeResource(resources, if (kind == "alarm") R.drawable.notif_alarm else R.drawable.notif_prayer))
            .setColor(if (kind == "alarm") 0xFF2B3A6B.toInt() else 0xFF4A5D23.toInt())
            .setContentTitle(e.optString("title", "🕌 الأذان"))
            .setContentText(body)
            .setSubText(label(kind))
            .setCategory(Notification.CATEGORY_ALARM)
            // Its own group: Android folds an app's ungrouped alerts into one bundle, which hid «إيقاف».
            .setGroup("sadaqa.adhan")
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            // Swiping it away stops it (Android 14+); a wake-up task's alarm stays until the task is done.
            .setOngoing(e.optString("mission").isNotEmpty())
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setDeleteIntent(reshow)
            .setContentIntent(openIntent(e, 3))
        if (extra.isNotEmpty()) b.setStyle(Notification.BigTextStyle().bigText(if (body.isEmpty()) extra else "$body\n\n$extra"))
        // «مهمة الاستيقاظ»: no «إيقاف» here — it stops in the app once the task is done.
        if (e.optString("mission").isNotEmpty()) {
            b.addAction(Notification.Action.Builder(null as Icon?, "🔓 افتحه وأتمّ المهمة لإيقافه", openIntent(e, 7)).build())
        } else {
            b.addAction(Notification.Action.Builder(null as Icon?, if (kind == "adhan") "⏹ إيقاف الأذان" else "⏹ إيقاف", stop).build())
        }
        val snooze = e.optInt("snooze", 0)
        if (snooze > 0) {
            val sp = PendingIntent.getService(this, 4, Intent(this, AdhanService::class.java).setAction(ACTION_SNOOZE), flags)
            b.addAction(Notification.Action.Builder(null as Icon?, "💤 غفوة ${ar(snooze)} د", sp).build())
        }
        // An alarm lights up the screen over the lock screen, like a clock alarm.
        if (e.optBoolean("fullScreen")) b.setFullScreenIntent(openIntent(e, 5), true)
        if (Build.VERSION.SDK_INT >= 31) b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        return b.build()
    }

    /** What stays in the tray after a reminder's sound: its text, quietly, until it's swiped away. */
    private fun leaveNotification(e: JSONObject) {
        ensureChannels(this)
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL_DONE) else @Suppress("DEPRECATION") Notification.Builder(this)
        val body = e.optString("body")
        val extra = e.optString("extra")
        b.setSmallIcon(R.drawable.ic_stat_sadaqa)
            .setLargeIcon(BitmapFactory.decodeResource(resources, if (e.optString("kind") == "alarm") R.drawable.notif_alarm else R.drawable.notif_prayer))
            .setColor(0xFF4A5D23.toInt())
            .setContentTitle(e.optString("title"))
            .setContentText(body)
            .setSubText(label(e.optString("kind")))
            .setStyle(Notification.BigTextStyle().bigText(if (extra.isEmpty()) body else "$body\n\n$extra"))
            .setAutoCancel(true)
            .setShowWhen(true)
            .setContentIntent(openIntent(e, 6 + (e.optLong("at") / 60000 % 1000).toInt()))
        nm.notify(4300000 + (e.optLong("at") / 60000 % 90000).toInt(), b.build())
    }

    companion object {
        const val ACTION_PLAY = "com.sadaqa.sadaqa_flutter.ADHAN_PLAY"
        const val ACTION_STOP = "com.sadaqa.sadaqa_flutter.ADHAN_STOP"
        const val ACTION_SNOOZE = "com.sadaqa.sadaqa_flutter.ADHAN_SNOOZE"
        const val ACTION_RESHOW = "com.sadaqa.sadaqa_flutter.ADHAN_RESHOW"
        const val ACTION_OPEN = "com.sadaqa.sadaqa_flutter.OPEN"
        const val EXTRA_EVENT = "event"
        private const val CHANNEL = "alert_sound"
        private const val CHANNEL_DONE = "alert_done"
        private const val NOTIFICATION_ID = 4200000

        /** Is an alert sounding right now, and which (its event JSON)? */
        @Volatile
        var playing = false
            private set

        @Volatile
        var current: String? = null
            private set

        private fun ar(n: Int) = n.toString().map { if (it in '0'..'9') '٠' + (it - '0') else it }.joinToString("")

        fun toneUri(context: Context, which: String): Uri {
            val type = when (which) {
                "ringtone" -> RingtoneManager.TYPE_RINGTONE
                "notification" -> RingtoneManager.TYPE_NOTIFICATION
                else -> RingtoneManager.TYPE_ALARM
            }
            return RingtoneManager.getActualDefaultRingtoneUri(context, type)
                ?: RingtoneManager.getDefaultUri(type)
                ?: Settings.System.DEFAULT_ALARM_ALERT_URI
        }

        /** The notifications carry no sound of their own: the service plays it. */
        private fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL) == null) {
                nm.deleteNotificationChannel("adhan_playing") // v1.33.3's adhan-only channel
                val ch = NotificationChannel(CHANNEL, "الأذان والمنبهات (أثناء الرنين)", NotificationManager.IMPORTANCE_HIGH)
                ch.description = "يظهر طوال الأذان أو المنبه وفيه زر «إيقاف»"
                ch.setSound(null, null)
                ch.enableVibration(false)
                ch.setShowBadge(false)
                ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                nm.createNotificationChannel(ch)
            }
            if (nm.getNotificationChannel(CHANNEL_DONE) == null) {
                val ch = NotificationChannel(CHANNEL_DONE, "التنبيهات بعد رنينها", NotificationManager.IMPORTANCE_DEFAULT)
                ch.description = "نص التنبيه يبقى بعد انتهاء صوته"
                ch.setSound(null, null)
                ch.enableVibration(false)
                nm.createNotificationChannel(ch)
            }
        }

        fun start(context: Context, event: String) {
            val i = Intent(context, AdhanService::class.java).setAction(ACTION_PLAY).putExtra(EXTRA_EVENT, event)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i) else context.startService(i)
        }

        /** From the app (its alarm screen, «إيقاف», a finished wake-up task): [how] goes to the log. */
        fun stop(context: Context, how: String = "stop") {
            if (playing) {
                try {
                    context.startService(Intent(context, AdhanService::class.java).setAction(ACTION_STOP).putExtra("how", how))
                    return
                } catch (_: Exception) {
                }
            }
            context.stopService(Intent(context, AdhanService::class.java))
        }

        /** From the app (its alarm screen): snooze what's ringing. */
        fun snooze(context: Context) {
            if (!playing) return
            context.startService(Intent(context, AdhanService::class.java).setAction(ACTION_SNOOZE))
        }
    }
}
