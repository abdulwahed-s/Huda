package com.aw.huda.widget.prayer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.util.DisplayMetrics
import android.util.Log
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.aw.huda.MainActivity
import com.aw.huda.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import com.aw.huda.widget.lockscreen.SamsungLockWidgetRegistry
import com.aw.huda.widget.lockscreen.SamsungPrayerWidgetUpdater
import java.util.Date
import kotlin.math.roundToInt

internal enum class WidgetFamily {
    CIRCULAR, RECTANGULAR, SMALL, MEDIUM, LARGE
}

internal data class PrayerWidgetUpdateResult(
    val revision: Long,
    val widgetCount: Int,
    val successfulUpdates: Int,
    val failedUpdates: Int,
    val rendererPaths: Map<String, Int>,
    val errors: List<String>,
    val alarm: PrayerAlarmScheduleResult? = null,
) {
    fun toPlatformMap(): Map<String, Any> = mapOf(
        "revision" to revision,
        "widgetCount" to widgetCount,
        "successfulUpdates" to successfulUpdates,
        "failedUpdates" to failedUpdates,
        "rendererPath" to rendererPaths,
        "error" to errors.joinToString("; "),
        "alarmScheduled" to (alarm?.scheduled == true),
        "alarmTriggerAt" to (alarm?.triggerAtMillis ?: 0L),
        "alarmPrecision" to (alarm?.precision?.name?.lowercase() ?: "none"),
        "alarmError" to (alarm?.error ?: ""),
    )

    companion object {
        fun fromUpdates(
            revision: Long,
            results: List<SingleWidgetUpdateResult>,
            alarm: PrayerAlarmScheduleResult? = null,
        ) = PrayerWidgetUpdateResult(
            revision, results.size, results.count { it.success }, results.count { !it.success },
            results.groupingBy { it.rendererPath }.eachCount(), results.mapNotNull { it.error }, alarm,
        )
    }
}

internal data class SingleWidgetUpdateResult(
    val widgetId: Int,
    val success: Boolean,
    val rendererPath: String,
    val error: String? = null,
)

internal object PrayerWidgetUpdater {
    private const val TAG = "PrayerWidgetUpdater"

    // RemoteViews accepts at most 16 sizes.
    private const val MAX_EXACT_SIZES = 16

    // A drawing may be up to 4% larger than a size it stands in for.
    internal const val SIZE_GROUP_TOLERANCE = 0.04f

    // Extra room above and below the live countdown, as a share of the widget's height.
    private const val COUNTDOWN_SLACK = 0.06f
    private const val DEEP_LINK = "huda://prayer_times"

    @Synchronized
    fun updateAll(context: Context): PrayerWidgetUpdateResult {
        val manager = AppWidgetManager.getInstance(context)
        val instances = SamsungLockWidgetRegistry.prayers(context)
        val snapshot = PrayerWidgetRepository.readSnapshot(context)
        if (instances.presence.count == 0) {
            Log.d(TAG, "No prayer widgets pinned; skipping update.")
            PrayerWidgetScheduler.cancel(context)
            PrayerWidgetReliabilityManager.stop(context)
            return PrayerWidgetUpdateResult.fromUpdates(snapshot.revision, emptyList())
        }
        val events = PrayerWidgetCalculator.eventTimeline(snapshot, Date())
        val results = instances.home.map { update(context, manager, it, snapshot) }.toMutableList()
        var nativeNow = Date()
        var target = SamsungPrayerWidgetUpdater.currentOrNextPrayer(events, nativeNow, snapshot.iqamahMinutes)
        fun renderNative(): List<SingleWidgetUpdateResult> =
            instances.compact.map { SamsungPrayerWidgetUpdater.update(context, manager, it,
                false, snapshot, target, nativeNow) } +
            instances.expanded.map { SamsungPrayerWidgetUpdater.update(context, manager, it,
                true, snapshot, target, nativeNow) }
        var nativeResults = renderNative()
        // A batch straddling a prayer boundary must not leave an expired target behind.
        if (target != null && (target!!.elapsedUntil ?: target!!.time).time <= System.currentTimeMillis()) {
            nativeNow = Date()
            target = SamsungPrayerWidgetUpdater.currentOrNextPrayer(events, nativeNow, snapshot.iqamahMinutes)
            nativeResults = renderNative()
        }
        results += nativeResults
        PrayerWidgetReliabilityManager.start(context)
        val alarm = PrayerWidgetScheduler.scheduleNext(context, Date(), snapshot,
            instances.presence, events)
        // The garland's bloom and the large widget's line change between prayers.
        PrayerWidgetScheduler.scheduleRedraw(
            context,
            if (instances.home.isNotEmpty()) PrayerGarlandMoment.nextRedraw(snapshot, Date()) else null,
        )
        return PrayerWidgetUpdateResult.fromUpdates(snapshot.revision, results, alarm)
    }

    fun update(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
    ): Boolean = update(
        context,
        manager,
        widgetId,
        PrayerWidgetRepository.readSnapshot(context),
    ).success

    private fun update(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        snapshot: PrayerWidgetSnapshot,
    ): SingleWidgetUpdateResult {
        return try {
            val opts = manager.getAppWidgetOptions(widgetId)

            val (rawWDp, rawHDp) = resolveWidgetSizeDp(context, opts)
            val (wDp, hDp) = normalizeForStableDensity(context, rawWDp, rawHDp)
            val family = classifySize(wDp.toFloat(), hDp.toFloat())
            Log.d(
                TAG, "[$widgetId] size=${wDp}x${hDp}dp(raw ${rawWDp}x${rawHDp}) family=$family " +
                        "minW=${opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)} " +
                        "maxW=${opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)} " +
                        "minH=${opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)} " +
                        "maxH=${opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)} " +
                        "density=${context.resources.displayMetrics.density}"
            )

            val (finalViews, rendererPath) = try {
                fun canvasViews(w: Float, h: Float, maxRasterScale: Float = Float.MAX_VALUE): RemoteViews {
                    val rendered = PrayerWidgetCanvasRenderer.render(
                        context = context,
                        snapshot = snapshot,
                        family = classifySize(w, h),
                        widthDp = w,
                        heightDp = h,
                        includeStaticCountdown = Build.VERSION.SDK_INT < Build.VERSION_CODES.N,
                        maxRasterScale = maxRasterScale,
                    )
                    return buildBitmapViews(context, rendered)
                }
                // Foldables and tablets report several exact sizes, and none is
                // min width × max height, so one guessed drawing was stretched and
                // its live countdown fell outside the view. Draw each reported
                // size (near-equal sizes share one drawing) and let Android show
                // the one that fits.
                val plan = exactSizePlan(context, opts)
                when {
                    plan == null -> canvasViews(wDp.toFloat(), hDp.toFloat()) to "canvas_live"
                    plan.groups.size == 1 -> {
                        val size = plan.groups[0].drawn
                        canvasViews(size.width, size.height, plan.maxRasterScale) to "canvas_live_exact"
                    }
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                        val sized = LinkedHashMap<SizeF, RemoteViews>()
                        plan.groups.forEach { group ->
                            val views = canvasViews(group.drawn.width, group.drawn.height, plan.maxRasterScale)
                            group.sizes.forEach { sized[it] = views }
                        }
                        RemoteViews(sized) to "canvas_live_sizes"
                    }
                    else -> canvasViews(wDp.toFloat(), hDp.toFloat()) to "canvas_live"
                }
            } catch (renderError: Exception) {
                Log.e(TAG, "Garland renderer failed; using the text fallback", renderError)
                buildFallback(context, snapshot) to "text_fallback"
            }

            manager.updateAppWidget(widgetId, finalViews)
            Log.i(TAG, "[$widgetId] updated revision=${snapshot.revision} renderer=$rendererPath")
            SingleWidgetUpdateResult(widgetId, true, rendererPath)
        } catch (e: Exception) {
            Log.e(TAG, "Update failed for $widgetId", e)
            SingleWidgetUpdateResult(
                widgetId = widgetId,
                success = false,
                rendererPath = "failed",
                error = "widget $widgetId: ${e.message ?: e.javaClass.simpleName}",
            )
        }
    }

    private fun resolveWidgetSizeDp(
        context: Context,
        opts: android.os.Bundle,
    ): Pair<Int, Int> {
        val portrait = context.resources.configuration.orientation ==
                android.content.res.Configuration.ORIENTATION_PORTRAIT

        val w = opts.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH,
        )
        val h = opts.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
        )
        if (w > 0 && h > 0) return Pair(w, h)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            @Suppress("DEPRECATION")
            val sizes = opts.getParcelableArrayList<SizeF>(
                AppWidgetManager.OPTION_APPWIDGET_SIZES,
            )
            if (!sizes.isNullOrEmpty()) {
                val best = if (portrait) {
                    sizes.maxByOrNull { it.height }
                } else {
                    sizes.maxByOrNull { it.width }
                } ?: sizes.first()
                return Pair(best.width.toInt(), best.height.toInt())
            }
        }

        return Pair(
            maxOf(
                opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH),
                opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH),
            ),
            maxOf(
                opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT),
                opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT),
            ),
        )
    }

    /**
     * Weight sums that put a box at [left]/[top] of the widget, [width]/[height]
     * wide/tall (all fractions of the widget): the outer layout keeps the
     * right part from [left] on, the inner one the box's share of that; the
     * same again top to bottom.
     */
    internal fun countdownBoxFractions(left: Float, width: Float, top: Float, height: Float): FloatArray {
        fun pair(start: Float, size: Float): Pair<Float, Float> {
            val s = start.coerceIn(0f, 0.98f)
            val z = size.coerceIn(0.01f, 1f - s)
            return 1f / (1f - s) to (1f - s) / z
        }
        val (xOuter, xInner) = pair(left, width)
        val (yOuter, yInner) = pair(top, height)
        return floatArrayOf(xOuter, xInner, yOuter, yInner)
    }

    /** Launcher sizes that share one drawing, drawn at [drawn] (the largest). */
    internal class SizeGroup(val drawn: SizeF, val sizes: List<SizeF>)

    internal class ExactSizePlan(val groups: List<SizeGroup>, val maxRasterScale: Float)

    /**
     * The exact sizes the launcher lays this widget out at (Android 12+), or
     * null when it sends none. Sizes within [SIZE_GROUP_TOLERANCE] of each
     * other share one drawing; when all drawings together would pass about one
     * screen of pixels (the system refuses past 1.5), they're drawn a little
     * less sharp instead of guessing one size.
     */
    private fun exactSizePlan(context: Context, opts: android.os.Bundle): ExactSizePlan? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        @Suppress("DEPRECATION")
        val reported = opts.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            ?.filter { it.width > 0f && it.height > 0f }
            ?.distinct()
            ?.take(MAX_EXACT_SIZES)
        if (reported.isNullOrEmpty()) return null
        val metrics = context.resources.displayMetrics
        val groups = groupSizes(reported) { size ->
            val (w, h) = normalizeForStableDensity(context, size.width.roundToInt(), size.height.roundToInt())
            SizeF(w.toFloat(), h.toFloat())
        }
        return ExactSizePlan(
            groups,
            rasterScaleWithin(
                groups.map { it.drawn },
                metrics.density,
                metrics.widthPixels.toDouble() * metrics.heightPixels * 4.0,
            ),
        )
    }

    /** Groups sizes within [SIZE_GROUP_TOLERANCE] in both directions; each draws at its largest. */
    internal fun groupSizes(reported: List<SizeF>, normalize: (SizeF) -> SizeF = { it }): List<SizeGroup> {
        val groups = mutableListOf<Pair<SizeF, MutableList<SizeF>>>()
        for (size in reported.sortedByDescending { it.width * it.height }) {
            val n = normalize(size)
            val group = groups.firstOrNull { (drawn, _) ->
                n.width <= drawn.width && n.width >= drawn.width * (1f - SIZE_GROUP_TOLERANCE) &&
                        n.height <= drawn.height && n.height >= drawn.height * (1f - SIZE_GROUP_TOLERANCE)
            }
            if (group != null) group.second += size else groups += n to mutableListOf(size)
        }
        return groups.map { (drawn, sizes) -> SizeGroup(drawn, sizes) }
    }

    /** The highest pixels-per-dp at which all [drawn] sizes fit in [budgetBytes]. */
    internal fun rasterScaleWithin(drawn: List<SizeF>, density: Float, budgetBytes: Double): Float {
        val areaDp = drawn.sumOf { it.width.toDouble() * it.height }
        if (areaDp <= 0.0) return density
        val fit = kotlin.math.sqrt(budgetBytes / (areaDp * 4.0)).toFloat()
        return minOf(density, fit)
    }

    private fun normalizeForStableDensity(context: Context, wDp: Int, hDp: Int): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return Pair(wDp, hDp)
        val current = context.resources.displayMetrics.densityDpi
        val stable = DisplayMetrics.DENSITY_DEVICE_STABLE
        if (stable <= 0 || current <= 0 || current == stable) return Pair(wDp, hDp)
        val factor = current.toFloat() / stable
        return Pair((wDp * factor).roundToInt(), (hDp * factor).roundToInt())
    }

    internal fun classifySize(w: Float, h: Float): WidgetFamily {
        return when {
            w <= 0 || h <= 0 -> WidgetFamily.MEDIUM
            w < 120 -> WidgetFamily.CIRCULAR
            h < 150 -> WidgetFamily.RECTANGULAR
            w >= 280 && h >= 340 -> WidgetFamily.LARGE
            w >= 240 -> WidgetFamily.MEDIUM
            else -> WidgetFamily.SMALL
        }
    }

    internal fun prayerIconRes(kind: PrayerKind): Int = when (kind) {
        PrayerKind.FAJR -> R.drawable.ic_prayer_fajr
        PrayerKind.SUNRISE -> R.drawable.ic_prayer_sunrise
        PrayerKind.DHUHR -> R.drawable.ic_prayer_dhuhr
        PrayerKind.ASR -> R.drawable.ic_prayer_asr
        PrayerKind.MAGHRIB -> R.drawable.ic_prayer_maghrib
        PrayerKind.ISHA -> R.drawable.ic_prayer_isha
    }

    internal fun buildBitmapViews(
        context: Context,
        rendered: PrayerWidgetCanvasRenderer.Rendered,
    ): RemoteViews {
        return RemoteViews(
            context.packageName,
            R.layout.prayer_widget_bitmap_container,
        ).also { views ->
            // Both image views are in the layout because a scale type can't be
            // set through RemoteViews; the unused one stays empty and gone.
            val shown = if (rendered.scaleEvenly) R.id.prayer_widget_bitmap_even else R.id.prayer_widget_bitmap
            val hidden = if (rendered.scaleEvenly) R.id.prayer_widget_bitmap else R.id.prayer_widget_bitmap_even
            views.setImageViewBitmap(shown, rendered.bitmap)
            views.setContentDescription(shown, rendered.accessibilityLabel)
            views.setViewVisibility(shown, View.VISIBLE)
            views.setViewVisibility(hidden, View.GONE)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                configureLiveCountdown(
                    context = context,
                    views = views,
                    overlay = rendered.countdownOverlay,
                )
            }
            applyDeepLink(views, context)
        }
    }

    @androidx.annotation.RequiresApi(Build.VERSION_CODES.N)
    private fun configureLiveCountdown(
        context: Context,
        views: RemoteViews,
        overlay: PrayerWidgetCanvasRenderer.CountdownOverlay?,
    ) {
        // Gravity is fixed in XML: Chronometer.setGravity is not a RemoteViews
        // method on Android 10, so selecting a pre-aligned view keeps all actions valid.
        val countdownIds = intArrayOf(
            R.id.prayer_widget_live_countdown,
            R.id.prayer_widget_live_countdown_left,
            R.id.prayer_widget_live_countdown_right,
        )
        countdownIds.forEach { views.setViewVisibility(it, View.GONE) }
        if (overlay == null) {
            return
        }
        val durationMillis = overlay.targetEpochMillis - System.currentTimeMillis()
        if (durationMillis <= 0L) return

        val id = when (overlay.alignment) {
            PrayerWidgetCanvasRenderer.CountdownAlignment.START -> R.id.prayer_widget_live_countdown_left
            PrayerWidgetCanvasRenderer.CountdownAlignment.CENTER -> R.id.prayer_widget_live_countdown
            PrayerWidgetCanvasRenderer.CountdownAlignment.END -> R.id.prayer_widget_live_countdown_right
        }

        val layoutDensity = if (DisplayMetrics.DENSITY_DEVICE_STABLE > 0) {
            DisplayMetrics.DENSITY_DEVICE_STABLE.toFloat() / DisplayMetrics.DENSITY_DEFAULT
        } else {
            context.resources.displayMetrics.density
        }

        // The box is placed by fractions of the widget (nested weight sums),
        // so it stays on its drawn spot when the launcher stretches the
        // bitmap to a size it didn't report. The text is centred in the box,
        // so growing it evenly keeps it in place while a launcher a little
        // shorter than the drawing can't push it out of view.
        val w = overlay.canvasWidthDp.coerceAtLeast(1f)
        val h = overlay.canvasHeightDp.coerceAtLeast(1f)
        val slackDp = minOf(
            h * COUNTDOWN_SLACK,
            overlay.topDp,
            h - overlay.topDp - overlay.heightDp,
        ).coerceAtLeast(0f)
        val box = countdownBoxFractions(
            left = overlay.leftDp / w,
            width = overlay.widthDp / w,
            top = (overlay.topDp - slackDp) / h,
            height = (overlay.heightDp + 2f * slackDp) / h,
        )
        views.setFloat(R.id.prayer_widget_countdown_x, "setWeightSum", box[0])
        views.setFloat(R.id.prayer_widget_countdown_x_inner, "setWeightSum", box[1])
        views.setFloat(R.id.prayer_widget_countdown_y, "setWeightSum", box[2])
        views.setFloat(R.id.prayer_widget_countdown_y_inner, "setWeightSum", box[3])
        views.setTextViewTextSize(
            id,
            TypedValue.COMPLEX_UNIT_PX,
            overlay.textSizeDp * layoutDensity,
        )
        views.setTextColor(id, overlay.color)
        views.setChronometer(
            id,
            SystemClock.elapsedRealtime() + durationMillis,
            overlay.format,
            true,
        )
        views.setChronometerCountDown(id, true)
        views.setViewVisibility(id, View.VISIBLE)
    }

    /**
     * A Chronometer format from a template with `{time}` ("{prayer} in
     * {time}"): the time becomes `%s`, any other `%` is kept literal.
     */
    internal fun liveCountdownFormat(template: String): String =
        template.replace("%", "%%").replace("{time}", "%s")

    /**
     * When the garland can't be drawn: the coming prayer and its time (or
     * "set your location") as plain text on the plate.
     */
    private fun buildFallback(context: Context, snapshot: PrayerWidgetSnapshot): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.prayer_widget_fallback)
        val text = runCatching {
            val format = PrayerGarlandFormat(context, snapshot)
            PrayerGarlandMoment.resolve(snapshot, format, Date())
                ?.let { "${it.targetName}\n${format.time(it.targetDate)}" }
                ?: format.string("setTitle")
        }.getOrDefault("")
        val colors = PrayerGarlandColors.resolve(context, snapshot)
        views.setTextViewText(R.id.prayer_widget_fallback_text, text)
        views.setTextColor(R.id.prayer_widget_fallback_text, colors.ink)
        if (snapshot.backgroundEnabled) {
            views.setInt(R.id.prayer_widget_root, "setBackgroundColor", colors.plate)
        }
        applyDeepLink(views, context)
        return views
    }

    private fun applyDeepLink(views: RemoteViews, context: Context) {
        val pi = buildLaunchIntent(context)
        views.setOnClickPendingIntent(R.id.prayer_widget_root, pi)
    }

    private fun buildLaunchIntent(context: Context): PendingIntent {
        return HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse(DEEP_LINK),
        )
    }
}
