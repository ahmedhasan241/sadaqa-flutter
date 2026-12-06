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
    }
}
