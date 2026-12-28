package com.aw.huda.video

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.util.Log
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.min
import kotlin.math.roundToLong

/**
 * The film's sound: every clip decoded (MP3/M4A via MediaExtractor +
 * MediaCodec), resampled to 44.1 kHz stereo, placed at its offset and mixed
 * over silence, then encoded to AAC-LC for the full film duration. With no
 * clips the track is pure silence, which some share targets require.
 *
 * Streaming: [pump] encodes just ahead of the video so memory stays flat
 * for a whole-surah film. Encoded samples go to [sink]. Not thread-safe;
 * the session serialises calls.
 */
internal class AudioTimeline(
    clips: List<Clip>,
    durationSeconds: Double,
    private val sink: Sink,
) {
    data class Clip(val path: String, val at: Double)

    interface Sink {
        fun onAudioFormat(format: MediaFormat)
        fun onAudioSample(buffer: ByteBuffer, info: MediaCodec.BufferInfo)
    }

    companion object {
        const val RATE = AudioSamples.RATE
        const val CHANNELS = 2
        const val BITRATE = 128_000
        private const val CHUNK_FRAMES = AudioSamples.AAC_PACKET
        private const val TIMEOUT_US = 10_000L

        /** Throws `audio_unreadable` when a clip can't be opened as audio. */
        fun probe(path: String) {
            if (!File(path).canRead()) {
                throw VideoEncodeException("audio_unreadable", "Can't read $path")
            }
            val extractor = MediaExtractor()
            try {
                extractor.setDataSource(path)
                if (ClipSource.audioTrack(extractor) < 0) {
                    throw VideoEncodeException("audio_unreadable", "No audio track in $path")
                }
            } catch (e: VideoEncodeException) {
                throw e
            } catch (e: Exception) {
                throw VideoEncodeException("audio_unreadable", "Can't open $path: $e", e)
            } finally {
                extractor.release()
            }
        }
    }

    private val totalFrames = (durationSeconds * RATE).roundToLong()
    private val sources = clips
        .map { ClipSource(it.path, (it.at * RATE).roundToLong()) }
        .filter { it.start < totalFrames }
        .sortedBy { it.start }
    private val encoder: MediaCodec
    private val priming: AacPriming.Delay
    private val leadingSilence: Int
    private var packet = 0L
    private var position = 0L // frames queued into the encoder
    private var inputDone = false
    private var outputDone = false
    private val info = MediaCodec.BufferInfo()
    private val mix = ShortArray(CHUNK_FRAMES * CHANNELS)
    private val accumulator = IntArray(CHUNK_FRAMES * CHANNELS)

    init {
        try {
            val candidate = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            val name = candidate.name
            priming = AacPriming.resolve(candidate)
            leadingSilence = AudioSamples.leadingSilence(priming.frames)
            encoder = MediaCodec.createByCodecName(name).also {
                try {
                    it.configure(AacPriming.format(), null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                    it.start()
                } catch (e: Exception) {
                    it.release()
                    throw e
                }
            }
            Log.i("HudaVideo", "AAC priming codec=$name frames=${priming.frames} source=${priming.source}")
        } catch (e: Exception) {
            throw VideoEncodeException("encoder_unavailable", "AAC encoder: $e", e)
        }
    }

    private fun usOf(frames: Long) = AudioSamples.frameTimeUs(frames)

    /** Encodes until the queued audio reaches [untilUs] (or the end). */
    fun pump(untilUs: Long, isCancelled: () -> Boolean) {
        var idle = 0
        while (!inputDone && usOf(position - leadingSilence) < untilUs) {
            if (isCancelled()) return
            val index = encoder.dequeueInputBuffer(if (idle > 0) TIMEOUT_US else 0)
            if (index < 0) {
                drain(false)
                if (++idle > 500) throw VideoEncodeException("codec", "AAC encoder stalled")
                continue
            }
            idle = 0
            val input = encoder.getInputBuffer(index)
                ?: throw VideoEncodeException("codec", "AAC input buffer missing")
            input.clear()
            val room = input.remaining() / (CHANNELS * 2)
            val content = position - leadingSilence
            val remaining = if (content < 0) -content else totalFrames - content
            val frames = min(min(CHUNK_FRAMES.toLong(), remaining), room.toLong()).toInt()
            if (frames <= 0) {
                encoder.queueInputBuffer(index, 0, 0, usOf(position), MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                inputDone = true
                releaseSources()
            } else {
                if (content < 0) mix.fill(0, 0, frames * CHANNELS) else render(content, frames)
                input.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().put(mix, 0, frames * CHANNELS)
                encoder.queueInputBuffer(index, 0, frames * CHANNELS * 2, usOf(position), 0)
                position += frames
            }
            drain(false)
        }
    }

    /** Encodes the rest and waits for the encoder's end of stream. */
    fun finish(isCancelled: () -> Boolean) {
        while (!inputDone) {
            pump(Long.MAX_VALUE, isCancelled)
            if (isCancelled()) return
        }
        drain(true)
    }

    private fun drain(untilEnd: Boolean) {
        var waits = 0
        while (!outputDone) {
            val index = encoder.dequeueOutputBuffer(info, if (untilEnd) TIMEOUT_US else 0)
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!untilEnd) return
                    if (++waits > 500) throw VideoEncodeException("codec", "AAC encoder never ended")
                }
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    val format = encoder.outputFormat
                    // The stream reaching the muxer already has priming removed.
                    format.setInteger(MediaFormat.KEY_ENCODER_DELAY, 0)
                    format.setInteger(MediaFormat.KEY_ENCODER_PADDING, 0)
                    sink.onAudioFormat(format)
                }
                index >= 0 -> {
                    val out = encoder.getOutputBuffer(index)
                    if (out != null && info.size > 0 &&
                        info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0
                    ) {
                        out.position(info.offset)
                        out.limit(info.offset + info.size)
                        val pts = AudioSamples.packetTimeUs(packet++, priming.frames)
                        if (pts >= 0 && pts < usOf(totalFrames)) {
                            info.presentationTimeUs = pts
                            sink.onAudioSample(out, info)
                        }
                    }
                    encoder.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
        }
    }

    /** Mixes every clip overlapping [from, from + frames) into [mix]. */
    private fun render(from: Long, frames: Int) {
        val samples = frames * CHANNELS
        java.util.Arrays.fill(accumulator, 0, samples, 0)
        val end = from + frames
        for (source in sources) {
            if (source.start >= end) break
            if (source.finished) continue
            val skip = if (source.start > from) (source.start - from).toInt() else 0
            source.mixInto(accumulator, skip, frames - skip)
        }
        for (i in 0 until samples) {
            val v = accumulator[i]
            mix[i] = (if (v > Short.MAX_VALUE) Short.MAX_VALUE.toInt() else if (v < Short.MIN_VALUE) Short.MIN_VALUE.toInt() else v).toShort()
        }
    }

    private fun releaseSources() = sources.forEach { it.release() }

    fun release() {
        releaseSources()
        runCatching { encoder.stop() }
        runCatching { encoder.release() }
    }
}

/**
 * One clip, decoded lazily in order and resampled to [AudioTimeline.RATE]
 * stereo by linear interpolation (recitations are 22.05–48 kHz speech;
 * most need none or an exact 2× step).
 */
private class ClipSource(private val path: String, val start: Long) {

    companion object {
        fun audioTrack(extractor: MediaExtractor): Int {
            for (i in 0 until extractor.trackCount) {
                val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) return i
            }
            return -1
        }
        private const val TIMEOUT_US = 10_000L
    }

    var finished = false
        private set

    private var extractor: MediaExtractor? = null
    private var decoder: MediaCodec? = null
    private var inputEnded = false
    private var decoderEnded = false
    private val info = MediaCodec.BufferInfo()

    private var sourceRate = 0
    private var sourceChannels = 0
    private var floatPcm = false
    private var padding = 0

    // Decoded stereo frames at the source rate, as floats in [-32768, 32767].
    private var left = FloatArray(8192)
    private var right = FloatArray(8192)
    private var count = 0 // frames held
    private var base = 0L // source index of left[0]
    private var cursor = 0.0 // next output frame's position in source frames

    private fun open() {
        val ex = MediaExtractor()
        try {
            ex.setDataSource(path)
            val track = audioTrack(ex)
            if (track < 0) throw VideoEncodeException("audio_unreadable", "No audio track in $path")
            ex.selectTrack(track)
            val format = ex.getTrackFormat(track)
            val mime = format.getString(MediaFormat.KEY_MIME)!!
            sourceRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            sourceChannels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            // Own gapless trimming here. Zero the keys before configure so
            // a decoder that implements them cannot skip the samples twice.
            fun takeTrim(key: String): Int {
                if (!format.containsKey(key)) return 0
                val frames = AudioSamples.trim(format.getInteger(key), sourceRate)
                format.setInteger(key, 0)
                return frames
            }
            cursor = takeTrim(MediaFormat.KEY_ENCODER_DELAY).toDouble()
            padding = takeTrim(MediaFormat.KEY_ENCODER_PADDING)
            val codec = MediaCodec.createDecoderByType(mime)
            try {
                codec.configure(format, null, null, 0)
                codec.start()
            } catch (e: Throwable) {
                runCatching { codec.release() }
                throw e
            }
            extractor = ex
            decoder = codec
        } catch (e: VideoEncodeException) {
            ex.release()
            throw e
        } catch (e: Exception) {
            ex.release()
            throw VideoEncodeException("audio_unreadable", "Can't decode $path: $e", e)
        }
    }

    /** Adds up to [frames] output frames into [acc] from output frame [skip]. */
    fun mixInto(acc: IntArray, skip: Int, frames: Int) {
        if (finished) return
        if (decoder == null && extractor == null) open()
        var i = 0
        while (i < frames) {
            val step = sourceRate.toDouble() / AudioTimeline.RATE
            val pos = cursor
            val index = pos.toLong()
            val needed = index + 1 - base // the frame after index, for interpolation
            val available = AudioSamples.available(count, padding)
            if (needed >= available && !decoderEnded) {
                decodeMore()
                continue
            }
            val local = (index - base).toInt()
            if (local >= available) { // decoder ended and no data left
                finish()
                return
            }
            val frac = (pos - index).toFloat()
            val nextLocal = if (local + 1 < available) local + 1 else local
            val l = left[local] + (left[nextLocal] - left[local]) * frac
            val r = right[local] + (right[nextLocal] - right[local]) * frac
            val at = (skip + i) * AudioTimeline.CHANNELS
            acc[at] += l.toInt()
            acc[at + 1] += r.toInt()
            cursor = pos + step
            i++
            // Drop consumed frames now and then to keep the buffer small.
            val consumed = (cursor.toLong() - base).toInt()
            if (consumed > 4096) compact(min(consumed, count))
        }
    }

    private fun compact(consumed: Int) {
        val keep = count - consumed
        System.arraycopy(left, consumed, left, 0, keep)
        System.arraycopy(right, consumed, right, 0, keep)
        count = keep
        base += consumed
    }

    private fun decodeMore() {
        val codec = decoder ?: return
        val ex = extractor ?: return
        var waits = 0
        while (true) {
            if (!inputEnded) {
                val inIndex = codec.dequeueInputBuffer(TIMEOUT_US)
                if (inIndex >= 0) {
                    val input = codec.getInputBuffer(inIndex)!!
                    val size = ex.readSampleData(input, 0)
                    if (size < 0) {
                        codec.queueInputBuffer(inIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputEnded = true
                    } else {
                        codec.queueInputBuffer(inIndex, 0, size, ex.sampleTime, 0)
                        ex.advance()
                    }
                }
            }
            val outIndex = codec.dequeueOutputBuffer(info, TIMEOUT_US)
            when {
                outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> readFormat(codec.outputFormat)
                outIndex >= 0 -> {
                    val out = codec.getOutputBuffer(outIndex)
                    if (out != null && info.size > 0) {
                        out.position(info.offset)
                        out.limit(info.offset + info.size)
                        append(out.order(ByteOrder.nativeOrder()))
                    }
                    codec.releaseOutputBuffer(outIndex, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                        decoderEnded = true
                        return
                    }
                    if (info.size > 0) return
                }
                else -> if (++waits > 500) {
                    throw VideoEncodeException("audio_unreadable", "Decoder stalled on $path")
                }
            }
        }
    }

    private fun readFormat(format: MediaFormat) {
        if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) sourceRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) sourceChannels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        floatPcm = format.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
            format.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
    }

    private fun append(pcm: ByteBuffer) {
        val channels = sourceChannels.coerceAtLeast(1)
        val frames = if (floatPcm) pcm.remaining() / (4 * channels) else pcm.remaining() / (2 * channels)
        ensure(count + frames)
        if (floatPcm) {
            val f = pcm.asFloatBuffer()
            for (i in 0 until frames) {
                val l = f.get(i * channels) * 32767f
                val r = if (channels > 1) f.get(i * channels + 1) * 32767f else l
                left[count + i] = l
                right[count + i] = r
            }
        } else {
            val s = pcm.asShortBuffer()
            for (i in 0 until frames) {
                val l = s.get(i * channels).toFloat()
                val r = if (channels > 1) s.get(i * channels + 1).toFloat() else l
                left[count + i] = l
                right[count + i] = r
            }
        }
        count += frames
    }

    private fun ensure(capacity: Int) {
        if (capacity <= left.size) return
        var size = left.size
        while (size < capacity) size *= 2
        left = left.copyOf(size)
        right = right.copyOf(size)
    }

    private fun finish() {
        finished = true
        release()
    }

    fun release() {
        decoder?.let { runCatching { it.stop() }; runCatching { it.release() } }
        extractor?.release()
        decoder = null
        extractor = null
        // A released source never reopens.
        if (!finished) finished = true
    }
}
