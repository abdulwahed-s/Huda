package com.aw.huda.video

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.graphics.ColorUtils
import com.aw.huda.R
import com.aw.huda.miqaat.MiqaatLockLook

/**
 * One render job as Android shows it (spec M3.2 `n1`–`n3`), from the Dart
 * `VideoSurface` map (`lib/core/services/video/video_surface.dart`).
 *
 * - **Android 16+** (API 36): `Notification.ProgressStyle`, segmented by part
 *   only when the user split the video, Huda's slate riding the bar, and the
 *   video's cover as the large icon, painted in as the video is (grey below,
 *   colour above). On 16 QPR1+ (36.1) it asks to be **promoted** (a Live
 *   Update: the status-bar chip with the time left) when the user allows it.
 * - **Older:** the classic ongoing notification with a bar (`n3`).
 *
 * Both carry Cancel. Nothing here posts; [VideoRenderService] does.
 */
internal object VideoSurfaceNotification {
    private const val TAG = "HudaVideo"

    /** One job as Dart sent it. */
    data class Surface(
        val job: String,
        val stage: String,
        val headline: String,
        val subject: String,
        val status: String,
        val line: String,
        val chip: String,
        /** Permille, −1 while indeterminate. */
        val progress: Int,
        /** Permille per part; one entry unless split. */
        val segments: List<Int>,
        val cover: String?,
        val cancel: String,
        val channel: String,
    ) {
        val active: Boolean get() = stage in setOf("waiting", "preparing", "making", "paused")

        companion object {
            fun from(map: Map<*, *>): Surface {
                val labels = map["labels"] as? Map<*, *> ?: emptyMap<Any, Any>()
                return Surface(
                    job = map["job"] as? String ?: "",
                    stage = map["stage"] as? String ?: "making",
                    headline = map["headline"] as? String ?: "",
                    subject = map["subject"] as? String ?: "",
                    status = map["status"] as? String ?: "",
                    line = map["line"] as? String ?: "",
                    chip = map["chip"] as? String ?: "",
                    progress = (map["progress"] as? Number)?.toInt() ?: -1,
                    segments = (map["segments"] as? List<*>)?.mapNotNull { (it as? Number)?.toInt() }
                        ?.filter { it > 0 }?.takeIf { it.isNotEmpty() } ?: listOf(1000),
                    cover = map["cover"] as? String,
                    cancel = labels["cancel"] as? String ?: "Cancel",
                    channel = labels["channel"] as? String ?: "Video",
                )
            }
        }
    }

    /** Android 16 QPR1 (36.1) promotes ongoing notifications to Live Updates. */
    private fun supportsPromotion(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA &&
            Build.VERSION.SDK_INT_FULL >= Build.VERSION_CODES_FULL.BAKLAVA_1

    fun build(
        context: Context,
        surface: Surface,
        contentIntent: PendingIntent?,
        cancelIntent: PendingIntent,
    ): Notification =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            progressStyle(context, surface, contentIntent, cancelIntent)
        } else {
            classic(context, surface, contentIntent, cancelIntent)
        }

    /** `n1`/`n2`: Android 16's progress-centric notification. */
    @SuppressLint("NewApi")
    private fun progressStyle(
        context: Context,
        surface: Surface,
        contentIntent: PendingIntent?,
        cancelIntent: PendingIntent,
    ): Notification {
        val density = context.resources.displayMetrics.density
        val total = surface.segments.sum().coerceAtLeast(1)
        val tone = MiqaatLockLook.notice(context)
        val style = Notification.ProgressStyle()
            .setStyledByProgress(true)
            .setProgressSegments(surface.segments.map { Notification.ProgressStyle.Segment(it).setColor(tone) })
            .setProgressTrackerIcon(Icon.createWithBitmap(tracker(context, (24 * density).toInt(), tone)))
        if (surface.progress < 0) {
            style.setProgressIndeterminate(true)
        } else {
            style.setProgress((surface.progress.toLong() * total / 1000).toInt().coerceIn(0, total))
        }
        val builder = Notification.Builder(context, VideoRenderService.CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification_video)
            .setColor(tone)
            .setContentTitle(surface.headline)
            // "Al-Baqarah 255–257 · 1 min left" (the status only when there is one).
            .setContentText(surface.line)
            .setStyle(style)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(contentIntent)
            .addAction(Notification.Action.Builder(null as Icon?, surface.cancel, cancelIntent).build())
        cover(context, surface)?.let { builder.setLargeIcon(Icon.createWithBitmap(it)) }
        if (supportsPromotion() && surface.stage == "making") {
            builder.setRequestPromotedOngoing(true)
            if (surface.chip.isNotEmpty()) builder.setShortCriticalText(surface.chip)
        }
        val notification = builder.build()
        if (supportsPromotion()) logPromotion(context, notification)
        return notification
    }

    /** `n3`: the ongoing notification with a bar, before Android 16. */
    private fun classic(
        context: Context,
        surface: Surface,
        contentIntent: PendingIntent?,
        cancelIntent: PendingIntent,
    ): Notification = NotificationCompat.Builder(context, VideoRenderService.CHANNEL_ID)
        .setSmallIcon(R.drawable.ic_notification_video)
        .setColor(MiqaatLockLook.notice(context))
        .setContentTitle(surface.headline)
        .setContentText(surface.line)
        .setProgress(1000, surface.progress.coerceIn(0, 1000), surface.progress < 0)
        .setOngoing(true)
        .setOnlyAlertOnce(true)
        .setSilent(true)
        .setShowWhen(false)
        .setCategory(NotificationCompat.CATEGORY_PROGRESS)
        .setPriority(NotificationCompat.PRIORITY_LOW)
        .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
        .setContentIntent(contentIntent)
        .addAction(0, surface.cancel, cancelIntent)
        .build()

    /** Says once per state why Android did or didn't promote it (phase 6 reads logcat). */
    private var lastPromotionLog = ""

    @SuppressLint("NewApi")
    private fun logPromotion(context: Context, notification: Notification) {
        val manager = context.getSystemService(NotificationManager::class.java)
        val line = "promotable=${notification.hasPromotableCharacteristics()} " +
            "allowed=${manager.canPostPromotedNotifications()}"
        if (line != lastPromotionLog) {
            lastPromotionLog = line
            Log.i(TAG, "Live Update: $line")
        }
    }

    // ------------------------------------------------------------- pictures

    private var coverPath: String? = null
    private var coverSquare: Bitmap? = null
    private var coverTall: Bitmap? = null

    /** The cover's top square (the world), revealed to [Surface.progress]. */
    private fun cover(context: Context, surface: Surface): Bitmap? {
        val square = loadCover(surface.cover)?.first ?: return null
        val fraction = when {
            surface.stage == "done" -> 1f
            surface.progress < 0 -> 0f
            else -> surface.progress / 1000f
        }
        return reveal(square, fraction)
    }

    /** The whole cover (9:16), for the done notification. */
    fun doneCover(path: String?): Bitmap? = loadCover(path)?.second

    @Synchronized
    private fun loadCover(path: String?): Pair<Bitmap, Bitmap>? {
        if (path.isNullOrEmpty()) return null
        if (path == coverPath) {
            val square = coverSquare
            val tall = coverTall
            if (square != null && tall != null) return square to tall
        }
        val decoded = try {
            BitmapFactory.decodeFile(path)
        } catch (e: Exception) {
            null
        } ?: return null
        val w = decoded.width
        val h = decoded.height
        // As the spec's posterSquare: 80 % of the width, from 5 % down.
        val side = (w * 0.8f).toInt().coerceAtMost(h)
        val left = ((w - side) / 2).coerceAtLeast(0)
        val top = (h * 0.05f).toInt().coerceAtMost(h - side)
        val square = Bitmap.createBitmap(decoded, left, top, side, side)
        coverPath = path
        coverSquare = square
        coverTall = decoded
        return square to decoded
    }

    private val grey = ColorMatrixColorFilter(ColorMatrix().apply { setSaturation(0f) })

    /** Grey, dimmed paper below; the painted colour above, to [fraction]. */
    private fun reveal(source: Bitmap, fraction: Float): Bitmap {
        val size = source.width
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val all = Rect(0, 0, size, size)
        canvas.drawBitmap(source, all, all, Paint(Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = grey
            alpha = 150
        })
        val cut = (size * fraction.coerceIn(0f, 1f)).toInt()
        if (cut > 0) {
            val part = Rect(0, 0, size, cut)
            canvas.drawBitmap(source, part, part, Paint(Paint.FILTER_BITMAP_FLAG))
        }
        return out
    }

    private var trackerCache: Triple<Int, Int, Bitmap>? = null

    /** `n2`'s tracker: Huda's slate in a disc of the palette's tone. */
    private fun tracker(context: Context, size: Int, tone: Int): Bitmap {
        trackerCache?.let { if (it.first == size && it.second == tone) return it.third }
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawOval(RectF(0f, 0f, size.toFloat(), size.toFloat()), Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = tone
        })
        ContextCompat.getDrawable(context, R.drawable.ic_notification_video)?.mutate()?.let { glyph ->
            val inset = (size * 0.22f).toInt()
            glyph.setBounds(inset, inset, size - inset, size - inset)
            // Dark on the light tone of night, light on the deep tone of day.
            glyph.setTint(if (ColorUtils.calculateLuminance(tone) > 0.35) 0xFF1B1A17.toInt() else 0xFFF7F3EA.toInt())
            glyph.draw(canvas)
        }
        trackerCache = Triple(size, tone, bitmap)
        return bitmap
    }
}
