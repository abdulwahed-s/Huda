package com.aw.huda.video

import android.content.Context
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.aw.huda.R
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class VideoJobsChannel private constructor(
    private val context: Context,
    engine: FlutterEngine,
) : MethodChannel.MethodCallHandler, VideoRenderService.Listener {

    companion object {
        const val NAME = "com.aw.huda/video_jobs"

        fun attach(engine: FlutterEngine, context: Context): VideoJobsChannel = EngineScoped.once(
            engine,
            NAME,
            create = { VideoJobsChannel(context.applicationContext, engine) },
            restart = { VideoRenderService.stop(it.context) },
            dispose = { it.dispose() },
        )
    }

    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, NAME).also {
        it.setMethodCallHandler(this)
    }

    init {
        VideoRenderService.listener = this
    }

    private fun dispose() {
        channel.setMethodCallHandler(null)
        if (VideoRenderService.listener === this) VideoRenderService.listener = null
        VideoRenderService.stop(context)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "begin" -> {
                VideoRenderService.listener = this
                result.success(
                    VideoRenderService.start(
                        context,
                        job = call.argument<String>("job").orEmpty(),
                        title = call.argument<String>("title").orEmpty(),
                        text = call.argument<String>("text").orEmpty(),
                        progress = call.argument<Int>("progress") ?: -1,
                        cancel = call.argument<String>("cancel") ?: "Cancel",
                        channelName = call.argument<String>("channel") ?: "Video",
                    ),
                )
            }
            "update" -> {
                VideoRenderService.update(
                    context,
                    job = call.argument<String>("job").orEmpty(),
                    title = call.argument<String>("title").orEmpty(),
                    text = call.argument<String>("text").orEmpty(),
                    progress = call.argument<Int>("progress") ?: -1,
                )
                result.success(null)
            }
            "end" -> {
                VideoRenderService.stop(context)
                result.success(null)
            }
            "notify" -> result.success(notify(call))
            "dismiss" -> {
                call.argument<Int>("id")?.let { NotificationManagerCompat.from(context).cancel(it) }
                result.success(null)
            }
            "surface" -> {
                (call.arguments as? Map<*, *>)?.let {
                    VideoRenderService.show(context, VideoSurfaceNotification.Surface.from(it))
                }
                result.success(null)
            }
            "dismissSurface", "pendingOpen" -> result.success(null)
            "liveActivity" -> result.success(false)
            "backgroundTask" -> result.success(null)
            "requestAuthorization" -> result.success(
                NotificationManagerCompat.from(context).areNotificationsEnabled(),
            )
            else -> result.notImplemented()
        }
    }

    private fun notify(call: MethodCall): String {
        val id = call.argument<Int>("id") ?: return "failed"
        val manager = NotificationManagerCompat.from(context)
        if (!manager.areNotificationsEnabled()) return "notAllowed"
        VideoRenderService.ensureChannel(context, call.argument<String>("channel") ?: "Video")
        val job = Regex("\"job\":\"([^\"]*)\"").find(call.argument<String>("payload").orEmpty())
            ?.groupValues?.get(1).orEmpty()
        val builder = NotificationCompat.Builder(context, VideoRenderService.CHANNEL_ID)
            .setSmallIcon(
                if (call.argument<List<*>>("actions").isNullOrEmpty()) R.drawable.ic_notification_video
                else R.drawable.ic_notification_video_ready,
            )
            .setColor(com.aw.huda.miqaat.MiqaatLockLook.notice(context))
            .setContentTitle(call.argument<String>("title").orEmpty())
            .setContentText(call.argument<String>("body").orEmpty())
            .setStyle(NotificationCompat.BigTextStyle().bigText(call.argument<String>("body").orEmpty()))
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setContentIntent(VideoRenderService.openIntent(context, job, id))
        VideoSurfaceNotification.doneCover(call.argument<String>("cover"))?.let { builder.setLargeIcon(it) }
        call.argument<List<Map<String, Any?>>>("actions")?.forEachIndexed { index, action ->
            val label = action["label"] as? String ?: return@forEachIndexed
            val name = action["action"] as? String ?: return@forEachIndexed
            val intent = VideoRenderService.openIntent(
                context,
                job,
                id xor (0x40000000 + index + 1),
                action = name,
                actionPayload = action["payload"] as? String,
            )
            builder.addAction(0, label, intent)
        }
        val notification = builder.build()
        return try {
            manager.notify(id, notification)
            "posted"
        } catch (e: SecurityException) {
            "notAllowed"
        } catch (e: Exception) {
            "failed"
        }
    }

    override fun onCancel(job: String) {
        channel.invokeMethod("cancelRequested", mapOf("job" to job))
    }

    override fun onTimeout(job: String) {
        channel.invokeMethod("timeout", mapOf("job" to job))
    }
}
