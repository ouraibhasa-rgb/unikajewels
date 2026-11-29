package com.unika.retrowheel

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.KeyEvent
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver

/// Optional home-screen mini player. Buttons send standard media-button
/// events to the playback service (the same path as headset buttons), so
/// they work only while RetroWheel's media session exists. Text comes from
/// the app; with "Hide song titles" on, it shows only the app name.
class PlayerWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context)

    companion object {
        private const val PREFS = "rw_widget"

        fun save(context: Context, title: String, subtitle: String, playing: Boolean, destination: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("title", title).putString("subtitle", subtitle)
                .putBoolean("playing", playing).putString("destination", destination).apply()
            render(context)
        }

        private fun mediaButton(context: Context, code: Int, req: Int): PendingIntent {
            val i = Intent(Intent.ACTION_MEDIA_BUTTON).setComponent(ComponentName(context, MediaButtonReceiver::class.java))
                .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, code))
            return PendingIntent.getBroadcast(context, req, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        fun render(context: Context) {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val v = RemoteViews(context.packageName, R.layout.player_widget)
            val title = p.getString("title", "") ?: ""
            v.setTextViewText(R.id.widget_title, if (title.isEmpty()) "RetroWheel" else title)
            v.setTextViewText(R.id.widget_subtitle, p.getString("subtitle", "") ?: "")
            v.setTextViewText(R.id.widget_destination, p.getString("destination", "") ?: "")
            val playing = p.getBoolean("playing", false)
            v.setImageViewResource(R.id.widget_play, if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play)
            v.setContentDescription(R.id.widget_play, if (playing) "Pause" else "Play")
            v.setOnClickPendingIntent(R.id.widget_prev, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 1))
            v.setOnClickPendingIntent(R.id.widget_play, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 2))
            v.setOnClickPendingIntent(R.id.widget_next, mediaButton(context, KeyEvent.KEYCODE_MEDIA_NEXT, 3))
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (open != null) {
                v.setOnClickPendingIntent(R.id.widget_text, PendingIntent.getActivity(context, 4, open, PendingIntent.FLAG_IMMUTABLE))
            }
            val m = AppWidgetManager.getInstance(context)
            m.updateAppWidget(ComponentName(context, PlayerWidget::class.java), v)
        }
    }
}
