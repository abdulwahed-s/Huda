package com.aw.huda.video

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.os.Build
import android.os.SystemClock
import android.util.Log
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs

/** Measures the delay for the exact AAC encoder and format used by AudioTimeline. */
internal object AacPriming {
    data class Delay(val frames: Int, val source: String)

    private const val MIME = MediaFormat.MIMETYPE_AUDIO_AAC
    private const val PACKET = AudioSamples.AAC_PACKET
    private const val CHANNELS = AudioTimeline.CHANNELS
    private const val IMPULSE = PACKET * 2 + PACKET / 2
    private const val PROBE_FRAMES = PACKET * 12
    private val delays = mutableMapOf<Pair<String, String>, Delay>()

    fun format() = MediaFormat.createAudioFormat(MIME, AudioSamples.RATE, CHANNELS).apply {
        setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        setInteger(MediaFormat.KEY_BIT_RATE, AudioTimeline.BITRATE)
        setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, PACKET * CHANNELS * 2 * 4)
    }

    // MediaCodec has no component-version API. The build fingerprint identifies
    // the vendor build. Keep the cache process-local so a restarted media module
    // cannot leave a stale measurement on disk.
    @Synchronized
    fun resolve(codec: MediaCodec): Delay {
        val key = codec.name to Build.FINGERPRINT
        var output: MediaFormat? = null
        val packets = mutableListOf<ByteArray>()
        try {
            delays[key]?.let { return it }
            codec.configure(format(), null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            var frame = 0
            pump(codec, { buffer ->
                val frames = minOf(buffer.remaining() / (CHANNELS * 2), PACKET, PROBE_FRAMES - frame)
                val pts = AudioSamples.frameTimeUs(frame.toLong())
                buffer.order(ByteOrder.LITTLE_ENDIAN)
                repeat(frames) {
                    val sample = if (frame++ == IMPULSE) 30_000.toShort() else 0.toShort()
                    repeat(CHANNELS) { buffer.putShort(sample) }
                }
                frames * CHANNELS * 2 to pts
            }, { format ->
                output = format
                val reported = runCatching { format.getInteger(MediaFormat.KEY_ENCODER_DELAY) }
                    .getOrNull()
                if (reported != null && AudioSamples.validDelay(reported)) {
                    return Delay(reported, "encoder-delay").also { delays[key] = it }
                }
            }, { pcm ->
                packets.add(ByteArray(pcm.remaining()).also { pcm.get(it) })
            })
        } catch (e: Exception) {
            output = null
            Log.w("HudaVideo", "AAC priming probe encode failed for ${key.first}", e)
        } finally {
            runCatching { codec.release() }
        }
        val decoded = runCatching {
            output?.takeIf { packets.isNotEmpty() }?.let { decode(it, packets) }
        }.onFailure { Log.w("HudaVideo", "AAC priming probe decode failed for ${key.first}", it) }
            .getOrNull()
        return (decoded?.let { Delay(it, "calibration") }
            ?: Delay(AudioSamples.FALLBACK_DELAY, "fallback")).also { delays[key] = it }
    }

    private fun decode(format: MediaFormat, packets: List<ByteArray>): Int? {
        format.setInteger(MediaFormat.KEY_ENCODER_DELAY, 0)
        format.setInteger(MediaFormat.KEY_ENCODER_PADDING, 0)
        val decoder = MediaCodec.createDecoderByType(MIME)
        try {
            decoder.configure(format, null, null, 0)
            decoder.start()
            var next = 0
            var channels = CHANNELS
            var frame = 0
            var peakFrame = -1
            var peak = 0
            pump(decoder, { buffer ->
                val pts = AudioSamples.frameTimeUs(next.toLong() * PACKET)
                val size = if (next < packets.size) buffer.put(packets[next++]).position() else 0
                size to pts
            }, { pcm ->
                check(pcm.getInteger(MediaFormat.KEY_SAMPLE_RATE) == AudioSamples.RATE)
                channels = pcm.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                check(channels > 0)
                check(!pcm.containsKey(MediaFormat.KEY_PCM_ENCODING) ||
                    pcm.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_16BIT)
            }, { buffer ->
                val pcm = buffer.order(ByteOrder.nativeOrder()).asShortBuffer()
                while (pcm.remaining() >= channels) {
                    repeat(channels) {
                        val amplitude = abs(pcm.get().toInt())
                        if (amplitude > peak) {
                            peak = amplitude
                            peakFrame = frame
                        }
                    }
                    frame++
                }
            })
            return AudioSamples.measuredDelay(IMPULSE, peakFrame, peak)
        } finally {
            runCatching { decoder.release() }
        }
    }

    /** Feed small buffers with a hard deadline. Codec-config bytes live in the format. */
    private inline fun pump(
        codec: MediaCodec,
        input: (ByteBuffer) -> Pair<Int, Long>,
        format: (MediaFormat) -> Unit,
        output: (ByteBuffer) -> Unit,
    ) {
        val info = MediaCodec.BufferInfo()
        val deadline = SystemClock.elapsedRealtime() + 1500
        var inputDone = false
        while (SystemClock.elapsedRealtime() < deadline) {
            if (!inputDone) {
                val index = codec.dequeueInputBuffer(0)
                if (index >= 0) {
                    val buffer = checkNotNull(codec.getInputBuffer(index))
                    buffer.clear()
                    val (size, pts) = input(buffer)
                    inputDone = size == 0
                    codec.queueInputBuffer(index, 0, size, pts,
                        if (inputDone) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                }
            }
            when (val index = codec.dequeueOutputBuffer(info, 5_000)) {
                MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> format(codec.outputFormat)
                MediaCodec.INFO_TRY_AGAIN_LATER, MediaCodec.INFO_OUTPUT_BUFFERS_CHANGED -> Unit
                else -> if (index >= 0) {
                    try {
                        if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                            val bytes = checkNotNull(codec.getOutputBuffer(index))
                            bytes.position(info.offset)
                            bytes.limit(info.offset + info.size)
                            output(bytes)
                        }
                    } finally {
                        codec.releaseOutputBuffer(index, false)
                    }
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }
        error("AAC probe timed out")
    }
}
