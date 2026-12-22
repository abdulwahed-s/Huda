package com.aw.huda.video

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import android.util.Log
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/**
 * One MP4: H.264 from RGBA frames (own BT.709 conversion into the codec's
 * YUV input image, so colour never depends on a vendor's RGB path) plus the
 * [AudioTimeline]'s AAC, muxed by [MediaMuxer].
 *
 * Calls come from the frame task queue (addFrame) and the channel pool
 * (finish, cancel); [lock] serialises them. [requestCancel] is lock-free so
 * a waiting frame loop stops at once.
 */
internal class VideoEncodeSession private constructor(
    private val config: Config,
    private val codec: MediaCodec,
    val codecName: String,
) : AudioTimeline.Sink {

    data class Config(
        val outputPath: String,
        val width: Int,
        val height: Int,
        val fps: Int,
        val duration: Double,
        val clips: List<AudioTimeline.Clip>,
    ) {
        val frameLimit: Int get() = kotlin.math.ceil(duration * fps - 1e-6).toInt()

        fun validate() {
            if (width <= 0 || height <= 0 || width % 2 != 0 || height % 2 != 0) {
                throw VideoEncodeException("invalid_argument", "Size must be positive and even: ${width}x$height")
            }
            if (fps <= 0 || fps > 120) throw VideoEncodeException("invalid_argument", "Bad frame rate $fps")
            if (!(duration > 0.0) || duration.isInfinite()) {
                throw VideoEncodeException("invalid_argument", "Bad duration $duration")
            }
            if (clips.any { !(it.at >= 0.0) || it.at.isInfinite() }) {
                throw VideoEncodeException("invalid_argument", "Clip offsets must be ≥ 0")
            }
        }
    }

    companion object {
        private const val TAG = "HudaVideo"
        private const val MIME = MediaFormat.MIMETYPE_VIDEO_AVC
        private const val TIMEOUT_US = 10_000L
        private const val MAX_PENDING_SAMPLES = 240

        /**
         * About 0.16 bits per pixel per frame: 1080×1920@30 ≈ 10 Mb/s,
         * 720×1280@30 ≈ 4.4 Mb/s. Painted gilding needs the headroom; the
         * still frames between moves cost little in VBR.
         */
        fun bitrateFor(width: Int, height: Int, fps: Int): Int =
            (width.toLong() * height * fps * 16 / 100).coerceIn(1_000_000L, 40_000_000L).toInt()

        fun open(config: Config): VideoEncodeSession {
            config.clips.forEach { AudioTimeline.probe(it.path) }
            val (codec, name) = createEncoder(config)
            val session = try {
                VideoEncodeSession(config, codec, name)
            } catch (e: Throwable) {
                runCatching { codec.stop() }
                runCatching { codec.release() }
                throw e
            }
            try {
                session.start()
            } catch (e: Throwable) {
                session.fail()
                throw e
            }
            return session
        }

        /** Hardware encoders first; the first that accepts the format wins. */
        private fun createEncoder(config: Config): Pair<MediaCodec, String> {
            val candidates = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filter { info ->
                info.isEncoder && info.supportedTypes.any { it.equals(MIME, ignoreCase = true) }
            }.filter { info ->
                runCatching {
                    val caps = info.getCapabilitiesForType(MIME)
                    caps.videoCapabilities?.isSizeSupported(config.width, config.height) == true &&
                        caps.colorFormats.contains(MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
                }.getOrDefault(false)
            }.sortedBy { if (isSoftware(it)) 1 else 0 }
            if (candidates.isEmpty()) {
                throw VideoEncodeException(
                    "unsupported",
                    "No H.264 encoder for ${config.width}x${config.height}",
                )
            }
            var last: Throwable? = null
            for (info in candidates) {
                val caps = info.getCapabilitiesForType(MIME)
                for (withProfile in listOf(true, false)) {
                    val format = videoFormat(config, caps, withProfile)
                    val codec = try {
                        MediaCodec.createByCodecName(info.name)
                    } catch (e: Exception) {
                        last = e
                        break
                    }
                    try {
                        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                        codec.start()
                        Log.i(TAG, "encoder ${info.name} profile=$withProfile $format")
                        return codec to info.name
                    } catch (e: Exception) {
                        last = e
                        Log.w(TAG, "encoder ${info.name} profile=$withProfile rejected: $e")
                        runCatching { codec.release() }
                    }
                }
            }
            throw VideoEncodeException("encoder_unavailable", "No H.264 encoder started: $last", last)
        }

        private fun isSoftware(info: MediaCodecInfo): Boolean {
            if (Build.VERSION.SDK_INT >= 29) return info.isSoftwareOnly
            val name = info.name.lowercase()
            return name.startsWith("omx.google.") || name.startsWith("c2.android.")
        }

        private fun videoFormat(
            config: Config,
            caps: MediaCodecInfo.CodecCapabilities,
            withProfile: Boolean,
        ): MediaFormat = MediaFormat.createVideoFormat(MIME, config.width, config.height).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
            )
            val wanted = bitrateFor(config.width, config.height, config.fps)
            val bitrate = caps.videoCapabilities?.bitrateRange?.clamp(wanted) ?: wanted
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setInteger(MediaFormat.KEY_FRAME_RATE, config.fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            // Matches Bt709Converter; written into the stream's VUI.
            setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
            setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
            setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
            val encoder = caps.encoderCapabilities
            if (encoder != null && encoder.isBitrateModeSupported(MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)) {
                setInteger(MediaFormat.KEY_BITRATE_MODE, MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)
            }
            if (withProfile) {
                val high = caps.profileLevels
                    .filter { it.profile == MediaCodecInfo.CodecProfileLevel.AVCProfileHigh }
                    .maxByOrNull { it.level }
                if (high != null) {
                    setInteger(MediaFormat.KEY_PROFILE, high.profile)
                    // 4.1 covers 1080×1920@30; never ask above what the codec lists.
                    setInteger(
                        MediaFormat.KEY_LEVEL,
                        minOf(high.level, MediaCodecInfo.CodecProfileLevel.AVCLevel41),
                    )
                }
            }
        }
    }

    private val lock = ReentrantLock()
    private val cancelled = AtomicBoolean(false)
    private val converter = Bt709Converter(config.width, config.height)
    private val frameBytes = config.width * config.height * 4
    private val info = MediaCodec.BufferInfo()
    private val muxer: MediaMuxer
    private val audio: AudioTimeline

    private var videoTrack = -1
    private var audioTrack = -1
    private var videoFormat: MediaFormat? = null
    private var audioFormat: MediaFormat? = null
    private var muxing = false
    private val pending = ArrayList<Pair<Boolean, Sample>>() // (isVideo, sample)
    private var frames = 0
    private var videoEnded = false
    private var closed = false
    private var failure: VideoEncodeException? = null

    private class Sample(val data: ByteBuffer, val pts: Long, val flags: Int)

    init {
        val file = File(config.outputPath)
        try {
            file.parentFile?.mkdirs()
            if (file.exists()) file.delete()
            muxer = MediaMuxer(config.outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        } catch (e: IOException) {
            runCatching { codec.stop() }
            runCatching { codec.release() }
            throw VideoEncodeException("io", "Can't create ${config.outputPath}: $e", e)
        }
        audio = try {
            AudioTimeline(config.clips, config.duration, this)
        } catch (e: Throwable) {
            runCatching { muxer.release() }
            runCatching { codec.stop() }
            runCatching { codec.release() }
            file.delete()
            throw e
        }
    }

    private fun start() = lock.withLock {
        // Prime the audio so its format is known before the first video
        // sample needs the muxer.
        audio.pump(500_000L) { cancelled.get() }
    }

    fun requestCancel() = cancelled.set(true)

    fun addFrame(rgba: ByteBuffer) = lock.withLock {
        checkOpen()
        if (rgba.remaining() != frameBytes) {
            throw VideoEncodeException("invalid_argument", "A frame must be $frameBytes bytes, got ${rgba.remaining()}")
        }
        if (frames >= config.frameLimit) return@withLock
        try {
            val pts = frames.toLong() * 1_000_000L / config.fps
            audio.pump(pts + 1_000_000L) { cancelled.get() }
            var index: Int
            var waits = 0
            while (true) {
                if (cancelled.get()) throw VideoEncodeException("closed", "Cancelled")
                index = codec.dequeueInputBuffer(if (waits == 0) 0 else TIMEOUT_US)
                if (index >= 0) break
                drainVideo(false)
                if (++waits > 1000) throw VideoEncodeException("codec", "H.264 encoder stalled")
            }
            val image = codec.getInputImage(index)
                ?: throw VideoEncodeException("codec", "$codecName gave no input image")
            converter.convert(rgba, image)
            codec.queueInputBuffer(index, 0, config.width * config.height * 3 / 2, pts, 0)
            frames++
            drainVideo(false)
        } catch (e: VideoEncodeException) {
            fail(e)
            throw e
        } catch (e: Throwable) {
            val error = VideoEncodeException("codec", e.toString(), e)
            fail(error)
            throw error
        }
    }

    /** Returns the output path once the MP4 is complete. */
    fun finish(): String = lock.withLock {
        checkOpen()
        try {
            if (frames == 0) throw VideoEncodeException("invalid_argument", "No frames were added")
            signalVideoEnd()
            audio.finish { cancelled.get() }
            if (cancelled.get()) throw VideoEncodeException("closed", "Cancelled")
            drainVideo(true)
            if (!muxing) throw VideoEncodeException("codec", "The muxer never started")
            // A muxer.stop() failure lands in fail(), which deletes the file.
            release(deleteFile = false)
            closed = true
            config.outputPath
        } catch (e: VideoEncodeException) {
            fail(e)
            throw e
        } catch (e: Throwable) {
            val error = VideoEncodeException("codec", e.toString(), e)
            fail(error)
            throw error
        }
    }

    fun cancel() {
        cancelled.set(true)
        lock.withLock {
            if (closed) return
            closed = true
            failure = VideoEncodeException("closed", "Cancelled")
            release(deleteFile = true)
        }
    }

    /** Releases everything and deletes the partial file. */
    fun fail(error: VideoEncodeException? = null) = lock.withLock {
        if (closed) return@withLock
        closed = true
        failure = error ?: VideoEncodeException("codec", "Failed")
        release(deleteFile = true)
    }

    private fun checkOpen() {
        failure?.let { throw it }
        if (closed || cancelled.get()) throw VideoEncodeException("closed", "The session is closed")
    }

    private fun signalVideoEnd() {
        var waits = 0
        while (true) {
            val index = codec.dequeueInputBuffer(TIMEOUT_US)
            if (index >= 0) {
                val pts = frames.toLong() * 1_000_000L / config.fps
                codec.queueInputBuffer(index, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                return
            }
            drainVideo(false)
            if (++waits > 1000) throw VideoEncodeException("codec", "H.264 encoder stalled at end")
        }
    }

    private fun drainVideo(untilEnd: Boolean) {
        var waits = 0
        while (!videoEnded) {
            val index = codec.dequeueOutputBuffer(info, if (untilEnd) TIMEOUT_US else 0)
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!untilEnd) return
                    if (cancelled.get()) throw VideoEncodeException("closed", "Cancelled")
                    if (++waits > 1000) throw VideoEncodeException("codec", "H.264 encoder never ended")
                }
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    videoFormat = codec.outputFormat
                    startMuxerIfReady()
                }
                index >= 0 -> {
                    val out = codec.getOutputBuffer(index)
                    if (out != null && info.size > 0 &&
                        info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0
                    ) {
                        out.position(info.offset)
                        out.limit(info.offset + info.size)
                        write(true, out, info)
                    }
                    codec.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) videoEnded = true
                }
            }
        }
    }

    override fun onAudioFormat(format: MediaFormat) {
        audioFormat = format
        startMuxerIfReady()
    }

    override fun onAudioSample(buffer: ByteBuffer, info: MediaCodec.BufferInfo) = write(false, buffer, info)

    private fun startMuxerIfReady() {
        if (muxing) return
        val video = videoFormat ?: return
        val sound = audioFormat ?: return
        videoTrack = muxer.addTrack(video)
        audioTrack = muxer.addTrack(sound)
        muxer.start()
        muxing = true
        for ((isVideo, sample) in pending) {
            val bufferInfo = MediaCodec.BufferInfo().apply {
                set(0, sample.data.remaining(), sample.pts, sample.flags)
            }
            muxer.writeSampleData(if (isVideo) videoTrack else audioTrack, sample.data, bufferInfo)
        }
        pending.clear()
    }

    private fun write(isVideo: Boolean, data: ByteBuffer, info: MediaCodec.BufferInfo) {
        if (muxing) {
            muxer.writeSampleData(if (isVideo) videoTrack else audioTrack, data, info)
            return
        }
        if (pending.size >= MAX_PENDING_SAMPLES) {
            throw VideoEncodeException("codec", "The muxer couldn't start (track formats missing)")
        }
        val copy = ByteBuffer.allocateDirect(data.remaining())
        copy.put(data)
        copy.flip()
        pending.add(isVideo to Sample(copy, info.presentationTimeUs, info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME))
    }

    private fun release(deleteFile: Boolean) {
        runCatching { codec.stop() }
        runCatching { codec.release() }
        audio.release()
        if (muxing && !deleteFile) {
            muxer.stop()
        } else if (muxing) {
            runCatching { muxer.stop() }
        }
        runCatching { muxer.release() }
        pending.clear()
        if (deleteFile) File(config.outputPath).delete()
    }
}
