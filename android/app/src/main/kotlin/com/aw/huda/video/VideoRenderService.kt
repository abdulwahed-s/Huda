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

/**
 * Keeps Huda's process in the foreground while a video renders, so the user
 * can leave the app (owner decision 8). Rendering itself runs in the main
 * Flutter engine; this service only holds the process at foreground priority
 * (no cached-app freezer, no low-memory kill) and shows the ongoing progress
 * notification with a Cancel action.
 *
 * Foreground service type:
 * - Android 15+: `mediaProcessing` (FOREGROUND_SERVICE_MEDIA_PROCESSING). The
 *   system allows it 6 hours in 24; at the limit [onTimeout] stops it and
 *   Dart pauses in the background until Huda is opened again.
 * - Android 14: `shortService` (no permission; about 3 minutes, then
 *   [onTimeout], as above). mediaProcessing doesn't exist there and Huda
 *   doesn't declare dataSync (removed from the manifest on purpose).
 * - Android 10–13: no type is needed.
 * It is started only from Dart while Huda is in front (Android 12+ forbids
 * starting it from the background).
 */
class VideoRenderService : Service() {

    interface Listener {
        fun onCancel(job: String)
        fun onTimeout(job: String)
    }

    companion object {
        private const val TAG = "HudaVideo"
        const val CHANNEL_ID = "huda_video_v1"
        const val NOTIFICATION_ID = 450_000_000

        // Routed by NotificationTaps (via huda_notifications' reminder taps).
        const val TAP_EXTRA = "hudaReminderPayload"

        private const val ACTION_START = "com.aw.huda.video.START"
        private const val ACTION_CANCEL = "com.aw.huda.video.CANCEL"

        /** Main thread only. */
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

        /** The job as the surfaces last showed it (phase 4c). */
        @Volatile
        private var surface: VideoSurfaceNotification.Surface? = null

        fun payload(job: String): String =
            JSONObject().put("type", "video_ready").put("job", job).toString()

        fun ensureChannel(context: Context, name: String) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(NotificationManager::class.java)
            // Default importance: the done notification alerts once; the
            // ongoing progress notification is silent (setSilent/onlyAlertOnce).
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_DEFAULT).apply {
                    setShowBadge(true)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
        }

        /** Starts the service in front. False when Android refuses. */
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
                // ForegroundServiceStartNotAllowedException (background start,
                // or the mediaProcessing allowance is used up) and friends.
                Log.w(TAG, "foreground service refused", e)
                false
            }
        }

        /**
         * Shows [next] in the ongoing notification (Android 16: ProgressStyle,
         * promoted; before: the classic bar). Kept for a restart of the
         * service; ignored once the job is no longer in progress (the done
         * notification is posted separately).
         */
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
                // POST_NOTIFICATIONS denied: the service still runs.
            }
        }

        /** Whether the ongoing notification is up (the service runs). */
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
                // POST_NOTIFICATIONS denied: the service still runs.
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
            // A distinct data URI keeps each job's (and button's) PendingIntent apart.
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
                // A restart (after Android's time limit) shows where it was.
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
                        // ServiceCompat (androidx.core 1.18) masks types to the
                        // Android 14 set, so mediaProcessing became "none" and
                        // Android refused the service. Call the platform API.
                        startForeground(NOTIFICATION_ID, notification, type)
                    } else {
                        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
                    }
                    running = true
                    // end or engine teardown may have beaten onStartCommand.
                    if (!requested) stopSelf(startId)
                } catch (e: Exception) {
                    Log.w(TAG, "startForeground refused", e)
                    running = false
                    requested = false
                    // A refusal is not a timeout. Do not immediately retry.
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
            // A restart by the system after a kill: the render died with the
            // engine; Dart reports it as interrupted on the next launch.
            null -> stopSelf()
        }
        return START_NOT_STICKY
    }

    /** Android 15+: the mediaProcessing allowance is used up. */
    override fun onTimeout(startId: Int, fgsType: Int) = timedOut()

    /** Android 14: the short service's few minutes are over. */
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
