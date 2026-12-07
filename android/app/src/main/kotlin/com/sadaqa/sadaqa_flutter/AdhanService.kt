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
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

/**
 * Plays the adhan to its end.
 *
 * Until v1.33.2 the adhan was the sound of the prayer notification. Android plays a notification's
 * sound itself (SystemUI's ringtone player) and cuts it the moment the user pays the notification any
 * attention: opening the shade, touching or swiping the notification, a volume key, and on many phones
 * just unlocking. Reposting the reminders (`cancelAll` on opening the app) cut it too.
 *
 * Now the app plays it here, in a foreground service on the alarm stream: taps, the shade, other apps
 * and other sounds don't stop it. It stops when the adhan ends, on «إيقاف الأذان», or for a phone call.
 * Do Not Disturb still applies: Android mutes the alarm stream when DND doesn't allow alarms.
 */
class AdhanService : Service() {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var title = ""
    private var body = ""
    private val handler = Handler(Looper.getMainLooper())
    private val audio by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }

    private val attrs: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    /** Other apps taking the audio don't stop the adhan; only a phone or VoIP call does. */
    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) handler.postDelayed({ if (inCall()) finish() }, 800)
    }

    /** Watches for a call while the adhan plays (the call's audio mode follows its focus request). */
    private val callWatch = object : Runnable {
        override fun run() {
            if (player == null) return
            if (inCall()) finish() else handler.postDelayed(this, 1000)
        }
    }

    private fun inCall() = audio.mode == AudioManager.MODE_IN_CALL || audio.mode == AudioManager.MODE_IN_COMMUNICATION || audio.mode == AudioManager.MODE_RINGTONE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                finish()
                return START_NOT_STICKY
            }
            // The user swiped the notification away (allowed for foreground services on Android 14+):
            // put it back, so «إيقاف الأذان» stays in reach while the adhan plays.
            ACTION_RESHOW -> {
                if (player != null) notifyNow() else stopSelf()
                return START_NOT_STICKY
            }
        }
        title = intent?.getStringExtra(EXTRA_TITLE) ?: "🕌 الأذان"
        body = intent?.getStringExtra(EXTRA_BODY) ?: ""
        // Within seconds of startForegroundService, before anything else.
        val n = build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIFICATION_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIFICATION_ID, n)
        }
        if (inCall()) {
            finish()
            return START_NOT_STICKY
        }
        play()
        return START_NOT_STICKY
    }

    private fun play() {
        release()
        playing = true
        requestFocus()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            resources.openRawResourceFd(R.raw.adhan).use { fd -> mp.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length) }
            // Keeps the CPU awake for the whole adhan with the screen off.
            mp.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setOnCompletionListener { finish() }
            mp.setOnErrorListener { _, _, _ -> finish(); true }
            mp.setOnPreparedListener { it.start() }
            player = mp
            mp.prepareAsync()
        } catch (e: Exception) {
            finish()
            return
        }
        handler.postDelayed(callWatch, 1000)
        // Safety net: the adhan is about 2.5 minutes.
        handler.postDelayed({ finish() }, 8 * 60 * 1000L)
    }

    private fun requestFocus() {
        // Transient: music or a podcast pauses for the adhan and carries on after it.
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

    private fun finish() {
        handler.removeCallbacksAndMessages(null)
        release()
        abandonFocus()
        playing = false
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        release()
        abandonFocus()
        playing = false
        super.onDestroy()
    }

    private fun notifyNow() {
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(NOTIFICATION_ID, build())
    }

    private fun build(): Notification {
        ensureChannel(this)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val stop = PendingIntent.getService(this, 1, Intent(this, AdhanService::class.java).setAction(ACTION_STOP), flags)
        val reshow = PendingIntent.getService(this, 2, Intent(this, AdhanService::class.java).setAction(ACTION_RESHOW), flags)
        val open = packageManager.getLaunchIntentForPackage(packageName)?.let { PendingIntent.getActivity(this, 3, it, flags) }
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        b.setSmallIcon(R.drawable.ic_stat_sadaqa)
            .setLargeIcon(BitmapFactory.decodeResource(resources, R.drawable.notif_prayer))
            .setColor(0xFF4A5D23.toInt())
            .setContentTitle(title)
            .setContentText(if (body.isEmpty()) "الأذان يُرفع الآن" else body)
            .setSubText("الأذان")
            .setCategory(Notification.CATEGORY_ALARM)
            // Its own group: Android folds an app's ungrouped alerts into one bundle, which hid «إيقاف الأذان».
            .setGroup("sadaqa.adhan")
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setDeleteIntent(reshow)
            .addAction(Notification.Action.Builder(null as Icon?, "⏹ إيقاف الأذان", stop).build())
        if (open != null) b.setContentIntent(open)
        if (Build.VERSION.SDK_INT >= 31) b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        return b.build()
    }

    companion object {
        const val ACTION_PLAY = "com.sadaqa.sadaqa_flutter.ADHAN_PLAY"
        const val ACTION_STOP = "com.sadaqa.sadaqa_flutter.ADHAN_STOP"
        const val ACTION_RESHOW = "com.sadaqa.sadaqa_flutter.ADHAN_RESHOW"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        private const val CHANNEL = "adhan_playing"
        private const val NOTIFICATION_ID = 4200000

        /** Is the adhan sounding right now? */
        @Volatile
        var playing = false
            private set

        /** The notification carries no sound of its own: the service plays the adhan. */
        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL) != null) return
            val ch = NotificationChannel(CHANNEL, "الأذان (أثناء رفعه)", NotificationManager.IMPORTANCE_HIGH)
            ch.description = "يظهر طوال الأذان وفيه زر «إيقاف الأذان»"
            ch.setSound(null, null)
            ch.enableVibration(false)
            ch.setShowBadge(false)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }

        fun start(context: Context, title: String, body: String) {
            val i = Intent(context, AdhanService::class.java).setAction(ACTION_PLAY).putExtra(EXTRA_TITLE, title).putExtra(EXTRA_BODY, body)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i) else context.startService(i)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AdhanService::class.java))
        }
    }
}
