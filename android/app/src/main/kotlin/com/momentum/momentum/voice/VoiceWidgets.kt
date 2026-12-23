package com.momentum.momentum.voice

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.momentum.momentum.MainActivity
import com.momentum.momentum.R
import com.momentum.momentum.voice.VoiceLook.Mode
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/** The live 4×2 voice widget. */
class VoiceWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        VoiceWidgets.render(context)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == VoiceWidgets.REFRESH) VoiceWidgets.render(context)
    }
}

/** The square 1×1 microphone. */
class VoiceMicWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        VoiceWidgets.render(context)
}

/**
 * Draws both voice widgets. Unlike the other widgets these are plain
 * RemoteViews, not Glance: a conversation needs its words on screen the
 * moment they are said, and the wave moves by itself (a ViewFlipper in the
 * launcher), without the app sending a single frame.
 */
object VoiceWidgets {
    const val REFRESH = "momentum.voice.REFRESH"

    fun render(context: Context) {
        val app = context.applicationContext
        val manager = AppWidgetManager.getInstance(app) ?: return
        val cards = manager.getAppWidgetIds(ComponentName(app, VoiceWidgetReceiver::class.java))
        val mics = manager.getAppWidgetIds(ComponentName(app, VoiceMicWidgetReceiver::class.java))
        if (cards.isEmpty() && mics.isEmpty()) return
        val look = VoiceLook.load(app)
        val gate = if (VoiceService.listening) null else VoiceGate.of(app)
        if (cards.isNotEmpty()) manager.updateAppWidget(cards, card(app, look, gate))
        if (mics.isNotEmpty()) manager.updateAppWidget(mics, mic(app, look, gate))
        if (!VoiceService.listening && look.until > 0) refreshAt(app, look.until)
    }

    /** "Change made" goes back to Ready on its own after a few minutes. */
    private fun refreshAt(context: Context, at: Long) {
        val i = Intent(context, VoiceWidgetReceiver::class.java).setAction(REFRESH)
        val p = PendingIntent.getBroadcast(
            context, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        context.getSystemService(AlarmManager::class.java).set(AlarmManager.RTC, at + 500, p)
    }

    private fun open(context: Context, link: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(link))

    private fun card(context: Context, look: VoiceLook, gate: VoiceGate?): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_voice)
        val live = VoiceService.listening

        var title = look.title
        var sub = look.sub
        var frame = R.drawable.voice_card
        var hint = false
        var blue = false
        var violet = false
        var mic = false
        var stop = false
        var a: Button? = null
        var b: Button? = null

        fun tap(text: String, action: String, style: Style) =
            Button(text, VoiceService.intent(context, action), style)

        // A result with Undo stays useful even when the app needs opening.
        val finished = look.mode == Mode.CHANGED && !live
        when {
            gate != null && !finished -> {
                title = gate.title
                sub = gate.sub
                a = Button(gate.button, open(context, gate.link), Style.PRIMARY)
            }
            look.mode == Mode.DELETE -> {
                frame = R.drawable.voice_card_red
                a = tap("Keep it", VoiceService.KEEP, Style.PLAIN)
                b = tap("Delete", VoiceService.DELETE, Style.RED)
            }
            look.mode == Mode.CHOOSE -> {
                frame = R.drawable.voice_card_blue
                look.options.getOrNull(0)?.let { a = tap(it, VoiceService.CHOOSE_FIRST, Style.PLAIN) }
                look.options.getOrNull(1)?.let { b = tap(it, VoiceService.CHOOSE_SECOND, Style.PLAIN) }
            }
            look.mode == Mode.ERROR -> a = tap("Try again", VoiceService.START, Style.PLAIN)
            look.mode == Mode.CHANGED -> {
                when {
                    look.undo -> a = tap("Undo", VoiceService.UNDO, Style.SOFT)
                    live -> blue = true
                    else -> hint = true
                }
                if (live) stop = true else mic = true
                if (live) frame = R.drawable.voice_card_blue
            }
            look.mode == Mode.LISTENING -> {
                frame = R.drawable.voice_card_blue
                blue = true
                stop = true
            }
            look.mode == Mode.THINKING || look.mode == Mode.SPEAKING -> {
                frame = R.drawable.voice_card_violet
                violet = true
                stop = true
            }
            else -> {
                title = "Talk to Momentum"
                sub = "Add, change, delete or ask"
                hint = true
                mic = true
            }
        }

        v.setInt(R.id.voice_root, "setBackgroundResource", frame)
        v.setTextViewText(R.id.voice_title, title)
        v.setTextViewTextSize(R.id.voice_title, TypedValue.COMPLEX_UNIT_SP, if (look.big && gate == null) 26f else 17f)
        v.setTextViewText(R.id.voice_sub, sub)
        v.show(R.id.voice_sub, sub.isNotEmpty())
        v.show(R.id.voice_hint, hint)
        v.show(R.id.voice_wave_blue, blue)
        v.show(R.id.voice_wave_violet, violet)
        v.show(R.id.voice_mic, mic)
        v.show(R.id.voice_stop, stop)
        v.button(R.id.voice_a, a)
        v.button(R.id.voice_b, b)
        v.show(R.id.voice_gap, b != null)
        v.setOnClickPendingIntent(R.id.voice_mic, VoiceService.intent(context, VoiceService.START))
        v.setOnClickPendingIntent(R.id.voice_hint, VoiceService.intent(context, VoiceService.START))
        v.setOnClickPendingIntent(R.id.voice_stop, VoiceService.intent(context, VoiceService.STOP))
        return v
    }

    private fun mic(context: Context, look: VoiceLook, gate: VoiceGate?): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_voice_mic)
        val live = VoiceService.listening
        val speaking = live && (look.mode == Mode.SPEAKING || look.mode == Mode.THINKING)
        v.show(R.id.voice_mic_idle, !live)
        v.show(R.id.voice_mic_blue, live && !speaking)
        v.show(R.id.voice_mic_violet, speaking)
        v.setContentDescription(
            R.id.voice_mic_root,
            if (live) "Stop listening" else "Talk to Momentum",
        )
        v.setOnClickPendingIntent(
            R.id.voice_mic_root,
            if (gate != null) open(context, gate.link) else VoiceService.intent(context, VoiceService.START),
        )
        return v
    }

    private enum class Style(val background: Int, val text: Int) {
        PRIMARY(R.drawable.voice_button_primary, 0xFF10182A.toInt()),
        SOFT(R.drawable.voice_button_soft, 0xFFA9C3FF.toInt()),
        PLAIN(R.drawable.voice_button_plain, 0xFFF0EEF5.toInt()),
        RED(R.drawable.voice_button_red, 0xFF10182A.toInt()),
    }

    private class Button(val text: String, val tap: PendingIntent, val style: Style)

    private fun RemoteViews.show(id: Int, visible: Boolean) =
        setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)

    private fun RemoteViews.button(id: Int, b: Button?) {
        show(id, b != null)
        if (b == null) return
        setTextViewText(id, b.text)
        setTextColor(id, b.style.text)
        setInt(id, "setBackgroundResource", b.style.background)
        setOnClickPendingIntent(id, b.tap)
    }
}
