package com.momentum.momentum.voice

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import com.momentum.momentum.MainActivity
import com.momentum.momentum.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * Keeps a voice conversation alive with the app closed, and is the only place
 * that opens the microphone. Started by a tap: the Today mic, a widget button
 * or a notification button. Android shows its microphone dot and our
 * notification for as long as it listens.
 *
 * The conversation itself runs in Dart (VoiceController). Main thread only.
 */
class VoiceService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private var player: VoiceAudio? = null
    private var fromApp = false
    private var over = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        over = false
        val action = intent?.action
        val starts = action == START || action == START_FROM_APP
        val mic = starts || player != null
        // Android wants the notification up at once, whatever the tap was.
        if (!goForeground(mic) && mic) {
            fail("Voice could not start", "Open Momentum and try there")
            return START_NOT_STICKY
        }
        when (action) {
            START -> if (player != null) command("stop") else listen(app = false)
            START_FROM_APP -> if (player == null) listen(app = true)
            STOP -> if (player != null) command("stop") else end()
            UNDO -> act("undo")
            KEEP -> if (player != null) command("keep") else end()
            DELETE -> if (player != null) command("delete") else end()
            CHOOSE_FIRST -> if (player != null) command("choose", 0) else end()
            CHOOSE_SECOND -> if (player != null) command("choose", 1) else end()
            else -> if (player == null) end()
        }
        return START_NOT_STICKY
    }

    private fun command(name: String, index: Int? = null) =
        VoiceBridge.send("command", mapOf("name" to name, "index" to index))

    /** Opens the microphone right away; Dart connects meanwhile and gets what
     * was said from the first word. */
    private fun listen(app: Boolean) {
        fromApp = app
        if (!app) {
            if (VoiceGate.of(this) != null) { // changed since the widget was drawn
                end()
                return
            }
            VoiceEngine.ensureRunning(this)
            command("start")
        }
        val a = VoiceAudio(
            context = this,
            onMic = { VoiceBridge.send("mic", it) },
            onLevel = { VoiceBridge.sendNow("level", it.toDouble()) },
            onDrained = { VoiceBridge.send("drained") },
            onLost = { VoiceBridge.send("audioLost") },
        )
        if (!a.start()) {
            VoiceBridge.send("audioLost")
            fail("The microphone is busy", "Another app or a call is using it")
            return
        }
        player = a
        if (!app) {
            VoiceLook.save(this, VoiceLook(VoiceLook.Mode.LISTENING, "Listening", "Go ahead"))
            VoiceWidgets.render(this)
        }
        refresh()
        watch()
    }

    /** Undo after the conversation is over: Dart does it and says finish. */
    private fun act(name: String) {
        VoiceEngine.ensureRunning(this)
        command(name)
        watch()
    }

    /** Dart normally answers within a second or two, even from cold. */
    private fun watch() {
        main.removeCallbacksAndMessages(null)
        main.postDelayed({
            if (!over && !VoiceBridge.dartReady) fail("Voice could not start", "Tap to try again")
        }, 25_000)
    }

    private fun fail(title: String, sub: String) {
        VoiceLook.save(
            this,
            VoiceLook(
                VoiceLook.Mode.ERROR, title, sub,
                until = System.currentTimeMillis() + 60_000,
            ),
        )
        end()
    }

    private fun end() {
        if (over) return
        over = true
        main.removeCallbacksAndMessages(null)
        player?.stop()
        player = null
        if (instance === this) instance = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
        VoiceWidgets.render(this)
        VoiceEngine.releaseSoon()
    }

    /** Swiping the app away ends a conversation that belongs to the app. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        if (fromApp) end()
    }

    /** Only the Undo-only start uses the short type, and it's done in seconds. */
    override fun onTimeout(startId: Int) = end()

    override fun onDestroy() {
        end()
        super.onDestroy()
    }

    // ── Notification ────────────────────────────────────────────────────────

    private fun goForeground(mic: Boolean): Boolean {
        val n = notification()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            startForeground(NOTIFICATION, n)
            return true
        }
        val short = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        if (mic || !short) {
            try {
                startForeground(NOTIFICATION, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
                return true
            } catch (e: Exception) {
                // The permission was taken away, or Android doesn't count this
                // as the user's own tap. Fall through and explain.
            }
        }
        return try {
            if (short) startForeground(NOTIFICATION, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE)
            !mic
        } catch (e: Exception) {
            false
        }
    }

    private fun refresh() {
        if (over) return
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION, notification())
    }

    private fun notification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Voice", NotificationManager.IMPORTANCE_LOW).apply {
                    description = "Shown while Momentum is listening"
                    setShowBadge(false)
                },
            )
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val look = VoiceLook.load(this)
        val live = player != null
        b.setSmallIcon(R.drawable.notification_icon)
            .setContentTitle(if (live && look.title.isNotEmpty()) look.title else "Momentum voice")
            .setContentText(if (live) look.sub.ifEmpty { "Listening" } else "One moment")
            .setOngoing(true)
            .setShowWhen(false)
            .setOnlyAlertOnce(true)
            .setContentIntent(
                HomeWidgetLaunchIntent.getActivity(this, MainActivity::class.java, Uri.parse("momentum://voice")),
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        if (live) {
            when {
                look.mode == VoiceLook.Mode.DELETE -> {
                    b.addAction(button("Keep it", KEEP))
                    b.addAction(button("Delete", DELETE))
                }
                look.mode == VoiceLook.Mode.CHOOSE -> {
                    look.options.getOrNull(0)?.let { b.addAction(button(it, CHOOSE_FIRST)) }
                    look.options.getOrNull(1)?.let { b.addAction(button(it, CHOOSE_SECOND)) }
                }
                look.undo -> b.addAction(button("Undo", UNDO))
            }
            b.addAction(button("Stop", STOP))
        }
        return b.build()
    }

    @Suppress("DEPRECATION")
    private fun button(text: String, action: String) =
        Notification.Action.Builder(0, text, intent(this, action)).build()

    companion object {
        const val START = "momentum.voice.START"
        const val START_FROM_APP = "momentum.voice.START_FROM_APP"
        const val STOP = "momentum.voice.STOP"
        const val UNDO = "momentum.voice.UNDO"
        const val KEEP = "momentum.voice.KEEP"
        const val DELETE = "momentum.voice.DELETE"
        const val CHOOSE_FIRST = "momentum.voice.CHOOSE_FIRST"
        const val CHOOSE_SECOND = "momentum.voice.CHOOSE_SECOND"

        private const val CHANNEL = "momentum_voice"
        private const val NOTIFICATION = 7310

        private var instance: VoiceService? = null

        /** Working on something: listening, or an Undo with the app closed. */
        val running: Boolean get() = instance != null

        /** The microphone is open. */
        val listening: Boolean get() = instance?.player != null

        val audio: VoiceAudio? get() = instance?.player

        /** A button on a widget or the notification. */
        fun intent(context: Context, action: String): PendingIntent {
            val i = Intent(context, VoiceService::class.java).setAction(action)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                PendingIntent.getForegroundService(context, 0, i, flags)
            } else {
                PendingIntent.getService(context, 0, i, flags)
            }
        }

        fun startFromApp(context: Context): Boolean {
            if (!VoiceBridge.hasMicrophone(context)) return false
            val i = Intent(context, VoiceService::class.java).setAction(START_FROM_APP)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(i)
                } else {
                    context.startService(i)
                }
                true
            } catch (e: IllegalStateException) {
                false // the app just went to the background
            }
        }

        fun finish() {
            instance?.end()
        }

        fun refreshNotification() {
            instance?.refresh()
        }
    }
}
