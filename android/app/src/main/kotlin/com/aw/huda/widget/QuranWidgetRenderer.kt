package com.aw.huda.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.text.style.ReplacementSpan
import androidx.core.content.res.ResourcesCompat
import com.aw.huda.R
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * The Quran verse widget, gilt strapwork (owner pick, 2026-12-10): the
 * surah's pattern carved as gilt-edged straps fills the widget; the ayah sits
 * in a scalloped 12-lobed medallion opened in it and ends in its rosette; the
 * surah's name sits once, in a cartouche on the crown. Mirrors
 * `HudaWidget.swift` and `quran_widget_preview.dart`, with geometry from
 * `quran_widget_style.dart`. Everything is drawn in dp on a scaled canvas.
 */
internal object QuranWidgetRenderer {
    fun render(
        context: Context,
        widthDp: Float,
        heightDp: Float,
        snapshot: WidgetDataRepository.Snapshot,
        maxRasterScale: Float = Float.MAX_VALUE,
    ): Bitmap {
        val metrics = context.resources.displayMetrics
        val w = widthDp.coerceAtLeast(36f)
        val h = heightDp.coerceAtLeast(36f)
        val scale = min(
            min(metrics.density, maxRasterScale),
            min(metrics.widthPixels / w, metrics.heightPixels / h),
        ).coerceAtLeast(0.5f)
        val bitmap = Bitmap.createBitmap(
            (w * scale).roundToInt().coerceAtLeast(1),
            (h * scale).roundToInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888,
        )
        val canvas = Canvas(bitmap)
        canvas.scale(scale, scale)

        val family = QuranWidgetSize.fromDimensions(w, h)
        val frame = QuranStrapGeometry.frame(w, h, family)
        val colors = snapshot.colors
        val radius = cornerRadiusDp(context)

        canvas.save()
        canvas.clipPath(Path().apply {
            addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW)
        })
        drawField(canvas, w, h, colors)
        drawStrapwork(canvas, w, h, frame, snapshot.pattern, colors)
        drawMedallion(canvas, frame, colors)
        drawText(context, canvas, frame, family, snapshot)
        snapshot.surahName?.let { name ->
            drawCartouche(context, canvas, frame, name, snapshot.appLanguage, colors)
        }
        canvas.restore()
        return bitmap
    }

    /**
     * Pixels per dp at which a drawing for every size the launcher may show
     * fits in about one screen of pixels: Glance's exact mode draws one bitmap
     * per size (eight on a foldable), and Android refuses the widget past 1.5
     * screens ("Can't show content").
     */
    fun rasterScaleFor(context: Context, options: android.os.Bundle): Float {
        val metrics = context.resources.displayMetrics
        val sizes: List<Pair<Float, Float>> = run {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                options.getParcelableArrayList<android.util.SizeF>(
                    android.appwidget.AppWidgetManager.OPTION_APPWIDGET_SIZES,
                )?.filter { it.width > 0f && it.height > 0f }
                    ?.map { it.width to it.height }?.distinct()
                    ?.takeIf { it.isNotEmpty() }?.let { return@run it }
            }
            val minW = options.getInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).toFloat()
            val maxW = options.getInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH).toFloat()
            val minH = options.getInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT).toFloat()
            val maxH = options.getInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).toFloat()
            listOf(minW to maxH, maxW to minH).filter { it.first > 0f && it.second > 0f }
        }
        return rasterScaleWithin(
            sizes,
            metrics.density,
            metrics.widthPixels.toDouble() * metrics.heightPixels * 4.0,
        )
    }

    internal fun rasterScaleWithin(sizes: List<Pair<Float, Float>>, density: Float, budgetBytes: Double): Float {
        val area = sizes.sumOf { (w, h) -> w.toDouble() * h }
        if (area <= 0.0) return density
        return min(density, kotlin.math.sqrt(budgetBytes / (area * 4.0)).toFloat())
    }

    /** The launcher's widget corner (Android 12+), or the classic 26 dp. */
    fun cornerRadiusDp(context: Context): Float {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val res = context.resources
            return res.getDimension(android.R.dimen.system_app_widget_background_radius) /
                res.displayMetrics.density
        }
        return 26f
    }

    private fun drawField(canvas: Canvas, w: Float, h: Float, colors: QuranWidgetColorSet) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, w, h, colors.field, colors.fieldEnd, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, w, h, paint)
    }

    private fun drawStrapwork(
        canvas: Canvas,
        w: Float,
        h: Float,
        frame: QuranStrapFrame,
        pattern: Int,
        colors: QuranWidgetColorSet,
    ) {
        val straps = QuranStrapGeometry.patternPath(pattern, frame, w, h)
        val outer = QuranStrapGeometry.medallion(frame, QuranStrapGeometry.OUTER_SCALE)
        val outside = Path().apply { addRect(0f, 0f, w, h, Path.Direction.CW) }
        outside.op(outer, Path.Op.DIFFERENCE)
        val strap = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.save()
        canvas.clipPath(outside)
        strap.color = colors.strapEdge
        strap.strokeWidth = frame.strap + 1.6f
        canvas.drawPath(straps, strap)
        strap.color = colors.strapFill
        strap.strokeWidth = frame.strap
        canvas.drawPath(straps, strap)
        canvas.restore()
        canvas.drawPath(outer, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1f
            color = colors.strapEdge
        })
    }

    private fun drawMedallion(canvas: Canvas, frame: QuranStrapFrame, colors: QuranWidgetColorSet) {
        val medallion = QuranStrapGeometry.medallion(frame, 1f)
        // An elliptical glow on the medallion's box: centre (.5, .55), r .6.
        val glow = RadialGradient(
            0f, 0f, 1.2f * frame.radiusX,
            colors.medallion, colors.medallionEnd, Shader.TileMode.CLAMP,
        ).apply {
            setLocalMatrix(Matrix().apply {
                setScale(1f, frame.radiusY / frame.radiusX)
                postTranslate(frame.cx, frame.cy + 0.1f * frame.radiusY)
            })
        }
        canvas.drawPath(medallion, Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = glow })
        canvas.drawPath(medallion, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.3f
            color = colors.rim
        })
    }

    private fun drawCartouche(
        context: Context,
        canvas: Canvas,
        frame: QuranStrapFrame,
        name: String,
        language: String,
        colors: QuranWidgetColorSet,
    ) {
        val arabicScript = language in setOf("ar", "ur")
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = colors.name
            if (arabicScript) {
                typeface = ResourcesCompat.getFont(context, R.font.amiri_bold) ?: Typeface.SERIF
                textSize = 12.5f
            } else {
                typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
                textSize = 9.5f
                letterSpacing = 0.17f
            }
        }
        val text = if (arabicScript) name else name.uppercase(java.util.Locale.forLanguageTag(language))
        val textWidth = min(paint.measureText(text), frame.radiusX * 1.4f)
        val pill = RectF(
            frame.cx - (textWidth + 24f) / 2f,
            frame.crownY - (paint.textSize + 10f) / 2f,
            frame.cx + (textWidth + 24f) / 2f,
            frame.crownY + (paint.textSize + 10f) / 2f,
        )
        val ring = RectF(pill).apply { inset(-3.4f, -3.4f) }
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = colors.cartouche }
        val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = colors.strapEdge
        }
        canvas.drawRoundRect(ring, ring.height() / 2, ring.height() / 2, fill)
        stroke.strokeWidth = 0.8f
        canvas.drawRoundRect(ring, ring.height() / 2, ring.height() / 2, stroke)
        stroke.strokeWidth = 1f
        canvas.drawRoundRect(pill, pill.height() / 2, pill.height() / 2, stroke)
        val fm = paint.fontMetrics
        paint.textAlign = Paint.Align.CENTER
        canvas.drawText(text, frame.cx, frame.crownY - (fm.ascent + fm.descent) / 2f, paint)
    }

    // region Text

    private fun drawText(
        context: Context,
        canvas: Canvas,
        frame: QuranStrapFrame,
        family: QuranWidgetSize,
        snapshot: WidgetDataRepository.Snapshot,
    ) {
        val colors = snapshot.colors
        val amiri = ResourcesCompat.getFont(
            context,
            if (snapshot.ayahBold) R.font.amiri_bold else R.font.amiri,
        ) ?: Typeface.SERIF
        val digits = ResourcesCompat.getFont(context, R.font.amiri_bold) ?: amiri
        val sans = Typeface.create(
            Typeface.SANS_SERIF,
            if (snapshot.translationBold) Typeface.BOLD else Typeface.NORMAL,
        )
        val large = family == QuranWidgetSize.LARGE
        val small = family == QuranWidgetSize.SMALL
        val baseAyah = (if (large) 30f else if (small) 20f else 24f) * snapshot.ayahTextSize / 100f
        val baseTranslation =
            (if (large) 13.5f else if (small) 10.5f else 12f) * snapshot.translationTextSize / 100f
        var ayahSize = baseAyah
        var translationSize = baseTranslation
        val ayahMin = if (small) 15f else 17f
        val translationMin = if (small) 9.5f else 10f
        val gap = if (large) 10f else 4f
        var translation = snapshot.translation?.takeIf(String::isNotBlank)
        val width = frame.text.width().toInt().coerceAtLeast(1)

        fun ayahLayout(): StaticLayout {
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = amiri
                textSize = ayahSize
                color = colors.ayah
            }
            val text = SpannableStringBuilder(snapshot.verse.arabic).append(' ')
            val start = text.length
            text.append('￼')
            text.setSpan(
                RosetteSpan(snapshot.verse.ayah, ayahSize * 1.12f, colors.rosette, digits),
                start,
                text.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
            return layout(text, paint, width, ayahSize * 0.12f, rtl = true)
        }

        fun translationLayout(): StaticLayout? = translation?.let {
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = sans
                textSize = translationSize
                color = colors.translation
            }
            layout(it, paint, width, translationSize * 0.2f, rtl = snapshot.translationLanguage == "ur")
        }

        // The ayah is never cut: the translation shrinks first, then the
        // ayah, then the translation drops; past that the ayah keeps
        // shrinking rather than lose a word.
        var ayah = ayahLayout()
        var under = translationLayout()
        fun total() = ayah.height + (under?.let { gap + it.height } ?: 0f)
        repeat(200) {
            if (total() <= frame.text.height()) return@repeat
            when {
                translation != null && translationSize > translationMin ->
                    translationSize = max(translationMin, translationSize - 0.5f)
                ayahSize > ayahMin -> ayahSize = max(ayahMin, ayahSize - 0.5f)
                translation != null -> translation = null
                ayahSize > 11f -> ayahSize -= 0.5f
                else -> return@repeat
            }
            ayah = ayahLayout()
            under = translationLayout()
        }

        // A verse with room to spare grows toward the cartouche (up to
        // AYAH_GROWTH) instead of sitting small in an empty frame; the
        // translation grows less, so the ayah stays the larger voice.
        if (total() < frame.text.height() && ayahSize >= baseAyah && translation == snapshot.translation?.takeIf(String::isNotBlank)) {
            val ayahCap = baseAyah * AYAH_GROWTH
            val translationCap = baseTranslation * TRANSLATION_GROWTH
            while (ayahSize < ayahCap) {
                val prevAyah = ayahSize
                val prevTranslation = translationSize
                ayahSize = min(ayahCap, ayahSize + 0.5f)
                translationSize = min(translationCap, translationSize + 0.25f)
                ayah = ayahLayout()
                under = translationLayout()
                if (total() > frame.text.height() * FILL) {
                    ayahSize = prevAyah
                    translationSize = prevTranslation
                    ayah = ayahLayout()
                    under = translationLayout()
                    break
                }
            }
        }

        // The text box leaves room under the ayah for a translation; alone,
        // the ayah sits on the cartouche's own centre (kept inside the box).
        val centre = if (under == null && total() < frame.text.height()) {
            frame.cy.coerceIn(frame.text.top + total() / 2f, frame.text.bottom - total() / 2f)
        } else {
            frame.text.centerY()
        }
        var y = centre - total() / 2f
        draw(canvas, ayah, frame.text.left, y)
        under?.let {
            y += ayah.height + gap
            draw(canvas, it, frame.text.left, y)
        }
    }

    private const val AYAH_GROWTH = 1.4f
    private const val TRANSLATION_GROWTH = 1.15f
    // Grown text leaves this much of the text box as breathing room.
    private const val FILL = 0.86f

    private fun layout(
        text: CharSequence,
        paint: TextPaint,
        width: Int,
        spacing: Float,
        rtl: Boolean,
    ): StaticLayout = StaticLayout.Builder.obtain(text, 0, text.length, paint, width)
        .setAlignment(Layout.Alignment.ALIGN_CENTER)
        .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
        .setLineSpacing(spacing, 1f)
        .setIncludePad(false)
        .build()

    private fun draw(canvas: Canvas, layout: StaticLayout, x: Float, y: Float) {
        canvas.save()
        canvas.translate(x, y)
        layout.draw(canvas)
        canvas.restore()
    }

    /** Quran's 12-lobed ayah rosette with the number in Arabic-Indic digits. */
    private class RosetteSpan(
        number: Int,
        private val size: Float,
        private val color: Int,
        private val digitsFace: Typeface,
    ) : ReplacementSpan() {
        private val digits = number.toString().map { ch ->
            ch.digitToIntOrNull()?.let { (0x0660 + it).toChar() } ?: ch
        }.joinToString("")

        override fun getSize(
            paint: Paint,
            text: CharSequence?,
            start: Int,
            end: Int,
            fm: Paint.FontMetricsInt?,
        ): Int = ceil(size + 2f).toInt()

        override fun draw(
            canvas: Canvas,
            text: CharSequence?,
            start: Int,
            end: Int,
            x: Float,
            top: Int,
            y: Int,
            bottom: Int,
            paint: Paint,
        ) {
            val fm = paint.fontMetrics
            val c = PointF(x + 1f + size / 2f, y + (fm.ascent + fm.descent) / 2f + size * 0.06f)
            val r = size / 2f - 0.6f
            val inner = r * 0.80f
            val lobe = (r - inner) * 1.25f
            val path = Path()
            for (k in 0 until 12) {
                val a0 = (k - 0.5) * 2 * Math.PI / 12
                val a1 = (k + 0.5) * 2 * Math.PI / 12
                val p0 = PointF(c.x + inner * cos(a0).toFloat(), c.y + inner * sin(a0).toFloat())
                val p1 = PointF(c.x + inner * cos(a1).toFloat(), c.y + inner * sin(a1).toFloat())
                if (k == 0) path.moveTo(p0.x, p0.y) else path.lineTo(p0.x, p0.y)
                // The lobe: an arc of radius `lobe` from p0 to p1, bulging out.
                val chord = hypot(p1.x - p0.x, p1.y - p0.y) / 2f
                val mid = PointF((p0.x + p1.x) / 2f, (p0.y + p1.y) / 2f)
                val back = sqrt(max(0f, lobe * lobe - chord * chord))
                val ox = mid.x - c.x
                val oy = mid.y - c.y
                val len = max(0.0001f, hypot(ox, oy))
                val cx = mid.x - ox / len * back
                val cy = mid.y - oy / len * back
                val s = Math.toDegrees(atan2((p0.y - cy).toDouble(), (p0.x - cx).toDouble())).toFloat()
                var e = Math.toDegrees(atan2((p1.y - cy).toDouble(), (p1.x - cx).toDouble())).toFloat()
                while (e < s) e += 360f
                path.arcTo(RectF(cx - lobe, cy - lobe, cx + lobe, cy + lobe), s, e - s)
            }
            path.close()
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 0.8f
                this.color = this@RosetteSpan.color
            }
            canvas.drawPath(path, stroke)
            stroke.strokeWidth = 0.6f
            stroke.alpha = (android.graphics.Color.alpha(color) * 0.5f).roundToInt()
            canvas.drawCircle(c.x, c.y, inner * 0.8f, stroke)
            val label = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = digitsFace
                textSize = max(7f, size * 0.44f)
                this.color = this@RosetteSpan.color
                textAlign = Paint.Align.CENTER
            }
            val lm = label.fontMetrics
            canvas.drawText(digits, c.x, c.y + size * 0.06f - (lm.ascent + lm.descent) / 2f, label)
        }
    }

    // endregion
}

internal data class QuranStrapFrame(
    val cx: Float,
    val cy: Float,
    val radiusX: Float,
    val radiusY: Float,
    val unit: Float,
    val strap: Float,
    val text: RectF,
) {
    val crownY: Float get() = cy - radiusY
}

/** Geometry shared with `quran_widget_style.dart` and `HudaWidget.swift`. */
internal object QuranStrapGeometry {
    private const val LOBES = 12f
    private const val LOBE_DEPTH = 0.05f
    const val OUTER_SCALE = 1.035f

    fun frame(w: Float, h: Float, family: QuranWidgetSize): QuranStrapFrame {
        val small = family == QuranWidgetSize.SMALL
        val large = family == QuranWidgetSize.LARGE
        val cx = w / 2f
        val cy = h / 2f + if (small) 5f else 6f
        val rx = w * if (small || large) 0.47f else 0.465f
        val ry = h / 2f * if (large) 0.86f else if (small) 0.82f else 0.80f
        val unit = if (small) 15f else 19f
        val inset = max(16f, w / 2f - rx * if (small) 0.80f else 0.76f)
        return QuranStrapFrame(
            cx = cx,
            cy = cy,
            radiusX = rx,
            radiusY = ry,
            unit = unit,
            strap = unit * 0.26f,
            text = RectF(inset, cy - ry * 0.76f + 9f, w - inset, cy + ry * if (large) 0.62f else 0.70f),
        )
    }

    fun medallion(f: QuranStrapFrame, k: Float): Path {
        val path = Path()
        for (i in 0 until 240) {
            val a = i / 240.0 * 2 * Math.PI
            val r = k * (1 + LOBE_DEPTH * (abs(cos(LOBES / 2 * a)) - 1))
            val x = (f.cx + f.radiusX * r * cos(a)).toFloat()
            val y = (f.cy + f.radiusY * r * sin(a)).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        return path
    }

    /**
     * Thirteen patterns by Hankin's polygons-in-contact on Archimedean tilings,
     * in `QuranWidgetPattern`'s order; [QuranPatternCycle] picks one per ayah.
     */
    private data class Pattern(val tiling: String, val contact: Double, val scale: Double)

    private val patterns = listOf(
        Pattern("6.6.6", 60.0, 1.0),
        Pattern("4.6.12", 52.0, 2.2),
        Pattern("3.6.3.6", 60.0, 1.3),
        Pattern("3.12.12", 66.0, 1.9),
        Pattern("3.4.6.4", 58.0, 1.5),
        Pattern("4.4.4.4", 67.5, 1.3),
        Pattern("3.3.3.3.3.3", 70.0, 1.6),
        Pattern("3.3.4.3.4", 50.0, 2.2),
        Pattern("3.3.4.3.4", 72.0, 2.2),
        Pattern("4.6.12", 70.0, 2.2),
        Pattern("3.12.12", 75.0, 1.9),
        Pattern("4.6.12", 45.0, 2.2),
        Pattern("3.4.6.4", 50.0, 2.2),
    )

    private data class P(val x: Double, val y: Double) {
        operator fun plus(o: P) = P(x + o.x, y + o.y)
        operator fun minus(o: P) = P(x - o.x, y - o.y)
        operator fun times(k: Double) = P(x * k, y * k)
        operator fun div(k: Double) = P(x / k, y / k)
        operator fun unaryMinus() = P(-x, -y)
        val length get() = hypot(x, y)
    }

    private val S3 = sqrt(3.0)
    private const val DEG = Math.PI / 180

    fun patternPath(index: Int, frame: QuranStrapFrame, w: Float, h: Float): Path {
        val pattern = patterns[index.coerceIn(0, patterns.size - 1)]
        val origin = P(w / 2.0, h / 2.0)
        val l = frame.unit * pattern.scale
        val halfW = max(origin.x, w - origin.x) + 4
        val halfH = max(origin.y, h - origin.y) + 4
        val th = pattern.contact * DEG
        val path = Path()
        tile(pattern.tiling, l, halfW, halfH) { polygon ->
            for ((a0, b0) in hankin(polygon, th)) {
                val a = a0 + origin
                val b = b0 + origin
                if ((a.x < -4 && b.x < -4) || (a.y < -4 && b.y < -4) ||
                    (a.x > w + 4 && b.x > w + 4) || (a.y > h + 4 && b.y > h + 4)
                ) continue
                path.moveTo(a.x.toFloat(), a.y.toFloat())
                path.lineTo(b.x.toFloat(), b.y.toFloat())
            }
        }
        return path
    }

    private fun regular(c: P, r: Double, n: Int, a0: Double) = (0 until n).map { k ->
        val a = a0 + k * 2 * Math.PI / n
        P(c.x + r * cos(a), c.y + r * sin(a))
    }

    private fun towards(c: P, r: Double, points: List<P>) = points
        .map { p -> c + (p - c) / (p - c).length * r }
        .sortedBy { atan2(it.y - c.y, it.x - c.x) }

    private fun mid(a: P, b: P) = (a + b) / 2.0

    private fun square(l: Double, halfW: Double, halfH: Double, f: (P) -> Unit) {
        val n = ceil(max(halfW, halfH) / l).toInt() + 3
        for (j in -n..n) {
            for (i in -n..n) {
                val p = P(i * l, j * l)
                if (abs(p.x) > halfW + 3 * l || abs(p.y) > halfH + 3 * l) continue
                f(p)
            }
        }
    }

    /**
     * The squares, then the equilateral triangles between them: on each
     * square edge, the outward triangle whose apex is another square's
     * corner. All wound the same way, so every ray turns inward.
     */
    private fun withTriangles(squares: List<List<P>>, s: Double, f: (List<P>) -> Unit) {
        fun key(p: P) = "${Math.round(p.x * 20)},${Math.round(p.y * 20)}"
        val corners = squares.flatMap { q -> q.map(::key) }.toHashSet()
        val seen = HashSet<String>()
        for (q in squares) {
            f(q)
            val c = (q[0] + q[1] + q[2] + q[3]) / 4.0
            for (i in 0 until 4) {
                val a = q[i]
                val b = q[(i + 1) % 4]
                val m = mid(a, b)
                val apex = m + unit(m - c) * (s * S3 / 2)
                if (key(apex) !in corners) continue
                if (!seen.add(key((a + b + apex) / 3.0))) continue
                f(listOf(b, a, apex))
            }
        }
    }

    private fun tile(tiling: String, l: Double, halfW: Double, halfH: Double, f: (List<P>) -> Unit) {
        if (tiling == "4.4.4.4") {
            square(l, halfW, halfH) { p -> f(regular(p, l / sqrt(2.0), 4, 45 * DEG)) }
            return
        }
        if (tiling == "3.3.4.3.4") {
            // Snub square: squares turned ±15° alternately, triangles between.
            val s = l / ((sqrt(6.0) + sqrt(2.0)) / 2)
            val squares = ArrayList<List<P>>()
            square(l, halfW, halfH) { p ->
                squares += regular(p, s / sqrt(2.0), 4, 60 * DEG)
                squares += regular(p + P(l / 2, l / 2), s / sqrt(2.0), 4, 30 * DEG)
            }
            withTriangles(squares, s, f)
            return
        }
        val a1 = P(l, 0.0)
        val a2 = P(l / 2, l * S3 / 2)
        val jn = ceil(halfH / (l * S3 / 2)).toInt() + 2
        val iN = ceil(halfW / l).toInt() + jn + 2
        for (j in -jn..jn) {
            for (i in -iN..iN) {
                val p = a1 * i.toDouble() + a2 * j.toDouble()
                if (abs(p.x) > halfW + 2 * l || abs(p.y) > halfH + 2 * l) continue
                val triangles = listOf(listOf(p, p + a1, p + a2), listOf(p, p + a2, p + a2 - a1))
                fun centroid(t: List<P>) = (t[0] + t[1] + t[2]) / 3.0
                fun edgeMids(t: List<P>) = listOf(mid(t[0], t[1]), mid(t[1], t[2]), mid(t[2], t[0]))
                when (tiling) {
                    "3.3.3.3.3.3" -> for (t in triangles) f(t)
                    "6.6.6" -> f(regular(p, l / S3, 6, 30 * DEG))
                    "3.6.3.6" -> {
                        f(regular(p, l / 2, 6, 0.0))
                        for (t in triangles) f(towards(centroid(t), l / (2 * S3), edgeMids(t)))
                    }
                    "3.12.12" -> {
                        f(regular(p, (l / 2) / cos(15 * DEG), 12, 15 * DEG))
                        val s = l / (2 + S3)
                        for (t in triangles) f(towards(centroid(t), s / S3, edgeMids(t)))
                    }
                    "4.6.12" -> {
                        val s = l / (3 + S3)
                        f(regular(p, s / (2 * sin(15 * DEG)), 12, 15 * DEG))
                        for (q in listOf(a1, a2, a2 - a1)) {
                            f(regular(mid(p, p + q), s / sqrt(2.0), 4, atan2(q.y, q.x) + 45 * DEG))
                        }
                        for (t in triangles) f(regular(centroid(t), s, 6, 0.0))
                    }
                    else -> { // 3.4.6.4
                        val s = l / (1 + S3)
                        f(regular(p, s, 6, 30 * DEG))
                        for (q in listOf(a1, a2, a2 - a1)) {
                            f(regular(mid(p, p + q), s / sqrt(2.0), 4, atan2(q.y, q.x) + 45 * DEG))
                        }
                        for (t in triangles) f(towards(centroid(t), s / S3, t))
                    }
                }
            }
        }
    }

    private fun rotate(v: P, a: Double) = P(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))

    private fun unit(v: P) = v / v.length

    private fun hankin(poly: List<P>, th: Double): List<Pair<P, P>> {
        val n = poly.size
        val out = ArrayList<Pair<P, P>>(n * 2)
        fun edge(i: Int) = poly[(i + 1) % n] - poly[i]
        fun midOf(i: Int) = mid(poly[i], poly[(i + 1) % n])
        for (i in 0 until n) {
            val j = (i + 1) % n
            val m1 = midOf(i)
            val d1 = rotate(unit(edge(i)), th)
            val m2 = midOf(j)
            val d2 = rotate(-unit(edge(j)), -th)
            val den = d1.x * d2.y - d1.y * d2.x
            if (abs(den) < 1e-9) continue
            val w = m2 - m1
            val t = (w.x * d2.y - w.y * d2.x) / den
            val p = m1 + d1 * t
            out += m1 to p
            out += p to m2
        }
        return out
    }
}
