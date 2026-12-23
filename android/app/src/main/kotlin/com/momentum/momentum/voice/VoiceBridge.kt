package com.momentum.momentum.voice

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import com.momentum.momentum.MainActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The line between Dart (lib/features/voice/voice_platform.dart), which runs
 * the conversation, and Android, which owns the microphone, the speaker, the
 * notification and the widgets. Main thread only.
 */
object VoiceBridge {
    private const val CHANNEL = "momentum/voice"
    private var channel: MethodChannel? = null

    /** Dart has said it can take commands; until then they wait here. */
    private var ready = false
    private val waiting = ArrayDeque<Pair<String, Any?>>()

    var activity: MainActivity? = null
    private var micResult: MethodChannel.Result? = null

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        ready = false
        channel = MethodChannel(messenger, CHANNEL).also {
            it.setMethodCallHandler { call, result -> handle(app, call, result) }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        ready = false
        waiting.clear()
        micResult = null
    }

    val dartReady: Boolean get() = ready

    /** A tap or an event for Dart; kept in order until Dart is ready. */
    fun send(method: String, args: Any? = null) {
        if (ready) channel?.invokeMethod(method, args) else waiting.addLast(method to args)
    }

    /** Live data that is worthless later (levels): dropped when not ready. */
    fun sendNow(method: String, args: Any?) {
        if (ready) channel?.invokeMethod(method, args)
    }

    fun uiAttached() {
        channel?.invokeMethod("uiAttached", null)
    }

    fun microphoneAnswered(granted: Boolean) {
        micResult?.success(granted)
        micResult = null
        activity?.let { VoiceWidgets.render(it) }
    }

    private fun handle(app: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Dart started: tell it whether there are screens to show.
            "hello" -> result.success(VoiceEngine.uiAttached)

            // The voice controller is listening for commands.
            "ready" -> {
                ready = true
                result.success(null)
                while (waiting.isNotEmpty()) {
                    val (method, args) = waiting.removeFirst()
                    channel?.invokeMethod(method, args)
                }
            }

            "hasMicrophone" -> result.success(hasMicrophone(app))
            "askMicrophone" -> {
                val a = activity
                if (a == null) {
                    result.success(hasMicrophone(app))
                } else {
                    micResult?.success(false)
                    micResult = result
                    a.askForMicrophone()
                }
            }
            "openAppSettings" -> {
                app.startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", app.packageName, null),
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                result.success(null)
            }

            // The Today mic: start listening. False if Android refused.
            "start" -> result.success(VoiceService.startFromApp(app))

            "play" -> {
                VoiceService.audio?.play(call.arguments as ByteArray)
                result.success(null)
            }
            // The reply is complete: report "drained" once it has been heard.
            "playEnd" -> {
                VoiceService.audio?.endOfReply() ?: send("drained")
                result.success(null)
            }
            "flush" -> {
                VoiceService.audio?.flush()
                result.success(null)
            }
            // A voice sample in Settings, outside any conversation.
            "clip" -> {
                VoiceClip.play(call.arguments as? ByteArray)
                result.success(null)
            }
            "mute" -> {
                VoiceService.audio?.muted = call.arguments == true
                result.success(null)
            }

            // What the widgets and the notification show now.
            "state" -> {
                @Suppress("UNCHECKED_CAST")
                VoiceLook.save(app, call.arguments as Map<String, Any?>)
                VoiceWidgets.render(app)
                VoiceService.refreshNotification()
                result.success(null)
            }
            // The conversation is over: free the microphone at once.
            "finish" -> {
                VoiceService.finish()
                result.success(null)
            }
            "render" -> {
                VoiceWidgets.render(app)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun hasMicrophone(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
}
