package com.aw.huda.widget.prayer

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.text.TextUtils
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.format.DateUtils
import androidx.core.content.res.ResourcesCompat
import com.aw.huda.R
import java.util.Calendar
import java.util.Date
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The prayer widget's home-screen faces: "the garland" (owner pick,
 * 2026-12-10). "Next prayer" holds the countdown in a wreath of roses that
 * open as the prayer nears; "The day" threads the five prayers on a vine.
 *
 * Everything is drawn into one bitmap except the countdown, which stays a
 * native Chronometer laid over it ([CountdownOverlay]) so it ticks without
 * redraws. Layouts follow the iOS faces (`PrayerWidgetCelestialViews.swift`)
 * in the mockup's points: small 170, medium 364×170, large 364×382, and
 * Android's own 1×1 (100) and 4×1 strip (330×96).
 */
internal object PrayerWidgetCanvasRenderer {
    enum class CountdownAlignment { START, CENTER, END }

    /** Where the live countdown sits, in dp of the widget. */
    data class CountdownOverlay(
        val leftDp: Float,
        val topDp: Float,
        val widthDp: Float,
        val heightDp: Float,
        val canvasWidthDp: Float,
        val canvasHeightDp: Float,
        val textSizeDp: Float,
        val color: Int,
        /** Physical alignment inside the rectangle (START is left). */
        val alignment: CountdownAlignment,
        /** The Chronometer's format, `%s` standing for the time. */
        val format: String,
        /** The moment it counts down to: the prayer, or the iqamah's end. */
        val targetEpochMillis: Long,
    )

    data class Rendered(
        val bitmap: Bitmap,
        val accessibilityLabel: String,
        val countdownOverlay: CountdownOverlay?,
        /** The plate colour, for the container's own background. */
        val plateColor: Int?,
        /**
         * Scale evenly (trimming a few dp at the edges) rather than stretch
         * when a launcher's real size differs from the one drawn (before
         * Android 12): keeps the Next prayer wreath round. The day keeps the
         * stretch, so its countdown stays level with the date on the top row.
         */
        val scaleEvenly: Boolean = false,
    )

    fun render(
        context: Context,
        snapshot: PrayerWidgetSnapshot,
        family: WidgetFamily,
        widthDp: Float,
        heightDp: Float,
        now: Date = Date(),
        includeStaticCountdown: Boolean = true,
        maxRasterScale: Float = Float.MAX_VALUE,
    ): Rendered {
        val safeWidth = widthDp.coerceAtLeast(36f)
        val safeHeight = heightDp.coerceAtLeast(36f)
        val metrics = context.resources.displayMetrics
        val rasterScale = min(
            metrics.density,
            min(metrics.widthPixels / safeWidth, metrics.heightPixels / safeHeight),
        ).coerceAtMost(maxRasterScale).coerceIn(0.5f, 3f)
        val bitmap = Bitmap.createBitmap(
            (safeWidth * rasterScale).roundToInt().coerceAtLeast(1),
            (safeHeight * rasterScale).roundToInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888,
        )
        val colors = PrayerGarlandColors.resolve(context, snapshot)
        val format = PrayerGarlandFormat(context, snapshot)
        val moment = PrayerGarlandMoment.resolve(snapshot, format, now)
        val face = Face(
            context, Canvas(bitmap), safeWidth, safeHeight, rasterScale, family, snapshot,
            colors, format, moment, includeStaticCountdown,
        )
        face.draw()
        val label = moment?.let {
            "${it.targetName}, ${format.time(it.targetDate)}"
        } ?: format.string("setTitle")
        return Rendered(
            bitmap = bitmap,
            accessibilityLabel = label,
            countdownOverlay = face.overlay,
            plateColor = colors.plate.takeIf { snapshot.backgroundEnabled },
            scaleEvenly = snapshot.design == PrayerWidgetDesign.HERO,
        )
    }

    private enum class Align { START, CENTER, END }

    private class Face(
        private val context: Context,
        private val canvas: Canvas,
        private val widthDp: Float,
        private val heightDp: Float,
        private val density: Float,
        private val family: WidgetFamily,
        private val snapshot: PrayerWidgetSnapshot,
        private val c: PrayerGarlandColors,
        private val f: PrayerGarlandFormat,
        private val m: PrayerGarlandMoment?,
        private val includeStaticCountdown: Boolean,
    ) {
        private val width = widthDp * density
        private val height = heightDp * density
        private val design: Pair<Float, Float> = when (family) {
            WidgetFamily.SMALL -> 170f to 170f
            WidgetFamily.LARGE -> 364f to 382f
            WidgetFamily.CIRCULAR -> 100f to 100f
            WidgetFamily.RECTANGULAR -> 330f to 96f
            WidgetFamily.MEDIUM -> 364f to 170f
        }

        /** One design point in pixels; the design box is centred in the widget. */
        private val u = min(width / design.first, height / design.second)
        private val ox = (width - design.first * u) / 2f
        private val oy = (height - design.second * u) / 2f
        private val dw = design.first

        /** The Content size setting, for text. */
        private val ts = snapshot.contentSize.coerceIn(60, 140) / 100f
        private val rtl = f.rtl
        private val draw = PrayerGarlandDraw(canvas, c)
        private val regular: Typeface =
            ResourcesCompat.getFont(context, R.font.amiri) ?: Typeface.SERIF
        private val bold: Typeface = ResourcesCompat.getFont(context, R.font.amiri_bold)
            ?: Typeface.create(Typeface.SERIF, Typeface.BOLD)

        var overlay: CountdownOverlay? = null
            private set

        /** Design x to pixels, mirrored in right-to-left languages. */
        private fun x(value: Float) = ox + (if (rtl) dw - value else value) * u
        private fun y(value: Float) = oy + value * u

        private val cornerRadius = context.resources.getDimension(R.dimen.prayer_widget_outer_corner_radius) /
                context.resources.displayMetrics.density * density

        fun draw() {
            // Everything stays inside the widget's rounded corners.
            canvas.save()
            canvas.clipPath(android.graphics.Path().apply {
                addRoundRect(RectF(0f, 0f, width, height), cornerRadius, cornerRadius, android.graphics.Path.Direction.CW)
            })
            drawFace()
            canvas.restore()
        }

        private fun drawFace() {
            plate()
            val moment = m
            when {
                moment == null -> empty()
                snapshot.design == PrayerWidgetDesign.HERO -> when (family) {
                    WidgetFamily.SMALL -> nextSmall(moment)
                    WidgetFamily.MEDIUM -> nextMedium(moment)
                    WidgetFamily.LARGE -> nextLarge(moment)
                    WidgetFamily.CIRCULAR -> nextTiny(moment)
                    WidgetFamily.RECTANGULAR -> nextStrip(moment)
                }
                else -> when (family) {
                    WidgetFamily.SMALL -> dayColumn(moment, large = false)
                    WidgetFamily.LARGE -> dayColumn(moment, large = true)
                    WidgetFamily.MEDIUM -> dayRow(moment, strip = false)
                    WidgetFamily.RECTANGULAR -> dayRow(moment, strip = true)
                    WidgetFamily.CIRCULAR -> dayTiny(moment)
                }
            }
        }

        // MARK: plate

        private fun plate() {
            if (!snapshot.backgroundEnabled) return
            val light = lightPoint()
            draw.plate(width, height, light?.first, light?.second, m?.progress ?: 0.25f)
            val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = density
                color = c.rim
            }
            val rect = RectF(0f, 0f, width, height)
            rect.inset(density / 2f, density / 2f)
            canvas.drawRoundRect(rect, cornerRadius, cornerRadius, rim)
        }

        /**
         * Where the plate's light comes from, in pixels: the wreath's head,
         * the next prayer's rose on the vine, or the lone rose with no
         * location. Mirrors the faces' geometry below.
         */
        private fun lightPoint(): Pair<Float, Float>? {
            val moment = m ?: return emptyRose().let { (cx, cy, _) -> x(cx) to y(cy) }
            fun head(cx: Float, cy: Float, r: Float): Pair<Float, Float> {
                val a = PrayerGarlandDraw.angle(moment.progress, rtl)
                return x(cx) + r * u * cos(a) to y(cy) + r * u * sin(a)
            }
            if (snapshot.design == PrayerWidgetDesign.HERO) return when (family) {
                WidgetFamily.SMALL -> head(85f, 85f, 60f)
                WidgetFamily.MEDIUM -> head(86f, 85f, 60f)
                WidgetFamily.LARGE -> head(dw / 2f, 162f, 102f)
                WidgetFamily.CIRCULAR -> head(50f, 50f, 36f)
                WidgetFamily.RECTANGULAR -> head(50f, 48f, 31f)
            }
            val i = moment.five.indexOfFirst { (kind, date) -> moment.state(kind, date) == PrayerRoseState.NEXT }
            if (i < 0) return null
            return when (family) {
                WidgetFamily.SMALL -> x(22f) to y(32f + i * 26f + 13f)
                WidgetFamily.LARGE -> x(30f) to y(92f + i * 40f + 20f)
                WidgetFamily.MEDIUM -> x(22f + (i + 0.5f) * (dw - 44f) / 5f) to y(78f)
                WidgetFamily.RECTANGULAR -> x(12f + (i + 0.5f) * (dw - 24f) / 5f) to y(30f)
                WidgetFamily.CIRCULAR -> x(50f) to y(36f)
            }
        }

        // MARK: Next prayer

        /** The name, countdown and line under it, centred on ([cx], [cy]) in design points. */
        /** The saved location needs checking in the app. */
        private val verify = snapshot.needsVerification

        /**
         * "Location to verify" with its hollow rose, in gilt, in place of a
         * line the face already has (owner pick "V1", 2026-12-10). Returns
         * the width it took.
         */
        private fun note(key: String, left: Float, baseline: Float, w: Float, size: Float, align: Align = Align.START): Float {
            val glyph = size * 0.85f * ts
            val gap = 4f
            val words = f.string(key)
            val wordsWidth = min(measure(words, size, false), w - glyph - gap)
            val total = glyph + gap + wordsWidth
            val start = when (align) {
                Align.START -> left
                Align.CENTER -> left + (w - total) / 2f
                Align.END -> left + w - total
            }
            draw.hollowRose(x(start + glyph / 2f), y(baseline - size * ts * 0.32f), glyph / 2f * u, c.gilt, 0.9f * u)
            text(words, start + glyph + gap, baseline, wordsWidth + 1f, size, c.gilt)
            return total
        }

        private fun heart(moment: PrayerGarlandMoment, cx: Float, cy: Float, w: Float, name: Float, count: Float, sub: Float, noteInSub: Boolean = true) {
            val hName = name * 1.25f * ts
            val hCount = count * 1.12f * ts
            val hSub = if (sub > 0f) sub * 1.25f * ts + 3f else 0f
            var top = cy - (hName + hCount + hSub) / 2f
            text(moment.targetName, cx - w / 2f, top + hName * 0.74f, w, name, c.accent, bold = true, align = Align.CENTER)
            top += hName
            countdown(moment, cx - w / 2f, top + hCount * 0.78f, w, count, c.ink, Align.CENTER)
            top += hCount
            if (sub > 0f && verify && noteInSub) {
                note("verifyShort", cx - w / 2f, top + 3f + sub * 1.25f * ts * 0.74f, w, sub * 0.92f, Align.CENTER)
            } else if (sub > 0f) {
                text(moment.sub, cx - w / 2f, top + 3f + sub * 1.25f * ts * 0.74f, w, sub, c.muted, align = Align.CENTER)
            }
        }

        private fun nextSmall(moment: PrayerGarlandMoment) {
            draw.garland(x(85f), y(85f), 60f * u, PrayerGarlandDraw.ROSES_SMALL, moment.progress, rtl, u)
            heart(moment, 85f, 85f, 104f, 12.5f, 30f, 10.5f)
        }

        private fun nextMedium(moment: PrayerGarlandMoment) {
            draw.garland(x(86f), y(85f), 60f * u, PrayerGarlandDraw.ROSES_SMALL, moment.progress, rtl, u)
            heart(moment, 86f, 85f, 104f, 13f, 32f, 0f)
            val rows = moment.nextRows()
            val left = 180f
            val right = dw - 22f
            val rowH = 13f * 1.25f * ts + 6f
            val subH = 11.5f * 1.25f * ts + 6f
            var top = 85f - (rows.size * rowH - 6f + subH) / 2f
            for ((kind, date) in rows) {
                val state = moment.state(kind, date)
                leaderRow(
                    f.prayerName(kind, date), date, left, right, top + 13f * ts * 0.95f, 13f,
                    color(state), state == PrayerRoseState.NEXT,
                )
                top += rowH
            }
            if (verify) {
                note("verifyShort", left, top + 4f + 11.5f * ts * 0.95f, right - left, 11.5f)
            } else {
                text(moment.sub, left, top + 4f + 11.5f * ts * 0.95f, right - left, 11.5f, c.muted)
            }
        }

        private fun nextLarge(moment: PrayerGarlandMoment) {
            val day = f.day(moment.now)
            val cy = 162f
            draw.garland(x(dw / 2f), y(cy), 102f * u, PrayerGarlandDraw.ROSES_LARGE, moment.progress, rtl, u)
            heart(moment, dw / 2f, cy, 170f, 17f, 56f, 13.5f, noteInSub = false)
            eyebrow(listOfNotNull(day["weekday"], day["hijri"]).joinToString(f.separator), 24f, 16f + 10f * ts, dw - 48f, Align.CENTER)
            if (verify) {
                note("verify", 24f, 382f - 16f - 13f * ts * 0.3f, dw - 48f, 13f, Align.CENTER)
                return
            }
            val key = moment.lineKey ?: return
            if (!f.has("line.$key")) return
            val bottom = 382f - 16f
            val sourceBaseline = bottom - 10f * ts * 0.3f
            text(f.string("source.$key"), 24f, sourceBaseline, dw - 48f, 10f, c.muted, align = Align.CENTER)
            paragraph(
                f.string("line.$key"), 24f, sourceBaseline - 10f * ts - 4f, dw - 48f, 13f, c.gilt,
                italic = true, maxLines = 2,
            )
        }

        private fun nextTiny(moment: PrayerGarlandMoment) {
            draw.garland(x(50f), y(50f), 36f * u, PrayerGarlandDraw.ROSES_TINY, moment.progress, rtl, u, roseScale = 1.2f)
            heart(moment, 50f, 50f, 62f, 9.5f, 17f, 0f)
        }

        private fun nextStrip(moment: PrayerGarlandMoment) {
            draw.garland(x(50f), y(48f), 31f * u, PrayerGarlandDraw.ROSES_TINY, moment.progress, rtl, u, roseScale = 1.2f)
            text(moment.targetName, 20f, 48f + 11.5f * ts * 0.35f, 60f, 11.5f, c.accent, bold = true, align = Align.CENTER)
            val start = 104f
            val end = dw - 18f
            val used = countdown(moment, start, 48f + 40f * ts * 0.36f, end - start, 40f, c.ink, Align.START)
            val subStart = start + used + 12f
            if (end - subStart > 30f) {
                if (verify) {
                    note("verifyShort", subStart, 48f + 11f * ts * 0.35f, end - subStart, 10.5f)
                } else {
                    text(moment.sub, subStart, 48f + 12.5f * ts * 0.35f, end - subStart, 12.5f, c.muted)
                }
            }
        }

        // MARK: The day

        private fun dayColumn(moment: PrayerGarlandMoment, large: Boolean) {
            val top = if (large) 92f else 32f
            val rowH = if (large) 40f else 26f
            val fs = if (large) 16f else 12.5f
            val mx = if (large) 30f else 22f
            val five = moment.five
            val slots = five.mapIndexed { i, (kind, date) ->
                Triple(x(mx), y(top + i * rowH + rowH / 2f), moment.state(kind, date))
            }
            val seeds = five.indices.map { i -> mx * 7f + (top + i * rowH + rowH / 2f) * 3f }
            draw.vine(slots, seeds, rowH * (if (large) 0.34f else 0.36f) * u, vertical = true, unit = u)
            five.forEachIndexed { i, (kind, date) ->
                val state = slots[i].third
                val baseline = top + i * rowH + rowH / 2f + fs * ts * 0.36f
                leaderRow(
                    f.prayerName(kind, date), date, mx * 2f - 2f, dw - 16f, baseline, fs,
                    color(state), state == PrayerRoseState.NEXT,
                    countdownFor = if (large && state == PrayerRoseState.NEXT) moment else null,
                )
            }
            val day = f.day(moment.timetableDay)
            if (large) {
                eyebrow(day["weekday"].orEmpty(), 22f, 18f + 10f * ts, dw - 44f, Align.START)
                val dateText = day["date"].orEmpty()
                val used = text(dateText, 22f, 18f + 14f * ts + 22f * ts * 0.95f, dw - 44f, 22f, c.ink)
                day["hijri"]?.let { hijri ->
                    val at = 22f + used + 10f
                    if (dw - 22f - at > 40f) {
                        text(hijri, at, 18f + 14f * ts + 22f * ts * 0.95f, dw - 22f - at, 12.5f, c.muted)
                    }
                }
                if (verify) note("verify", 22f, 74f + 12f * ts * 0.95f, dw - 44f, 12f)
                val night = listOfNotNull(
                    moment.sunrise?.let { Triple(f.prayerName(PrayerKind.SUNRISE, it), it, true) },
                    moment.middleOfNight?.let { Triple(f.string("middleOfNight"), it, false) },
                    moment.lastThird?.let { Triple(f.string("lastThird"), it, false) },
                )
                val lineH = 12f * 1.25f * ts + 2f
                var baseline = 382f - 16f - (night.size - 1) * lineH - 12f * ts * 0.3f
                for ((name, date, italic) in night) {
                    val color = if (italic) c.muted else c.body
                    leaderRow(name, date, 22f, dw - 22f, baseline, 12f, color, false, italic = italic)
                    baseline += lineH
                }
            } else if (verify) {
                note("verifyShort", 15f, 11f + 10.5f * ts, dw - 30f, 10.5f)
            } else {
                eyebrow(
                    listOfNotNull(day["weekday"], day["dateShort"]).joinToString(f.separator),
                    15f, 12f + 10f * ts, dw - 30f, Align.START,
                )
            }
        }

        /** Five roses across on a vine, names and times beneath; medium and the 4×1 strip. */
        private fun dayRow(moment: PrayerGarlandMoment, strip: Boolean) {
            val pad = if (strip) 12f else 22f
            val cy = if (strip) 30f else 78f
            val r = if (strip) 12f else 17f
            val nameSize = if (strip) 11.5f else 13f
            val timeSize = if (strip) 11.5f else 12.5f
            val five = moment.five
            val step = (dw - pad * 2f) / 5f
            val slots = five.mapIndexed { i, (kind, date) ->
                Triple(x(pad + (i + 0.5f) * step), y(cy), moment.state(kind, date))
            }
            val seeds = five.indices.map { i -> (pad + (i + 0.5f) * step) * 7f + cy * 3f }
            draw.vine(slots, seeds, r * u, vertical = false, unit = u)
            five.forEachIndexed { i, (kind, date) ->
                val state = slots[i].third
                val color = color(state)
                val next = state == PrayerRoseState.NEXT
                val left = pad + i * step
                val nameBaseline = cy + r + 5f + nameSize * ts * 0.95f
                text(f.prayerName(kind, date), left, nameBaseline, step, nameSize, color, bold = next, align = Align.CENTER)
                text(
                    f.clockParts(date).first, left, nameBaseline + timeSize * ts * 1.15f, step, timeSize, color,
                    bold = next, align = Align.CENTER,
                )
            }
            if (verify) {
                val size = if (strip) 10f else 11f
                note("verify", 16f, design.second - (if (strip) 4f else 10f) - size * ts * 0.3f, dw - 32f, size, Align.CENTER)
            }
            if (strip) return
            val day = f.day(moment.timetableDay)
            val baseline = 14f + 13f * ts * 0.95f
            val used = eyebrow(day["weekday"].orEmpty(), 22f, baseline, 140f, Align.START)
            val dateUsed = text(day["date"].orEmpty(), 22f + used + 8f, baseline, 150f, 13f, c.ink)
            val start = 22f + used + 8f + dateUsed + 10f
            // After the adhan the count runs to the iqamah, not to the prayer.
            val template = if (moment.elapsed) f.string("iqamahInTime")
            else f.string("prayerInTime", prayer = moment.targetName)
            countdown(moment, start, baseline, dw - 22f - start, 12.5f, c.muted, Align.END, template)
        }

        private fun dayTiny(moment: PrayerGarlandMoment) {
            draw.mark(x(50f), y(36f), 20f * u, PrayerRoseState.NEXT, 50f * 7f + 36f * 3f)
            text(moment.targetName, 4f, 100f - 9f - 12f * ts * 1.2f, 92f, 12f, c.accent, bold = true, align = Align.CENTER)
            text(f.time(moment.targetDate), 4f, 100f - 9f - 12f * ts * 0.2f, 92f, 12f, c.ink, align = Align.CENTER)
        }

        // MARK: No location yet

        /** The lone rose with no location (owner pick "N2"): centre and radius, in design points. */
        private fun emptyRose(): Triple<Float, Float, Float> = when (family) {
            WidgetFamily.SMALL -> Triple(85f, 60f, 24f)
            WidgetFamily.MEDIUM -> Triple(86f, 85f, 34f)
            WidgetFamily.LARGE -> Triple(dw / 2f, 150f, 52f)
            WidgetFamily.CIRCULAR -> Triple(50f, 38f, 18f)
            WidgetFamily.RECTANGULAR -> Triple(50f, 48f, 22f)
        }

        /** One rose, a soft light, and the words; the same for both designs. */
        private fun empty() {
            val (cx, cy, r) = emptyRose()
            draw.rose(x(cx), y(cy), r * u, alpha = 0.85f, bloom = 0.3f, rotation = 8f, glowAlpha = 0.45f)
            val title = f.string("setTitle")
            val body = f.string("setBody")
            when (family) {
                WidgetFamily.CIRCULAR -> text(title, 6f, 100f - 10f - 10f * ts * 0.3f, 88f, 10f, c.ink, bold = true, align = Align.CENTER)
                WidgetFamily.MEDIUM, WidgetFamily.RECTANGULAR -> {
                    val strip = family == WidgetFamily.RECTANGULAR
                    val left = if (strip) 96f else 170f
                    val (ts1, ts2) = if (strip) 17f to 12f else 20f to 13f
                    val w = dw - left - (if (strip) 18f else 22f)
                    val titleH = ts1 * 1.2f * ts
                    val probe = StaticLayout.Builder.obtain(body, 0, body.length, paint(ts2, false), (w * u).toInt().coerceAtLeast(1))
                        .setMaxLines(if (strip) 2 else 3).setIncludePad(false).build()
                    val bodyH = probe.height / u
                    val top = design.second / 2f - (titleH + 4f + bodyH) / 2f
                    text(title, left, top + ts1 * ts * 0.95f, w, ts1, c.ink, bold = true)
                    paragraph(body, left, top + titleH + 4f + bodyH - ts2 * ts * 0.3f, w, ts2, c.muted,
                        maxLines = if (strip) 2 else 3, anchorBottom = true)
                }
                else -> {
                    val large = family == WidgetFamily.LARGE
                    val side = if (large) 40f else 14f
                    val (ts1, ts2) = if (large) 24f to 14f else 15f to 11f
                    val bottom = design.second - (if (large) 46f else 16f)
                    val bodyH = paragraph(body, side, bottom - ts2 * ts * 0.3f, dw - side * 2f, ts2, c.muted, maxLines = 3)
                    text(title, side, bottom - bodyH - 4f - ts1 * ts * 0.25f, dw - side * 2f, ts1, c.ink, bold = true, align = Align.CENTER)
                }
            }
        }

        // MARK: pieces

        private fun color(state: PrayerRoseState) = when (state) {
            PrayerRoseState.NEXT -> c.accent
            PrayerRoseState.PASSED -> c.faint
            PrayerRoseState.FUTURE -> c.body
        }

        /** A date's eyebrow: small capitals in Latin scripts. Returns its width in design points. */
        private fun eyebrow(value: String, left: Float, baseline: Float, w: Float, align: Align): Float =
            text(
                if (f.latin) value.uppercase(java.util.Locale.forLanguageTag(f.language)) else value,
                left, baseline, w, if (f.latin) 10f else 12f, c.gilt, bold = true, align = align,
                tracking = if (f.latin) 0.17f else 0f,
            )

        /** Name · dotted leaders · time (and, on the large day, the countdown before it). */
        private fun leaderRow(
            name: String, date: Date, left: Float, right: Float, baseline: Float, size: Float,
            color: Int, strong: Boolean, italic: Boolean = false,
            countdownFor: PrayerGarlandMoment? = null,
        ) {
            val time = timeRun(date, color)
            val timeWidth = measure(time, size, strong)
            text(time, right - timeWidth, baseline, timeWidth + 1f, size, color, bold = strong)
            var end = right - timeWidth - 6f
            if (countdownFor != null) {
                // The dot is drawn here, not in the Chronometer, so it stays
                // between the countdown and the time in either direction.
                val dotWidth = text("·", end - 8f, baseline, 8f, size, PrayerGarlandDraw.alphaOf(color, 0.4f), align = Align.CENTER)
                end -= max(dotWidth, 8f) + 4f
                val w = countdownWidth(countdownFor, size, "{time}")
                countdown(countdownFor, end - w, baseline, w, size, c.ink, Align.END)
                end -= w + 6f
            }
            val nameWidth = text(name, left, baseline, max(0f, end - left - 8f), size, color, bold = strong, italic = italic)
            val from = left + nameWidth + 6f
            if (end - from > 4f) {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = u
                    this.color = PrayerGarlandDraw.alphaOf(color, 0.35f)
                    pathEffect = DashPathEffect(floatArrayOf(u, 2f * u), 0f)
                }
                val ly = y(baseline - size * ts * 0.08f)
                canvas.drawLine(x(from), ly, x(end), ly, paint)
            }
        }

        /** A time with its day period a little smaller and quieter. */
        private fun timeRun(date: Date, color: Int): CharSequence {
            val (clock, period) = f.clockParts(date)
            period ?: return clock
            val out = SpannableStringBuilder()
            fun small() {
                val start = out.length
                out.append(period)
                out.setSpan(RelativeSizeSpan(0.78f), start, out.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                out.setSpan(
                    ForegroundColorSpan(PrayerGarlandDraw.alphaOf(color, 0.8f)),
                    start, out.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
            }
            if (f.periodFirst) {
                small(); out.append(' ').append(clock)
            } else {
                out.append(clock).append(' '); small()
            }
            return out
        }

        /**
         * The live countdown in a box starting at [left] (design points,
         * logical), [w] wide, on [baseline]. The bitmap only carries it when
         * the launcher can't run a countdown Chronometer. Returns the width
         * it takes now.
         */
        private fun countdown(
            moment: PrayerGarlandMoment, left: Float, baseline: Float, w: Float, size: Float,
            color: Int, align: Align, template: String = "{time}",
        ): Float {
            val remaining = moment.countdownTarget.time - moment.now.time
            val shown = template.replace("{time}", elapsedText(remaining))
            val paint = paint(size, bold = false)
            val natural = chronometerWidth(shown, size)
            // Launchers' text views want a little room past the measured width.
            val room = w * 0.88f
            val fit = if (natural > room && natural > 0f) room / natural else 1f
            val px = size * ts * u * fit
            val used = natural * fit
            if (includeStaticCountdown) {
                text(shown, left, baseline, w, size * fit, color, align = align)
            }
            if (overlay == null && remaining > 0) {
                paint.textSize = px
                val fm = paint.fontMetrics
                val lineHeight = fm.descent - fm.ascent
                val baselinePx = y(baseline)
                val topPx = baselinePx + fm.ascent
                val leftPx = if (rtl) x(left + w) else x(left)
                val alignment = when (align) {
                    Align.CENTER -> CountdownAlignment.CENTER
                    Align.START -> if (rtl) CountdownAlignment.END else CountdownAlignment.START
                    Align.END -> if (rtl) CountdownAlignment.START else CountdownAlignment.END
                }
                // Chronometer lays its line out left to right; words in a
                // right-to-left language are embedded so they read in order.
                val words = rtl && template.any { it.isLetter() }
                val chronometerFormat = (if (words) "\u202B" else "") +
                        PrayerWidgetUpdater.liveCountdownFormat(template) +
                        (if (words) "\u202C" else "")
                overlay = CountdownOverlay(
                    leftDp = leftPx / density,
                    topDp = topPx / density,
                    widthDp = w * u / density,
                    heightDp = lineHeight / density,
                    canvasWidthDp = widthDp,
                    canvasHeightDp = heightDp,
                    textSizeDp = px / density,
                    color = color,
                    alignment = alignment,
                    format = chronometerFormat,
                    targetEpochMillis = moment.countdownTarget.time,
                )
            }
            return used
        }

        private fun countdownWidth(moment: PrayerGarlandMoment, size: Float, template: String): Float {
            val shown = template.replace("{time}", elapsedText(moment.countdownTarget.time - moment.now.time))
            return chronometerWidth(shown, size) + 2f
        }

        /**
         * The countdown's width in design points in the widest face it may
         * get: launchers like One UI draw the Chronometer in their own font,
         * not the layout's Amiri, so it's sized to fit any of them.
         */
        private fun chronometerWidth(value: String, size: Float): Float {
            val paint = paint(size, bold = false)
            return listOf(regular, Typeface.SERIF, Typeface.DEFAULT).maxOf {
                paint.typeface = it
                paint.measureText(value)
            } / u
        }

        /** What the Chronometer shows: "9:22:00", "44:20". */
        private fun elapsedText(millis: Long): String =
            DateUtils.formatElapsedTime(max(0L, ceil(millis / 1000.0).toLong()))

        private fun paint(size: Float, bold: Boolean, italic: Boolean = false, tracking: Float = 0f) =
            TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                typeface = if (bold) this@Face.bold else regular
                textSize = size * ts * u
                letterSpacing = tracking
                textSkewX = if (italic) -0.2f else 0f
            }

        private fun measure(value: CharSequence, size: Float, bold: Boolean): Float {
            val paint = paint(size, bold)
            return StaticLayout.getDesiredWidth(value, paint) / u
        }

        /**
         * One line of text from [left] (logical, design points) on
         * [baseline], [w] wide: shrunk to 70% before it's cut short. Returns
         * the width it took, in design points.
         */
        private fun text(
            value: CharSequence, left: Float, baseline: Float, w: Float, size: Float, color: Int,
            bold: Boolean = false, italic: Boolean = false, align: Align = Align.START,
            tracking: Float = 0f,
        ): Float {
            if (value.isEmpty() || w <= 0f) return 0f
            val paint = paint(size, bold, italic, tracking).apply { this.color = color }
            val box = w * u
            var natural = StaticLayout.getDesiredWidth(value, paint)
            if (natural > box) {
                paint.textSize = max(paint.textSize * 0.7f, paint.textSize * box / natural)
                natural = StaticLayout.getDesiredWidth(value, paint)
            }
            val shown = if (natural > box) TextUtils.ellipsize(value, paint, box, TextUtils.TruncateAt.END) else value
            val lineWidth = min(box, ceil(StaticLayout.getDesiredWidth(shown, paint))).toInt().coerceAtLeast(1)
            val layout = StaticLayout.Builder.obtain(shown, 0, shown.length, paint, lineWidth)
                .setMaxLines(1)
                .setIncludePad(false)
                .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
                .build()
            val logicalStart = when (align) {
                Align.START -> left
                Align.CENTER -> left + (w - lineWidth / u) / 2f
                Align.END -> left + w - lineWidth / u
            }
            val physicalLeft = if (rtl) x(logicalStart + lineWidth / u) else x(logicalStart)
            canvas.save()
            canvas.translate(physicalLeft, y(baseline) - layout.getLineBaseline(0))
            layout.draw(canvas)
            canvas.restore()
            return lineWidth / u
        }

        /**
         * Wrapped text, centred, up to [maxLines], its last line on
         * [baseline] (or, with [anchorBottom], starting at the start edge
         * and ending there). Returns its height in design points.
         */
        private fun paragraph(
            value: String, left: Float, baseline: Float, w: Float, size: Float, color: Int,
            italic: Boolean = false, maxLines: Int, anchorBottom: Boolean = false,
        ): Float {
            val paint = paint(size, bold = false, italic = italic).apply { this.color = color }
            val box = (w * u).toInt().coerceAtLeast(1)
            val layout = StaticLayout.Builder.obtain(value, 0, value.length, paint, box)
                .setMaxLines(maxLines)
                .setEllipsize(TextUtils.TruncateAt.END)
                .setIncludePad(false)
                .setAlignment(if (anchorBottom) Layout.Alignment.ALIGN_NORMAL else Layout.Alignment.ALIGN_CENTER)
                .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
                .build()
            val last = layout.lineCount - 1
            val physicalLeft = if (rtl) x(left + w) else x(left)
            canvas.save()
            canvas.translate(physicalLeft, y(baseline) - layout.getLineBaseline(last))
            layout.draw(canvas)
            canvas.restore()
            return layout.height / u
        }
    }
}

/** What the faces show at one moment. */
internal class PrayerGarlandMoment(
    val now: Date,
    val target: PrayerKind,
    val targetDate: Date,
    val targetName: String,
    /** The prayer, or the iqamah's end while it counts to it. */
    val countdownTarget: Date,
    val elapsed: Boolean,
    /** How far the wait has come, 0 to 1. */
    val progress: Float,
    /** The five prayers of the target's day. */
    val five: List<Pair<PrayerKind, Date>>,
    val sunrise: Date?,
    val middleOfNight: Date?,
    val lastThird: Date?,
    val following: List<Pair<PrayerKind, Date>>,
    val lineKey: String?,
    /** "at 3:05 PM", or "until iqamah". */
    val sub: String,
) {
    /** The day the timetable shows: after Isha, tomorrow's. */
    val timetableDay: Date get() = five.firstOrNull()?.second ?: now

    fun state(kind: PrayerKind, date: Date): PrayerRoseState = when {
        kind == target && kotlin.math.abs(date.time - targetDate.time) < 1_000L -> PrayerRoseState.NEXT
        !date.after(now) -> PrayerRoseState.PASSED
        else -> PrayerRoseState.FUTURE
    }

    /** The coming prayer and the two after it; earlier ones fill in late in the day. */
    fun nextRows(): List<Pair<PrayerKind, Date>> {
        val index = five.indexOfFirst { state(it.first, it.second) == PrayerRoseState.NEXT }
        if (index < 0) return following.take(3)
        val start = max(0, min(index, five.size - 3))
        return five.subList(start, min(five.size, start + 3))
    }

    companion object {
        fun resolve(snapshot: PrayerWidgetSnapshot, format: PrayerGarlandFormat, now: Date): PrayerGarlandMoment? {
            if (!snapshot.hasCoordinates) return null
            val events = PrayerWidgetCalculator.eventTimeline(snapshot, now)
            val moment = PrayerWidgetMomentResolver.resolve(now, events, snapshot.iqamahMinutes) ?: return null
            val event = moment.event
            val elapsed = moment is PrayerWidgetMoment.Elapsed
            val start = if (elapsed) event.time else events.lastOrNull {
                it.kind != PrayerKind.SUNRISE && it.time.before(event.time)
            }?.time ?: Date(event.time.time - 6L * 3_600_000L)
            val end = moment.stateEnd
            val span = (end.time - start.time).toFloat()
            val progress = if (span <= 0f) 1f else ((now.time - start.time) / span).coerceIn(0f, 1f)
            val five = event.day.ordered
            val zone = snapshot.displayTimeZone
            fun day(offset: Int): PrayerWidgetCalculator.DayTimes? = PrayerWidgetCalculator.computeDay(
                snapshot,
                Calendar.getInstance(zone).apply { time = now; add(Calendar.DATE, offset) },
            )
            val today = day(0)
            val nightAnchor = Calendar.getInstance(zone).apply {
                time = now
                val fajr = today?.fajr
                if (fajr != null && now.before(fajr)) add(Calendar.DATE, -1)
            }
            val night = PrayerWidgetCalculator.computeSunnah(snapshot, nightAnchor)
            val lineKey = PrayerWidgetVoice.lineKey(
                now = now,
                today = today,
                yesterdayMaghrib = day(-1)?.maghrib,
                tomorrowFajr = day(1)?.fajr,
                iqamahMinutes = snapshot.iqamahMinutes,
                elapsed = elapsed,
                current = if (elapsed) event.kind to event.time else null,
                upcoming = if (elapsed) null else event.time,
                friday = Calendar.getInstance(zone).apply { time = now }
                    .get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY,
            )
            return PrayerGarlandMoment(
                now = now,
                target = event.kind,
                targetDate = event.time,
                targetName = format.prayerName(event.kind, event.time),
                countdownTarget = end,
                elapsed = elapsed,
                progress = progress,
                five = five,
                sunrise = event.day.sunrise,
                middleOfNight = night?.middleOfNight,
                lastThird = night?.lastThirdOfNight,
                following = events.filter { it.kind != PrayerKind.SUNRISE && !it.time.before(event.time) }
                    .take(3).map { it.kind to it.time },
                lineKey = lineKey,
                sub = if (elapsed) format.string("untilIqamah")
                else format.string("atTime", time = format.time(event.time)),
            )
        }

        /**
         * When the face next changes without a prayer passing: the next
         * step of the garland's bloom (six per wait) or of the large
         * widget's line. Null when nothing is due in the next half day.
         */
        fun nextRedraw(snapshot: PrayerWidgetSnapshot, now: Date): Long? {
            if (!snapshot.hasCoordinates) return null
            val events = PrayerWidgetCalculator.eventTimeline(snapshot, now)
            val moment = PrayerWidgetMomentResolver.resolve(now, events, snapshot.iqamahMinutes) ?: return null
            val event = moment.event
            val start = if (moment is PrayerWidgetMoment.Elapsed) event.time.time else events.lastOrNull {
                it.kind != PrayerKind.SUNRISE && it.time.before(event.time)
            }?.time?.time ?: (event.time.time - 6L * 3_600_000L)
            val end = moment.stateEnd.time
            val steps = if (moment is PrayerWidgetMoment.Elapsed) 2 else 6
            val bloom = (1 until steps).map { start + (end - start) * it / steps }
            val zone = snapshot.displayTimeZone
            fun day(offset: Int) = PrayerWidgetCalculator.computeDay(
                snapshot,
                Calendar.getInstance(zone).apply { time = now; add(Calendar.DATE, offset) },
            )
            val voice = PrayerWidgetVoice.boundaries(day(0), day(-1)?.maghrib, day(1)?.fajr, snapshot.iqamahMinutes)
            val midnight = Calendar.getInstance(zone).apply {
                time = now
                add(Calendar.DATE, 1)
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val horizon = now.time + 13L * 3_600_000L
            return (bloom + voice + midnight)
                .filter { it > now.time + 30_000L && it < end && it < horizon }
                .minOrNull()
        }
    }
}
