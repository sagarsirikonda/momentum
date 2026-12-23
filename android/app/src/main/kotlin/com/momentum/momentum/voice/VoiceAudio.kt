package com.momentum.momentum.voice

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.math.sqrt

/**
 * Microphone in (16 kHz) and reply out (24 kHz), both raw 16-bit mono.
 *
 * The user can talk over the reply, so the microphone stays open while it
 * plays and Android's echo canceller removes the reply from it. On a phone
 * without one, the microphone pauses during the reply instead: otherwise the
 * assistant would hear, and interrupt, itself.
 */
class VoiceAudio(
    private val context: Context,
    /** Called on the main thread. */
    private val onMic: (ByteArray) -> Unit,
    private val onLevel: (Float) -> Unit,
    private val onDrained: () -> Unit,
    /** A call or another app took the audio for good. */
    private val onLost: () -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val manager = context.getSystemService(AudioManager::class.java)
    private var focus: Any? = null // AudioFocusRequest, Android 8+
    private var oldMode = AudioManager.MODE_NORMAL

    @Volatile private var alive = false
    @Volatile var muted = false

    private var record: AudioRecord? = null
    private var echo: AcousticEchoCanceler? = null
    private var noise: NoiseSuppressor? = null
    @Volatile private var hasEchoCanceller = false

    private class Chunk(val pcm: ByteArray?, val generation: Int)

    private val replies = LinkedBlockingQueue<Chunk>()

    /** Goes up on every flush, so audio already handed over is skipped too. */
    @Volatile private var generation = 0
    @Volatile private var playing = false
    @Volatile private var quietUntil = 0L

    @SuppressLint("MissingPermission") // checked by VoiceService
    fun start(): Boolean {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()

        if (!takeFocus(attrs)) return false // a call is going on

        oldMode = manager.mode
        manager.mode = AudioManager.MODE_IN_COMMUNICATION
        useSpeaker()

        val minIn = AudioRecord.getMinBufferSize(IN_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val rec = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                IN_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                maxOf(minIn, CHUNK * 8),
            )
        } catch (e: Exception) {
            stop()
            return false
        }
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            stop()
            return false
        }
        if (AcousticEchoCanceler.isAvailable()) {
            echo = AcousticEchoCanceler.create(rec.audioSessionId)?.also { it.enabled = true }
        }
        hasEchoCanceller = echo?.enabled == true
        if (NoiseSuppressor.isAvailable()) {
            noise = NoiseSuppressor.create(rec.audioSessionId)?.also { it.enabled = true }
        }
        record = rec
        try {
            rec.startRecording()
        } catch (e: IllegalStateException) {
            stop()
            return false
        }
        if (rec.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
            stop() // another app holds the microphone
            return false
        }
        alive = true
        Thread({ readLoop(rec) }, "voice-mic").start()
        Thread({ playLoop(attrs) }, "voice-reply").start()
        return true
    }

    /** Earphones when connected, else the loudspeaker (not the earpiece). */
    private fun useSpeaker() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val devices = manager.availableCommunicationDevices
            val pick = devices.firstOrNull { it.type in HEADSETS }
                ?: devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
            if (pick != null) manager.setCommunicationDevice(pick)
        } else {
            val wired = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any { it.type in HEADSETS }
            @Suppress("DEPRECATION")
            manager.isSpeakerphoneOn = !wired
        }
    }

    private fun readLoop(rec: AudioRecord) {
        val buf = ByteArray(CHUNK)
        while (alive) {
            var n = 0
            while (alive && n < CHUNK) {
                val r = rec.read(buf, n, CHUNK - n)
                if (r <= 0) break
                n += r
            }
            if (n < CHUNK) {
                if (alive) main.post { if (alive) onLost() }
                return
            }
            val replying = playing || System.currentTimeMillis() < quietUntil
            val closed = muted || (replying && !hasEchoCanceller)
            if (closed) {
                main.post { if (alive) onLevel(0f) }
                continue
            }
            val out = buf.copyOf()
            val level = rms(out)
            main.post {
                if (alive) {
                    onMic(out)
                    onLevel(level)
                }
            }
        }
    }

    private fun playLoop(attrs: AudioAttributes) {
        val min = AudioTrack.getMinBufferSize(OUT_RATE, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val track = try {
            AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setSampleRate(OUT_RATE)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setBufferSizeInBytes(maxOf(min, OUT_RATE / 5 * 2)) // 200 ms
                .build()
        } catch (e: Exception) {
            main.post { if (alive) onLost() }
            return
        }
        var written = 0L // frames since the track was last emptied
        var mine = generation
        track.play()
        try {
            while (alive) {
                val c = replies.poll(100, TimeUnit.MILLISECONDS)
                if (generation != mine) {
                    // Interrupted: silence now, not after the buffer runs out.
                    mine = generation
                    track.pause()
                    track.flush()
                    track.play()
                    written = 0
                    playing = false
                    quietUntil = System.currentTimeMillis() + TAIL_MS
                }
                if (c == null || c.generation != mine) continue
                if (c.pcm == null) {
                    // End of the reply: wait until it has really been heard.
                    val until = System.currentTimeMillis() + 2000
                    while (alive && generation == mine &&
                        (track.playbackHeadPosition.toLong() and 0xffffffffL) < written &&
                        System.currentTimeMillis() < until
                    ) {
                        // Short replies can sit below the start threshold.
                        track.write(ByteArray(960), 0, 960, AudioTrack.WRITE_NON_BLOCKING)
                        Thread.sleep(20)
                    }
                    if (generation != mine) continue
                    track.pause()
                    track.flush()
                    track.play()
                    written = 0
                    playing = false
                    quietUntil = System.currentTimeMillis() + TAIL_MS
                    main.post { if (alive) onDrained() }
                    continue
                }
                playing = true
                val level = rms(c.pcm)
                main.post { if (alive) onLevel(level) }
                var off = 0
                while (alive && generation == mine && off < c.pcm.size) {
                    val n = track.write(c.pcm, off, minOf(SLICE, c.pcm.size - off))
                    if (n <= 0) break
                    off += n
                    written += n / 2
                }
            }
        } catch (_: IllegalStateException) {
            // The track went away with its output device; the session ends.
            main.post { if (alive) onLost() }
        } finally {
            runCatching { track.stop() }
            track.release()
        }
    }

    fun play(pcm: ByteArray) {
        if (alive && pcm.isNotEmpty()) replies.add(Chunk(pcm, generation))
    }

    fun endOfReply() {
        if (alive) replies.add(Chunk(null, generation))
    }

    /** The user spoke over the reply. */
    fun flush() {
        generation++
        replies.clear()
    }

    fun stop() {
        alive = false
        replies.clear()
        runCatching { record?.stop() }
        echo?.release()
        noise?.release()
        // The reader may be inside read(); give it a moment before release.
        record?.let { r -> main.postDelayed({ r.release() }, 200) }
        record = null
        echo = null
        noise = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            manager.clearCommunicationDevice()
        } else {
            @Suppress("DEPRECATION")
            manager.isSpeakerphoneOn = false
        }
        manager.mode = oldMode
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (focus as? AudioFocusRequest)?.let { manager.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(focusListener)
        }
        focus = null
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS ||
            change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
        ) {
            onLost()
        }
    }

    private fun takeFocus(attrs: AudioAttributes): Boolean {
        val answer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(focusListener, main)
                .build()
            focus = r
            manager.requestAudioFocus(r)
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_VOICE_CALL,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE,
            )
        }
        return answer == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun rms(pcm: ByteArray): Float {
        var sum = 0.0
        var i = 0
        while (i + 1 < pcm.size) {
            val s = (pcm[i].toInt() and 0xff) or (pcm[i + 1].toInt() shl 8)
            sum += s.toDouble() * s
            i += 2
        }
        val n = pcm.size / 2
        return if (n == 0) 0f else (sqrt(sum / n) / 32768.0).toFloat()
    }

    private companion object {
        const val IN_RATE = 16000
        const val OUT_RATE = 24000
        const val CHUNK = 1280 // 40 ms of microphone
        const val SLICE = 1920 // 40 ms of reply, so a flush is quick
        const val TAIL_MS = 300L
        val HEADSETS = setOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
        )
    }
}
