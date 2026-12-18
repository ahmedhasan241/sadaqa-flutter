package com.sadaqa.sadaqa_flutter

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log
import org.json.JSONObject

/**
 * The salawat, the varied adhkar and the reminders come on channels named `KIND_app_SOUND`, which make
 * no sound (Android 9+, v1.64). [com.dexterous.flutterlocalnotifications.LateNotificationGate] shows them
 * and the app plays SOUND itself, so that it can:
 * - play it at the volume chosen for its kind in the app's settings («مستوى الصوت»), a share of the
 *   phone's notification volume;
 * - keep quiet, or not show the alert at all, while the phone is busy: a call, a recording, audio
 *   playing (a voice note, a video, the Quran in the app), or headphones in.
 *
 * SOUND is a sound in res/raw (salawat_sheikh, dhikr_03, chime …) or `default`, the phone's own
 * notification sound. The settings come from Dart in `notifyAudio` (lib/services/notify.dart).
 */
object NotifSound {
    private const val TAG = "NotifSound"
    private const val MAX_MS = 20_000L

    class Prefs(val volume: Int, val busy: String, val headphones: Boolean, val vibrate: Boolean, val pausedUntil: Long)

    /** (kind, sound) of a channel the app plays itself, or null for any other channel. */
    fun parse(channelId: String?): Pair<String, String>? {
        val p = channelId?.split('_') ?: return null
        if (p.size < 3 || p[1] != "app") return null
        return p[0] to p.subList(2, p.size).joinToString("_")
    }

    fun prefs(context: Context, kind: String): Prefs {
        val o = try {
            JSONObject(context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.notifyAudio", null) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        val key = when (kind) {
            "salawat" -> "salawat"
            "dhikr" -> "dhikr"
            else -> "reminders"
        }
        // «⏸ إيقاف ساعة» pauses the salawat and the varied adhkar, not the reminders.
        val paused = if (kind == "salawat" || kind == "dhikr") o.optLong("pauseUntil", 0L) else 0L
        return Prefs(o.optInt(key, 100).coerceIn(0, 100), o.optString("busy", "silent"), o.optBoolean("headphones", true), o.optBoolean("vibrate", true), paused)
    }

    /** A call (or one ringing), a recording, or audio playing. */
    fun busy(context: Context): Boolean {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return try {
            am.mode == AudioManager.MODE_IN_CALL || am.mode == AudioManager.MODE_IN_COMMUNICATION || am.mode == AudioManager.MODE_RINGTONE ||
                am.isMusicActive ||
                (Build.VERSION.SDK_INT >= 24 && am.activeRecordingConfigurations.isNotEmpty())
        } catch (e: Exception) {
            Log.w(TAG, "busy: $e")
            false
        }
    }

    private fun headphones(am: AudioManager): Boolean = if (Build.VERSION.SDK_INT < 23) false else try {
        val kinds = mutableSetOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_USB_HEADSET,
        )
        if (Build.VERSION.SDK_INT >= 28) kinds.add(AudioDeviceInfo.TYPE_HEARING_AID)
        if (Build.VERSION.SDK_INT >= 31) kinds.add(AudioDeviceInfo.TYPE_BLE_HEADSET)
        am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any { it.type in kinds }
    } catch (_: Exception) {
        false
    }

    /**
     * Whether the sound may play now: the phone isn't on silent, vibrate or do-not-disturb, the person
     * left this channel's sound on in Android's settings, and no headphones are in (when so chosen).
     */
    fun mayPlay(context: Context, channelId: String, p: Prefs): Boolean {
        if (p.volume <= 0) return false
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL) return false
        if (Build.VERSION.SDK_INT >= 23 && nm.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL) return false
        if (Build.VERSION.SDK_INT >= 24 && !nm.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = nm.getNotificationChannel(channelId)
            if (ch != null && ch.importance < NotificationManager.IMPORTANCE_DEFAULT) return false
        }
        if (p.headphones && headphones(am)) return false
        return true
    }

    /** A short buzz (the app's silent channels don't vibrate by themselves), not with the phone on silent. */
    fun buzz(context: Context, channelId: String) {
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (am.ringerMode == AudioManager.RINGER_MODE_SILENT) return
            if (Build.VERSION.SDK_INT >= 23 && nm.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL) return
            if (Build.VERSION.SDK_INT >= 26 && (nm.getNotificationChannel(channelId)?.importance ?: NotificationManager.IMPORTANCE_DEFAULT) < NotificationManager.IMPORTANCE_DEFAULT) return
            @Suppress("DEPRECATION")
            val v = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            if (!v.hasVibrator()) return
            if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 250, 150, 250), -1))
            else @Suppress("DEPRECATION") v.vibrate(longArrayOf(0, 250, 150, 250), -1)
        } catch (e: Exception) {
            Log.w(TAG, "buzz: $e")
        }
    }

    /** Plays [sound] at [volume] % of the notification volume; [done] once it ends (20 s at most). */
    fun play(context: Context, sound: String, volume: Int, done: () -> Unit) {
        val uri: Uri? = if (sound == "default") {
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        } else {
            val id = context.resources.getIdentifier(sound, "raw", context.packageName)
            if (id == 0) null else Uri.parse("android.resource://${context.packageName}/$id")
        }
        if (uri == null) {
            done()
            return
        }
        val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(if (sound == "default" || sound == "chime") AudioAttributes.CONTENT_TYPE_SONIFICATION else AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        val focus = if (Build.VERSION.SDK_INT >= 26) AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK).setAudioAttributes(attrs).build() else null
        val main = Handler(Looper.getMainLooper())
        val mp = MediaPlayer()
        var ended = false
        fun end() {
            if (ended) return
            ended = true
            main.removeCallbacksAndMessages(null)
            try {
                mp.release()
            } catch (_: Exception) {
            }
            try {
                if (focus != null) am.abandonAudioFocusRequest(focus)
            } catch (_: Exception) {
            }
            done()
        }
        try {
            mp.setAudioAttributes(attrs)
            mp.setDataSource(context, uri)
            val v = volume / 100f
            mp.setVolume(v, v)
            mp.setOnCompletionListener { end() }
            mp.setOnErrorListener { _, _, _ ->
                end()
                true
            }
            mp.setOnPreparedListener {
                try {
                    if (focus != null) am.requestAudioFocus(focus)
                    it.start()
                } catch (e: Exception) {
                    Log.w(TAG, "start: $e")
                    end()
                }
            }
            mp.prepareAsync()
            main.postDelayed({ end() }, MAX_MS)
        } catch (e: Exception) {
            Log.w(TAG, "play $sound: $e")
            end()
        }
    }
}
