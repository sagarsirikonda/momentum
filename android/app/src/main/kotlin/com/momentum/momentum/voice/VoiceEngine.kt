package com.momentum.momentum.voice

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * The one Flutter engine of the app.
 *
 * The app's data (Hive) must only ever be open once, so the app and a voice
 * session started from a widget share this engine instead of each having one.
 * Normally the activity creates it and destroys it, as in any Flutter app.
 * Only while a voice session runs does it outlive the activity, or start
 * without one ("headless": Dart runs, but no screens are built).
 *
 * Main thread only.
 */
object VoiceEngine {
    private var engine: FlutterEngine? = null
    private val main = Handler(Looper.getMainLooper())

    /** MainActivity is attached: the engine belongs to it. */
    var uiAttached = false
        private set

    val exists: Boolean get() = engine != null

    /** For MainActivity: the running engine, or a new one it will start. */
    fun forActivity(context: Context): FlutterEngine {
        val e = engine
        if (e != null && !uiAttached) return e
        // Closed and reopened so fast that the old activity still owns its
        // engine and is about to destroy it: start clean, like any app would.
        if (e != null) VoiceService.finish()
        return create(context)
    }

    fun isCurrent(e: FlutterEngine?): Boolean = e != null && e === engine

    /** For a widget tap: makes sure Dart is running, with or without the app. */
    fun ensureRunning(context: Context): FlutterEngine {
        engine?.let { return it }
        val e = create(context)
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        return e
    }

    private fun create(context: Context): FlutterEngine {
        val app = context.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(app)
        loader.ensureInitializationComplete(app, null)
        val e = FlutterEngine(app) // registers the plugins too
        e.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {}
            override fun onEngineWillDestroy() {
                if (engine === e) {
                    engine = null
                    VoiceBridge.detach()
                }
            }
        })
        engine = e
        VoiceBridge.attach(app, e.dartExecutor.binaryMessenger)
        return e
    }

    fun onUiAttached() {
        uiAttached = true
        VoiceBridge.uiAttached()
    }

    fun onUiDetached() {
        uiAttached = false
        // The session may have ended while the activity was closing.
        if (!VoiceService.running) releaseSoon()
    }

    /** Lets Dart finish writing, then frees the engine if nobody uses it. */
    fun releaseSoon() {
        main.postDelayed({
            if (!uiAttached && !VoiceService.running) engine?.destroy()
        }, 1500)
    }
}
