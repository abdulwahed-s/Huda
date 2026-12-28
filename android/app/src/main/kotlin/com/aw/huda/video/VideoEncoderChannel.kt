package com.aw.huda.video

import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * `com.aw.huda/video` (`VideoEncoder` in Dart,
 * `lib/core/services/video/video_encoder.dart`):
 *
 * - `isSupported` → whether an H.264 encoder and an AAC encoder exist.
 * - `open {outputPath, width, height, fps, duration, clips: [{path, at}]}` →
 *   `{id, frames}`. `frames` is the session's binary channel.
 * - `finish {id}` → the output path once the MP4 is complete.
 * - `cancel {id}` → null; the partial file is deleted.
 *
 * Frames arrive on the session channel as raw RGBA, one frame per message,
 * handled on a background task queue straight from the engine's direct
 * buffer (no copy on this side). The reply is `[0]` when taken, or `[1]` +
 * UTF-8 `code\nmessage`.
 *
 * Method calls arrive on the main thread; open/finish/cancel work runs on a
 * small pool, results go back on the main thread.
 */
class VideoEncoderChannel private constructor(private val messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val NAME = "com.aw.huda/video"
        private const val FRAMES_PREFIX = "com.aw.huda/video/frames/"
        private val nextId = AtomicInteger(1)

        /** From `MainActivity.configureFlutterEngine`; call [dispose] on cleanup. */
        fun register(messenger: BinaryMessenger): VideoEncoderChannel =
            VideoEncoderChannel(messenger)

        /**
         * Once per engine, disposed with the engine rather than the Activity, so a
         * render running while the Activity is recreated keeps its sessions. A hot
         * restart cancels the sessions and keeps the channel.
         */
        fun attach(engine: FlutterEngine): VideoEncoderChannel = EngineScoped.once(
            engine,
            NAME,
            create = { VideoEncoderChannel(engine.dartExecutor.binaryMessenger) },
            restart = { it.cancelSessions() },
            dispose = { it.dispose() },
        )

        private val OK: ByteBuffer
            get() = ByteBuffer.allocateDirect(1).order(ByteOrder.nativeOrder()).put(0.toByte())

        private fun errorReply(code: String, message: String?): ByteBuffer {
            val bytes = "$code\n${message ?: ""}".toByteArray(Charsets.UTF_8)
            // The messenger sends `position()` bytes, so the buffer isn't flipped.
            return ByteBuffer.allocateDirect(1 + bytes.size).put(1.toByte()).put(bytes)
        }
    }

    private val channel = MethodChannel(messenger, NAME).also { it.setMethodCallHandler(this) }
    private val frameQueue = messenger.makeBackgroundTaskQueue()
    private val sessions = ConcurrentHashMap<Int, VideoEncodeSession>()
    private val pool: ExecutorService = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "huda-video").apply { isDaemon = true }
    }
    // Main thread only. An open can outlive its Dart isolate or engine.
    private var generation = 0
    private val main = Handler(Looper.getMainLooper())

    /** Engine teardown: every open session is cancelled (files deleted). */
    fun dispose() {
        channel.setMethodCallHandler(null)
        cancelSessions()
        pool.shutdown()
    }

    /** Cancels every open session (files deleted); the channel stays. */
    fun cancelSessions() {
        generation++
        for ((id, session) in sessions) {
            messenger.setMessageHandler(FRAMES_PREFIX + id, null)
            session.requestCancel()
            pool.execute { session.cancel() }
        }
        sessions.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> background(result) { isSupported() }
            "open" -> open(call, result)
            "finish" -> finish(call, result)
            "cancel" -> cancel(call, result)
            else -> result.notImplemented()
        }
    }

    private fun isSupported(): Boolean {
        val codecs = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
        fun has(mime: String) = codecs.any { info ->
            info.isEncoder && info.supportedTypes.any { it.equals(mime, ignoreCase = true) }
        }
        return has(MediaFormat.MIMETYPE_VIDEO_AVC) && has(MediaFormat.MIMETYPE_AUDIO_AAC)
    }

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val config = try {
            VideoEncodeSession.Config(
                outputPath = call.argument<String>("outputPath")
                    ?.takeIf { it.isNotEmpty() } ?: throw VideoEncodeException.invalid("outputPath"),
                width = call.argument<Int>("width") ?: throw VideoEncodeException.invalid("width"),
                height = call.argument<Int>("height") ?: throw VideoEncodeException.invalid("height"),
                fps = call.argument<Int>("fps") ?: throw VideoEncodeException.invalid("fps"),
                duration = (call.argument<Number>("duration") ?: throw VideoEncodeException.invalid("duration"))
                    .toDouble(),
                clips = (call.argument<List<Map<String, Any?>>>("clips") ?: emptyList()).map {
                    AudioTimeline.Clip(
                        path = it["path"] as? String ?: throw VideoEncodeException.invalid("clip path"),
                        at = (it["at"] as? Number ?: throw VideoEncodeException.invalid("clip at")).toDouble(),
                    )
                },
            ).also { it.validate() }
        } catch (e: VideoEncodeException) {
            result.error(e.code, e.message, null)
            return
        }
        val opening = generation
        pool.execute {
            val attempt = runCatching { VideoEncodeSession.open(config) }
            main.post {
                if (opening != generation) {
                    attempt.getOrNull()?.let { stale ->
                        // The engine's pool may already be shut down.
                        kotlin.concurrent.thread(name = "huda-video-cleanup") { stale.cancel() }
                    }
                    return@post
                }
                attempt.fold(
                    onSuccess = { registerSession(it, result) },
                    onFailure = { reportError(result, it) },
                )
            }
        }
    }

    private fun registerSession(session: VideoEncodeSession, result: MethodChannel.Result) {
        val id = nextId.getAndIncrement()
        val name = FRAMES_PREFIX + id
        try {
            messenger.setMessageHandler(name, { message, reply ->
                val outcome = try {
                    if (message == null) throw VideoEncodeException("invalid_argument", "empty frame")
                    session.addFrame(message)
                    OK
                } catch (e: VideoEncodeException) {
                    errorReply(e.code, e.message)
                } catch (e: Throwable) {
                    errorReply("codec", e.toString())
                }
                reply.reply(outcome)
            }, frameQueue)
        } catch (e: Throwable) {
            pool.execute { session.cancel() }
            reportError(result, e)
            return
        }
        sessions[id] = session
        result.success(mapOf("id" to id, "frames" to name))
    }

    private fun finish(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<Int>("id")
        val session = id?.let { sessions[it] }
        if (session == null) {
            result.error("closed", "No video session $id.", null)
            return
        }
        background(result) {
            try {
                session.finish()
            } finally {
                main.post {
                    if (sessions.remove(id, session)) messenger.setMessageHandler(FRAMES_PREFIX + id, null)
                }
            }
        }
    }

    private fun cancel(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<Int>("id")
        val session = id?.let { sessions.remove(it) }
        if (session == null) {
            result.success(null)
            return
        }
        // Stop the frame loop now; the cleanup waits for the frame in hand.
        session.requestCancel()
        messenger.setMessageHandler(FRAMES_PREFIX + id, null)
        background(result) {
            session.cancel()
            null
        }
    }

    private fun reportError(result: MethodChannel.Result, error: Throwable) {
        when (error) {
            is VideoEncodeException -> result.error(error.code, error.message, null)
            else -> result.error("codec", error.toString(), null)
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        val started = generation
        pool.execute {
            val outcome: Result<Any?> = try {
                Result.success(work())
            } catch (e: Throwable) {
                Result.failure(e)
            }
            main.post {
                if (started != generation) return@post
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { reportError(result, it) },
                )
            }
        }
    }
}

/** Codes match `VideoEncoderError` in Dart. */
class VideoEncodeException(val code: String, message: String?, cause: Throwable? = null) :
    Exception(message, cause) {
    companion object {
        fun invalid(what: String) = VideoEncodeException("invalid_argument", "Bad or missing $what.")
    }
}
