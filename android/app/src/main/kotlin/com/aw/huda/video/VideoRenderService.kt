package com.aw.huda.video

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
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.aw.huda.R
import org.json.JSONObject

class VideoRenderService : Service() {

    interface Listener {
        fun onCancel(job: String)
        fun onTimeout(job: String)
    }

    companion object {
        private const val TAG = "HudaVideo"
        const val CHANNEL_ID = "huda_video_v1"
        const val NOTIFICATION_ID = 450_000_000

        const val TAP_EXTRA = "hudaReminderPayload"

        private const val ACTION_START = "com.aw.huda.video.START"
        private const val ACTION_CANCEL = "com.aw.huda.video.CANCEL"

        var listener: Listener? = null

        @Volatile
        private var requested = false

        @Volatile
        var running = false
            private set

        @Volatile
        private var job = ""

        @Volatile
        private var cancelLabel = "Cancel"

        @Volatile
        private var surface: VideoSurfaceNotification.Surface? = null

        fun payload(job: String): String =
            JSONObject().put("type", "video_ready").put("job", job).toString()

        fun ensureChannel(context: Context, name: String) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_DEFAULT).apply {
                    setShowBadge(true)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
        }

        fun start(
            context: Context,
            job: String,
            title: String,
            text: String,
            progress: Int,
            cancel: String,
            channelName: String,
        ): Boolean {
            ensureChannel(context, channelName)
            this.job = job
            cancelLabel = cancel
            val intent = Intent(context, VideoRenderService::class.java)
                .setAction(ACTION_START)
                .putExtra("title", title)
                .putExtra("text", text)
                .putExtra("progress", progress)
            return try {
                ContextCompat.startForegroundService(context, intent)
                requested = true
                true
            } catch (e: Exception) {
                Log.w(TAG, "foreground service refused", e)
                false
            }
        }

        internal fun show(context: Context, next: VideoSurfaceNotification.Surface) {
            if (!next.active) {
                if (surface?.job == next.job) surface = null
                return
            }
            surface = next
            job = next.job
            cancelLabel = next.cancel
            if (!running) return
            val manager = context.getSystemService(NotificationManager::class.java)
            try {
                manager.notify(NOTIFICATION_ID, surfaceNotification(context, next))
            } catch (e: SecurityException) {
            }
        }

        fun showing(job: String): Boolean = running && this.job == job

        private fun surfaceNotification(
            context: Context,
            next: VideoSurfaceNotification.Surface,
        ): Notification = VideoSurfaceNotification.build(
            context,
            next,
            openIntent(context, next.job, NOTIFICATION_ID),
            cancelIntent(context),
        )

        private fun cancelIntent(context: Context): PendingIntent = PendingIntent.getService(
            context,
            NOTIFICATION_ID,
            Intent(context, VideoRenderService::class.java).setAction(ACTION_CANCEL)
                .setData(Uri.parse("huda-video://cancel/$job"))
                .putExtra("job", job),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        fun update(context: Context, job: String, title: String, text: String, progress: Int) {
            if (!running) return
            this.job = job
            val manager = context.getSystemService(NotificationManager::class.java)
            try {
                manager.notify(NOTIFICATION_ID, progressNotification(context, title, text, progress))
            } catch (e: SecurityException) {
            }
        }

        fun stop(context: Context) {
            requested = false
            surface = null
            if (!running) {
                context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
                return
            }
            context.stopService(Intent(context, VideoRenderService::class.java))
        }

        internal fun openIntent(
            context: Context,
            job: String,
            requestCode: Int,
            action: String? = null,
            actionPayload: String? = null,
        ): PendingIntent {
            val intent = Intent(context, com.aw.huda.HudaActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP)
            intent.action = "com.aw.huda.video.OPEN"
            intent.data = Uri.parse("huda-video://job/$job" + (action?.let { "/$it" } ?: ""))
            intent.putExtra(TAP_EXTRA, actionPayload ?: payload(job))
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun progressNotification(
            context: Context,
            title: String,
            text: String,
            progress: Int,
        ): Notification {
            val cancel = cancelIntent(context)
            return NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification_video)
                .setColor(com.aw.huda.miqaat.MiqaatLockLook.notice(context))
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setProgress(1000, progress.coerceIn(0, 1000), progress < 0)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setShowWhen(false)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setContentIntent(openIntent(context, job, NOTIFICATION_ID))
                .addAction(0, cancelLabel, cancel)
                .build()
        }
    }

    private val main = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val shown = surface?.takeIf { it.job == job }
                val notification = if (shown != null) {
                    surfaceNotification(this, shown)
                } else {
                    progressNotification(
                        this,
                        intent.getStringExtra("title").orEmpty(),
                        intent.getStringExtra("text").orEmpty(),
                        intent.getIntExtra("progress", -1),
                    )
                }
                val type = when {
                    Build.VERSION.SDK_INT >= 35 -> ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING
                    Build.VERSION.SDK_INT >= 34 -> ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE
                    else -> 0
                }
                try {
                    if (Build.VERSION.SDK_INT >= 35) {
                        startForeground(NOTIFICATION_ID, notification, type)
                    } else {
                        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
                    }
                    running = true
                    if (!requested) stopSelf(startId)
                } catch (e: Exception) {
                    Log.w(TAG, "startForeground refused", e)
                    running = false
                    requested = false
                    main.post { listener?.onTimeout("") }
                    stopSelf()
                }
            }
            ACTION_CANCEL -> {
                val cancelled = intent.getStringExtra("job")
                if (running && cancelled != null && cancelled == job) {
                    main.post { listener?.onCancel(cancelled) }
                } else if (!requested) {
                    stopSelf(startId)
                }
            }
            null -> stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) = timedOut()

    @Deprecated("Android 15 calls the two-argument overload")
    override fun onTimeout(startId: Int) = timedOut()

    private fun timedOut() {
        val stopped = job
        requested = false
        running = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
        main.post { listener?.onTimeout(stopped) }
    }

    override fun onDestroy() {
        running = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
