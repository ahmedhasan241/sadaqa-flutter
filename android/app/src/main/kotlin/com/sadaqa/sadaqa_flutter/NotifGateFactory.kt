package com.sadaqa.sadaqa_flutter

import android.annotation.SuppressLint
import android.content.BroadcastReceiver
import android.content.Intent
import androidx.annotation.RequiresApi
import androidx.core.app.CoreComponentFactory
import com.dexterous.flutterlocalnotifications.LateNotificationGate

/**
 * Builds the app's components as Android asks for them (`android:appComponentFactory`, Android 9+).
 * The one change from androidx's factory: the planned notifications of flutter_local_notifications go
 * to [LateNotificationGate], which keeps back the ones that arrive too late. Their alarms name the
 * plugin's class, and this is the only place where another class can take its place.
 */
@RequiresApi(28)
@SuppressLint("RestrictedApi")
class NotifGateFactory : CoreComponentFactory() {
    override fun instantiateReceiver(cl: ClassLoader, className: String, intent: Intent?): BroadcastReceiver =
        if (className == PLUGIN_RECEIVER) LateNotificationGate() else super.instantiateReceiver(cl, className, intent)

    companion object {
        const val PLUGIN_RECEIVER = "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"
    }
}
