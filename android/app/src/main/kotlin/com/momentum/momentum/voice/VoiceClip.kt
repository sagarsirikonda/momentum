package com.momentum.momentum.voice

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack

/** Plays one short 24 kHz sample. No microphone involved. */
object VoiceClip {
    private var track: AudioTrack? = null

    fun play(pcm: ByteArray?) {
        track?.let { t ->
            runCatching { t.stop() }
            t.release()
        }
        track = null
        if (pcm == null || pcm.size < 2) return
        val t = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(24000)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(pcm.size)
            .build()
        t.write(pcm, 0, pcm.size)
        t.play()
        track = t
    }
}
