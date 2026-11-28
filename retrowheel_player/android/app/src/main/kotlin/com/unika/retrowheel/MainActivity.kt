package com.unika.retrowheel

import android.app.UiModeManager
import android.content.Context
import android.content.res.Configuration
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity keeps the Flutter engine alive for background playback
// and lets lock-screen / notification controls reach the app.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "retrowheel/platform").setMethodCallHandler { call, result ->
            when (call.method) {
                // Android TV / Google TV report UI_MODE_TYPE_TELEVISION.
                "isTelevision" -> {
                    val ui = getSystemService(Context.UI_MODE_SERVICE) as UiModeManager
                    result.success(ui.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION)
                }
                else -> result.notImplemented()
            }
        }
    }
}
