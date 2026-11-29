package com.unika.retrowheel

import android.app.SearchManager
import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.StatFs
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// AudioServiceActivity keeps the Flutter engine alive for background playback
// and lets lock-screen / notification controls reach the app.
class MainActivity : AudioServiceActivity() {
    private var channel: MethodChannel? = null
    private val shared = mutableListOf<String>()
    private var voiceSearch: Map<String, String?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "retrowheel/platform")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                // Android TV / Google TV report UI_MODE_TYPE_TELEVISION.
                "isTelevision" -> {
                    val ui = getSystemService(Context.UI_MODE_SERVICE) as UiModeManager
                    result.success(ui.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION)
                }
                "freeBytes" -> {
                    try {
                        val path = call.argument<String>("path") ?: filesDir.path
                        result.success(StatFs(path).availableBytes)
                    } catch (e: Exception) {
                        result.success(null)
                    }
                }
                // Files shared to RetroWheel ("Share" → RetroWheel), copied
                // into the app's cache; Dart validates and imports them.
                // Assistant "play <name> on RetroWheel" (text only).
                "takeVoiceSearch" -> {
                    result.success(voiceSearch)
                    voiceSearch = null
                }
                "takeSharedFiles" -> {
                    val list = ArrayList(shared)
                    shared.clear()
                    result.success(list)
                }
                // Dim Music Screen: affects only this app's window while it is
                // visible (no system setting, no permission, no wake lock).
                "setWindowDim" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    val lp = window.attributes
                    lp.screenBrightness = if (on) 0.02f else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    window.attributes = lp
                    if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(true)
                }
                "battery" -> {
                    val i = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    val level = i?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                    val scale = i?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
                    val status = i?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
                    val charging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
                    result.success(mapOf("percent" to if (level >= 0 && scale > 0) level * 100 / scale else null, "charging" to charging))
                }
                "updateWidget" -> {
                    PlayerWidget.save(this, call.argument<String>("title") ?: "", call.argument<String>("subtitle") ?: "",
                        call.argument<Boolean>("playing") ?: false, call.argument<String>("destination") ?: "")
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShare(intent)
        handleVoice(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (handleShare(intent)) channel?.invokeMethod("shared", null)
        if (handleVoice(intent)) channel?.invokeMethod("voiceSearch", null)
    }

    private fun handleVoice(intent: Intent?): Boolean {
        if (intent?.action != MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH) return false
        voiceSearch = mapOf(
            "query" to (intent.getStringExtra(SearchManager.QUERY) ?: ""),
            "focus" to intent.getStringExtra(MediaStore.EXTRA_MEDIA_FOCUS),
        )
        return true
    }

    private fun handleShare(intent: Intent?): Boolean {
        if (intent == null) return false
        val uris = mutableListOf<Uri>()
        when (intent.action) {
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                (intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))?.let { uris.add(it) }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.addAll(it) }
            }
            Intent.ACTION_VIEW -> intent.data?.let { uris.add(it) }
            else -> return false
        }
        val dir = File(cacheDir, "shared").apply { mkdirs() }
        for (u in uris.take(200)) {
            try {
                val name = displayName(u)?.replace(Regex("[/\\\\]"), "_") ?: continue
                val out = File(dir, name)
                contentResolver.openInputStream(u)?.use { input -> out.outputStream().use { input.copyTo(it) } }
                shared.add(out.path)
            } catch (e: Exception) {
                // Unreadable item: skipped; Dart reports what was imported.
            }
        }
        return uris.isNotEmpty()
    }

    private fun displayName(u: Uri): String? {
        if (u.scheme == "file") return u.lastPathSegment
        contentResolver.query(u, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) return c.getString(0)
        }
        return u.lastPathSegment
    }
}
