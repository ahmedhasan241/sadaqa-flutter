package com.sadaqa.sadaqa_flutter

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity keeps surahs, radio and podcasts playing in the background with media controls.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The app saved new prayer times: redraw the home-screen widget.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/widget").setMethodCallHandler { call, result ->
            if (call.method == "update") {
                PrayerWidget.updateAll(applicationContext)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        // The adhan is played by AdhanService (a foreground service), not as a notification sound.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sadaqa/adhan").setMethodCallHandler { call, result ->
            val ctx = applicationContext
            when (call.method) {
                "plan" -> {
                    AdhanAlarm.setPlan(ctx, call.argument<List<Map<*, *>>>("items") ?: emptyList())
                    result.success(AdhanAlarm.canExact(ctx))
                }
                "test" -> {
                    AdhanAlarm.test(ctx, call.argument<Number>("at")?.toLong() ?: System.currentTimeMillis(), call.argument<String>("title") ?: "", call.argument<String>("body") ?: "")
                    result.success(true)
                }
                "stop" -> {
                    AdhanService.stop(ctx)
                    result.success(null)
                }
                "playing" -> result.success(AdhanService.playing)
                else -> result.notImplemented()
            }
        }
    }
}
