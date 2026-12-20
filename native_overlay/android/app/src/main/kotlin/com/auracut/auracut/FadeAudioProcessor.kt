package com.auracut.auracut

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import java.nio.ByteBuffer

/**
 * Linear fade in / fade out on 16-bit PCM audio. It sits after the speed
 * processor, so [totalMs] is the clip length as heard in the export.
 */
@UnstableApi
class FadeAudioProcessor(
    private val fadeInMs: Long,
    private val fadeOutMs: Long,
    private val totalMs: Long,
) : BaseAudioProcessor() {
    private var framesDone = 0L

    override fun onConfigure(
        inputAudioFormat: AudioProcessor.AudioFormat,
    ): AudioProcessor.AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT) {
            throw AudioProcessor.UnhandledAudioFormatException(inputAudioFormat)
        }
        return inputAudioFormat
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val format = inputAudioFormat
        val frames = inputBuffer.remaining() / format.bytesPerFrame
        val out = replaceOutputBuffer(frames * format.bytesPerFrame)
        val channels = format.channelCount
        val rate = format.sampleRate.toDouble()
        for (i in 0 until frames) {
            val tMs = (framesDone + i) * 1000.0 / rate
            var gain = 1.0
            if (fadeInMs > 0 && tMs < fadeInMs) gain = tMs / fadeInMs
            if (fadeOutMs > 0) {
                val remaining = totalMs - tMs
                if (remaining < fadeOutMs) gain = minOf(gain, maxOf(0.0, remaining / fadeOutMs))
            }
            for (c in 0 until channels) {
                val sample = inputBuffer.getShort().toInt()
                out.putShort((sample * gain).toInt().coerceIn(-32768, 32767).toShort())
            }
        }
        framesDone += frames
        out.flip()
    }

    override fun onFlush() {
        framesDone = 0
    }
}
