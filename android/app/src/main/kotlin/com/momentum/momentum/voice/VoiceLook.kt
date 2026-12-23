package com.momentum.momentum.voice

import android.content.Context
import com.momentum.momentum.widgets.WidgetState
import com.momentum.momentum.widgets.readWidgetState
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject

/** What the voice widgets and the notification show: one small card. */
data class VoiceLook(
    val mode: Mode,
    val title: String = "",
    val sub: String = "",
    /** The title is a number worth reading from afar ("18 days"). */
    val big: Boolean = false,
    /** Names of the tasks to choose from. */
    val options: List<String> = emptyList(),
    /** An Undo button makes sense. */
    val undo: Boolean = false,
    /** When a finished card goes back to Ready (epoch ms). */
    val until: Long = 0L,
) {
    enum class Mode { IDLE, LISTENING, THINKING, SPEAKING, CHANGED, CHOOSE, DELETE, ERROR }

    companion object {
        private const val PREFS = "momentum_voice"
        private const val KEY = "look"

        fun save(context: Context, m: Map<String, Any?>) {
            val o = JSONObject()
            m.forEach { (k, v) -> o.put(k, if (v is List<*>) JSONArray(v) else v) }
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(KEY, o.toString()).apply()
        }

        fun save(context: Context, look: VoiceLook) = save(
            context,
            mapOf(
                "mode" to look.mode.name.lowercase(),
                "title" to look.title,
                "sub" to look.sub,
                "until" to look.until,
            ),
        )

        /** The card to show now. Live states only count while listening. */
        fun load(context: Context, now: Long = System.currentTimeMillis()): VoiceLook {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY, null) ?: return VoiceLook(Mode.IDLE)
            val look = try {
                val o = JSONObject(raw)
                val a = o.optJSONArray("options")
                VoiceLook(
                    mode = Mode.entries.firstOrNull { it.name.equals(o.optString("mode"), true) } ?: Mode.IDLE,
                    title = o.optString("title"),
                    sub = o.optString("sub"),
                    big = o.optBoolean("big"),
                    options = if (a == null) emptyList() else (0 until a.length()).map { a.getString(it) },
                    undo = o.optBoolean("undo"),
                    until = o.optLong("until"),
                )
            } catch (e: Exception) {
                VoiceLook(Mode.IDLE)
            }
            if (VoiceService.listening) return look
            val finished = look.mode == Mode.CHANGED || look.mode == Mode.ERROR
            return if (finished && look.until > now) look else VoiceLook(Mode.IDLE)
        }
    }
}

/** Why a tap has to open the app first, or null when voice can start. */
data class VoiceGate(val title: String, val sub: String, val button: String, val link: String) {
    companion object {
        const val READY_KEY = "momentum_voice_ready"

        fun of(context: Context): VoiceGate? {
            val prefs = HomeWidgetPlugin.getData(context)
            val open = "momentum://open"
            val voice = "momentum://voice"
            return when (readWidgetState(prefs)) {
                WidgetState.NoData, WidgetState.SignedOut ->
                    VoiceGate("Talk to Momentum", "Open Momentum to start", "Open Momentum", open)
                WidgetState.Stale ->
                    VoiceGate("A new day is ready", "Open Momentum to start it", "Open Momentum", open)
                is WidgetState.Ready -> when {
                    !prefs.getBoolean(READY_KEY, false) ->
                        VoiceGate("Talk to Momentum", "Add your Gemini key to start", "Set up voice", voice)
                    !VoiceBridge.hasMicrophone(context) ->
                        VoiceGate("Talk to Momentum", "Voice needs the microphone", "Allow microphone", voice)
                    else -> null
                }
            }
        }
    }
}
