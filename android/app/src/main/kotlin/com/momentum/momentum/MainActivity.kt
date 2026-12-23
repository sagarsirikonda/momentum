package com.momentum.momentum

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import com.momentum.momentum.voice.VoiceBridge
import com.momentum.momentum.voice.VoiceEngine
import com.momentum.momentum.voice.VoiceService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    // The voice widget may already have the app's engine running; share it.
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        VoiceEngine.forActivity(applicationContext)

    // As before, closing the app ends its engine, unless a voice session from
    // a widget still needs it. VoiceService frees it when that session ends.
    override fun shouldDestroyEngineWithHost(): Boolean =
        !VoiceService.running || !VoiceEngine.isCurrent(flutterEngine)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        VoiceBridge.activity = this
        VoiceEngine.onUiAttached()
    }

    // After Android has closed the app in the background, a widget tap arrives
    // here before Dart is listening. Keeping it as the activity's intent lets
    // HomeWidgetLinks find it once Dart is up.
    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        super.onNewIntent(intent)
    }

    override fun onDestroy() {
        if (VoiceBridge.activity === this) {
            VoiceBridge.activity = null
            super.onDestroy()
            VoiceEngine.onUiDetached()
        } else {
            super.onDestroy()
        }
    }

    fun askForMicrophone() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            VoiceBridge.microphoneAnswered(true)
        } else {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MIC_REQUEST)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == MIC_REQUEST) {
            VoiceBridge.microphoneAnswered(
                grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
            )
        }
    }

    private companion object {
        const val MIC_REQUEST = 7311
    }
}
