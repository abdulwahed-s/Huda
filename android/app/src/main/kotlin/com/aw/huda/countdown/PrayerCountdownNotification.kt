package com.aw.huda.countdown

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import com.aw.huda.R
import com.aw.huda.widget.WidgetThemeColors
import com.aw.huda.widget.prayer.PrayerTimeFormatter
import com.aw.huda.widget.prayer.PrayerWidgetCalculator.PrayerEvent
import com.aw.huda.widget.prayer.PrayerWidgetLocalization
import com.aw.huda.widget.prayer.PrayerWidgetSnapshot
import java.util.Date
import java.util.Calendar
import com.aw.huda.widget.prayer.PrayerKind
import com.aw.huda.widget.prayer.PrayerGarlandFormat
import com.aw.huda.widget.prayer.PrayerGarlandColors
import com.aw.huda.miqaat.MiqaatLockLook

/** Builds the countdown in the user's style. Nothing here schedules or posts. */
internal object PrayerCountdownNotification {
    const val CHANNEL_ID = "huda_prayer_countdown_v1"

    // flutter_foreground_task's channel from releases before the native countdown.
    private const val LEGACY_CHANNEL_ID = "prayer_countdown_visible"
    const val NOTIFICATION_ID = 410_000_010

    // Routed by NotificationTaps.routeForPayload, like a prayer notification.
    private const val TAP_EXTRA = "hudaReminderPayload"
    private const val TAP_PAYLOAD = """{"type":"prayer_time"}"""

    private val cellIds = listOf(
        Triple(R.id.countdown_cell_0, R.id.countdown_cell_0_name, R.id.countdown_cell_0_time) to R.id.countdown_cell_0_bg,
        Triple(R.id.countdown_cell_1, R.id.countdown_cell_1_name, R.id.countdown_cell_1_time) to R.id.countdown_cell_1_bg,
        Triple(R.id.countdown_cell_2, R.id.countdown_cell_2_name, R.id.countdown_cell_2_time) to R.id.countdown_cell_2_bg,
        Triple(R.id.countdown_cell_3, R.id.countdown_cell_3_name, R.id.countdown_cell_3_time) to R.id.countdown_cell_3_bg,
        Triple(R.id.countdown_cell_4, R.id.countdown_cell_4_name, R.id.countdown_cell_4_time) to R.id.countdown_cell_4_bg,
        Triple(R.id.countdown_cell_5, R.id.countdown_cell_5_name, R.id.countdown_cell_5_time) to R.id.countdown_cell_5_bg,
    )

    fun ensureChannel(context: Context, language: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        // Creating it again only renames it after a language change.
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                PrayerCountdownStrings.string("channel", language),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = PrayerCountdownStrings.string("channel_description", language)
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            },
        )
        manager.deleteNotificationChannel(LEGACY_CHANNEL_ID)
    }

    fun supportsLiveUpdate(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA &&
                Build.VERSION.SDK_INT_FULL >= Build.VERSION_CODES_FULL.BAKLAVA_1

    /**
     * Android's own template ticks the timer only in the header (and the
     * Android 16 status-bar chip). Unless the user asked for that, Huda draws
     * one worded timer in the body instead.
     */
    fun usesSystemTemplate(settings: PrayerCountdownSettings): Boolean =
        settings.liveUpdate && settings.style != PrayerCountdownStyle.TIMETABLE &&
                supportsLiveUpdate()

    // setRequestPromotedOngoing (36.1) only runs when supportsLiveUpdate() is true.
    @SuppressLint("NewApi")
    fun build(
        context: Context,
        snapshot: PrayerWidgetSnapshot,
        settings: PrayerCountdownSettings,
        content: PrayerCountdownContent,
        now: Date,
    ): Notification {
        val language = settings.language
        val format = format(context, snapshot, language)
        val colors = colors(context, snapshot)
        val accent = colors.gold
        val prayer = name(content.focus.kind, content.focus.time, snapshot, language)
        val time = format?.time(content.focus.time) ?: clock(context, snapshot, content.focus.time, language)
        val tap = tapIntent(context)

        @Suppress("DEPRECATION")
        val builder = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        })
            .setSmallIcon(R.drawable.ic_stat_name)
            .setColor(accent)
            // Says whether the timer counts down or up, wherever it is drawn.
            .setContentTitle(
                PrayerCountdownStrings.phrase(
                    if (content.elapsed) "started_at_format" else "at_format",
                    language, prayer, time,
                ),
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setLocalOnly(true)
            .setCategory(Notification.CATEGORY_STATUS)
            .setVisibility(
                if (settings.lockScreen) Notification.VISIBILITY_PUBLIC
                else Notification.VISIBILITY_SECRET,
            )
            .setContentIntent(tap)
            .setDeleteIntent(PrayerCountdownReceiver.dismissedIntent(context))

        if (usesSystemTemplate(settings)) {
            builder.setShowWhen(true)
                .setWhen(content.focus.time.time)
                .setUsesChronometer(true)
                .setChronometerCountDown(!content.elapsed)
                .setRequestPromotedOngoing(true)
            if (settings.style == PrayerCountdownStyle.PROGRESS) {
                applyProgressStyle(context, builder, content, now, colors)
            }
            return builder.build()
        }

        builder.setShowWhen(false)
            .setStyle(Notification.DecoratedCustomViewStyle())
        when (settings.style) {
            PrayerCountdownStyle.MINIMAL -> builder.setCustomContentView(
                line(context, R.layout.prayer_countdown_line, content, now, language, prayer, time, colors),
            )

            // Collapsed: a compact thread that fits the card's capped height at
            // full width; expanded: the full one.
            PrayerCountdownStyle.PROGRESS -> builder
                .setCustomContentView(
                    line(context, R.layout.prayer_countdown_progress, content, now, language, prayer, time, colors)
                        .also { bindThread(context, it, content, now, language, colors, compact = true) },
                )
                .setCustomBigContentView(
                    line(context, R.layout.prayer_countdown_progress, content, now, language, prayer, time, colors)
                        .also { bindThread(context, it, content, now, language, colors) },
                )

            PrayerCountdownStyle.TIMETABLE -> builder
                .setCustomContentView(
                    line(context, R.layout.prayer_countdown_line, content, now, language, prayer, time, colors),
                )
                .setCustomBigContentView(
                    line(context, R.layout.prayer_countdown_timetable, content, now, language, prayer, time, colors)
                        .also {
                            bindThread(context, it, content, now, language, colors)
                            bindTable(context, it, snapshot, content, now, language, format, colors)
                        },
                )
                .addAction(
                    Notification.Action.Builder(
                        null as Icon?,
                        PrayerCountdownStrings.string("prayer_times", language),
                        tap,
                    ).build(),
                )
        }
        return builder.build()
    }

    /**
     * Android 16's Live Update (system-drawn, C2): the whole day as the bar,
     * a point at each prayer (gold once passed), the bar in the palette's
     * gold, and a small rosette as the tracker.
     */
    private fun applyProgressStyle(
        context: Context,
        builder: Notification.Builder,
        content: PrayerCountdownContent,
        now: Date,
        colors: PrayerCountdownThread.Colors,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA) return
        val max = PrayerCountdownContent.PROGRESS_MAX
        val first = content.rows.firstOrNull()?.time?.time ?: return
        val span = (content.rows.last().time.time - first).coerceAtLeast(1L)
        fun position(at: Long) = ((at - first) * max / span).toInt().coerceIn(0, max)
        val tracker = PrayerCountdownThread.single(colors, (20 * context.resources.displayMetrics.density).toInt())
        builder.setStyle(
            Notification.ProgressStyle()
                .setStyledByProgress(true)
                .setProgressSegments(
                    listOf(Notification.ProgressStyle.Segment(max).setColor(colors.gold)),
                )
                .setProgressPoints(
                    content.rows.map {
                        Notification.ProgressStyle.Point(position(it.time.time).coerceIn(1, max - 1))
                            .setColor(colors.gold)
                    },
                )
                .setProgressTrackerIcon(Icon.createWithBitmap(tracker))
                .setProgress(position(now.time)),
        )
    }

    /** One ticking timer in words: "Asr in 1:23:45" or "Asr started 9:24 ago". */
    private fun line(
        context: Context,
        layout: Int,
        content: PrayerCountdownContent,
        now: Date,
        language: String,
        prayer: String,
        time: String,
        colors: PrayerCountdownThread.Colors,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val format = PrayerCountdownStrings.phrase(
            if (content.elapsed) "started_ago_format" else "in_format",
            language, prayer,
        )
        // Chronometer bases are on the elapsed-realtime clock.
        val base = SystemClock.elapsedRealtime() + (content.focus.time.time - now.time)
        val rtl = PrayerWidgetLocalization.isRTL(language)
        // The layout's right-aligned twin, not setGravity: that needs Android 12.
        val timer = if (rtl) R.id.countdown_timer_rtl else R.id.countdown_timer
        views.setChronometer(timer, base, format, true)
        views.setChronometerCountDown(timer, !content.elapsed)
        // C2: one lit rosette before the words (right-most in Arabic and Urdu).
        val rosette = if (rtl) R.id.countdown_rosette_end else R.id.countdown_rosette_start
        views.setImageViewBitmap(
            rosette,
            PrayerCountdownThread.single(colors, (22 * context.resources.displayMetrics.density).toInt()),
        )
        views.setViewVisibility(rosette, View.VISIBLE)
        if (rtl) {
            views.setViewVisibility(R.id.countdown_timer, View.GONE)
            views.setViewVisibility(R.id.countdown_timer_rtl, View.VISIBLE)
            views.setTextViewText(R.id.countdown_time_left, time)
            views.setViewVisibility(R.id.countdown_time_left, View.VISIBLE)
            views.setViewVisibility(R.id.countdown_time_right, View.GONE)
        } else {
            views.setTextViewText(R.id.countdown_time_right, time)
        }
        return views
    }

    /** The day's string of rosettes, lit up to now (C2). */
    private fun bindThread(
        context: Context,
        views: RemoteViews,
        content: PrayerCountdownContent,
        now: Date,
        language: String,
        colors: PrayerCountdownThread.Colors,
        compact: Boolean = false,
    ) {
        val rows = content.rows
        val lit = rows.indexOfFirst { it.highlighted }.takeIf { it >= 0 } ?: return
        // Elapsed: the light stands at the prayer just called. Otherwise it is
        // on its way from the previous rosette to the next.
        val reach = if (content.elapsed) lit.toFloat()
        else lit - 1 + content.progress(now) / PrayerCountdownContent.PROGRESS_MAX.toFloat()
        val metrics = context.resources.displayMetrics
        // About the card's width; the ImageView scales it to fit exactly.
        val width = (minOf(metrics.widthPixels, (560 * metrics.density).toInt()) - 64 * metrics.density).toInt()
        views.setImageViewBitmap(
            R.id.countdown_thread,
            PrayerCountdownThread.draw(
                rows.size, lit, reach, PrayerWidgetLocalization.isRTL(language), colors, width, metrics.density,
                compact,
            ),
        )
    }

    private fun bindTable(
        context: Context,
        views: RemoteViews,
        snapshot: PrayerWidgetSnapshot,
        content: PrayerCountdownContent,
        now: Date,
        language: String,
        format: PrayerGarlandFormat?,
        colors: PrayerCountdownThread.Colors,
    ) {
        val is24Hour = DateFormat.is24HourFormat(context)
        val rtl = PrayerWidgetLocalization.isRTL(language)
        val lit = content.rows.indexOfFirst { it.highlighted }
        val rows = if (rtl) content.rows.reversed() else content.rows
        cellIds.forEachIndexed { index, (ids, _) ->
            val (cell, nameId, timeId) = ids
            val row = rows.getOrNull(index)
            if (row == null) {
                views.setViewVisibility(cell, View.GONE)
                return@forEachIndexed
            }
            views.setTextViewText(nameId, name(row.kind, row.time, snapshot, language))
            views.setTextViewText(
                timeId,
                format?.clockParts(row.time)?.first
                    ?: if (is24Hour) PrayerTimeFormatter.format(row.time, false, snapshot.displayTimeZone)
                    else PrayerTimeFormatter.format12(row.time, false, snapshot.displayTimeZone),
            )
            val order = content.rows.indexOf(row)
            // The prayer the timer is about in gold; the ones already passed muted.
            val color = when {
                row.highlighted -> colors.gold
                order < lit -> colors.muted
                else -> null
            }
            if (color != null) {
                views.setTextColor(nameId, color)
                views.setTextColor(timeId, color)
            }
        }
    }

    private fun clock(context: Context, snapshot: PrayerWidgetSnapshot, at: Date, language: String) =
        PrayerTimeFormatter.formatForDevice(
            context, at, useArabicNumerals = false, languageCode = language,
            timeZone = snapshot.displayTimeZone,
        )

    /** The prayer's name that day: Jumuʿah for a Friday Dhuhr in the prayer location's zone. */
    private fun name(kind: PrayerKind, at: Date, snapshot: PrayerWidgetSnapshot, language: String): String {
        val friday = Calendar.getInstance(snapshot.displayTimeZone).apply { time = at }
            .get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY
        return if (kind == PrayerKind.DHUHR && friday) PrayerGarlandFormat.jumuah(language)
        else PrayerWidgetLocalization.prayerName(kind, language)
    }

    /**
     * The palette's gold for the phone's shade: the gilt on a dark one, the
     * ornament gold on a light one (sent by the app with its native look),
     * and a muted ink for prayers already passed.
     */
    private fun colors(context: Context, snapshot: PrayerWidgetSnapshot): PrayerCountdownThread.Colors {
        val night = context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
        // The app's palette (the widgets may wear their own theme), for the
        // phone's shade, not the app's own appearance setting.
        val widget = PrayerGarlandColors.parse(
            snapshot.look.colors?.get(if (night) "dark" else "light")?.takeIf { it.isJsonObject }?.asJsonObject,
        )
        val gold = MiqaatLockLook.stored(context).gold(night) ?: widget?.gilt
            ?: WidgetThemeColors.getThemeColors(snapshot.themeName, night).accent
        return PrayerCountdownThread.Colors(
            gold = gold,
            muted = if (night) 0x8CFFFFFF.toInt() else 0x8A000000.toInt(),
        )
    }

    /** The app's words (Numerals, 12/24 h, AM/PM) when they're in the countdown's language. */
    private fun format(context: Context, snapshot: PrayerWidgetSnapshot, language: String): PrayerGarlandFormat? =
        runCatching { PrayerGarlandFormat(context, snapshot) }.getOrNull()?.takeIf { it.language == language }

    private fun tapIntent(context: Context): PendingIntent? {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return null
        intent.action = "com.aw.huda.countdown.OPEN"
        intent.data = Uri.parse("huda-countdown://open")
        intent.putExtra(TAP_EXTRA, TAP_PAYLOAD)
        return PendingIntent.getActivity(
            context, NOTIFICATION_ID, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    internal fun receiverIntent(context: Context, action: String): Intent =
        Intent(action).setComponent(ComponentName(context, PrayerCountdownReceiver::class.java))
}
