package com.aw.huda.widget.prayer

import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import com.google.gson.JsonObject
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

// The prayer widget's garland (owner pick, 2026-12-10): a wreath of soft
// five-petal roses and leaves that opens from buds into bloom as the prayer
// comes nearer. The drawing mirrors `PrayerGarlandDraw` (iOS/macOS) and
// `PrayerGarlandPaint` (Settings › Widgets preview); keep the three in step.

/** The garland's colours, computed by the app from the palette's Lantern tokens. */
internal data class PrayerGarlandColors(
    val plate: Int,
    val plateEnd: Int,
    val rim: Int,
    val ink: Int,
    val body: Int,
    val muted: Int,
    val faint: Int,
    val accent: Int,
    val gilt: Int,
    val glow: Int,
    val glowHi: Int,
    val petalIn: Int,
    val petalOut: Int,
    val leaf: Int,
    /** The painted plate's layers ([PrayerGarlandDraw.plate]); plain for colours stored before it. */
    val plateTop: Int = plate,
    val plateBottom: Int = plateEnd,
    val lantern: Int = Color.TRANSPARENT,
    val roseLight: Int = Color.TRANSPARENT,
    val vignette: Int = Color.TRANSPARENT,
) {
    companion object {
        /** Reads one appearance (`light` or `dark`) of the app's payload. */
        fun parse(json: JsonObject?): PrayerGarlandColors? = runCatching {
            if (json == null) return null
            fun color(key: String): Int? = json.get(key)
                ?.takeIf { it.isJsonPrimitive }?.asString
                ?.let { runCatching { Color.parseColor(it) }.getOrNull() }
            val accent = color("accent") ?: return null
            val petalIn = color("petalIn") ?: return null
            PrayerGarlandColors(
                plate = color("plate") ?: return null,
                plateEnd = color("plateEnd") ?: return null,
                rim = color("rim") ?: return null,
                ink = color("ink") ?: return null,
                body = color("body") ?: return null,
                muted = color("muted") ?: return null,
                faint = color("faint") ?: return null,
                accent = accent,
                gilt = color("gilt") ?: accent,
                glow = color("glow") ?: return null,
                glowHi = color("glowHi") ?: petalIn,
                petalIn = petalIn,
                petalOut = color("petalOut") ?: return null,
                leaf = color("leaf") ?: return null,
            ).let {
                it.copy(
                    plateTop = color("plateTop") ?: it.plate,
                    plateBottom = color("plateBottom") ?: it.plateEnd,
                    lantern = color("lantern") ?: Color.TRANSPARENT,
                    roseLight = color("roseLight") ?: Color.TRANSPARENT,
                    vignette = color("vignette") ?: Color.TRANSPARENT,
                )
            }
        }.getOrNull()

        /** Teal, for before the app's first sync (the values the app computes). */
        private val fallbackLight = PrayerGarlandColors(
            plate = 0xFFECEDEC.toInt(), plateEnd = 0xFFDAE3E1.toInt(), rim = 0x2E806C1E,
            ink = 0xFF0E3936.toInt(), body = 0xFF1A1C1B.toInt(), muted = 0xE6464746.toInt(),
            faint = 0x80464746.toInt(), accent = 0xFF165A56.toInt(), gilt = 0xFF806C1E.toInt(),
            glow = 0xFFE4D495.toInt(), glowHi = 0xFFFAF9F8.toInt(), petalIn = 0xFFE4D495.toInt(),
            petalOut = 0xFF165A56.toInt(), leaf = 0xFF806C1E.toInt(),
            plateTop = 0xFFF4F5F5.toInt(), plateBottom = 0xFFC6D2D0.toInt(), lantern = 0x38E4D495,
            roseLight = 0x33E4D495, vignette = 0x170E3936,
        )
        private val fallbackDark = PrayerGarlandColors(
            plate = 0xFF071D1C.toInt(), plateEnd = 0xFF092625.toInt(), rim = 0x38DECB7C,
            ink = 0xFFF7F3EA.toInt(), body = 0xFFF7F3EA.toInt(), muted = 0xA8F7F3EA.toInt(),
            faint = 0x66F7F3EA, accent = 0xFFDECB7C.toInt(), gilt = 0xFFDECB7C.toInt(),
            glow = 0xFFADB376.toInt(), glowHi = 0xFFC7C99F.toInt(), petalIn = 0xFFC7C99F.toInt(),
            petalOut = 0xFFADB376.toInt(), leaf = 0xFFE2D18D.toInt(),
            plateTop = 0xFF213227.toInt(), plateBottom = 0xFF071C1A.toInt(), lantern = 0x29ADB376,
            roseLight = 0x29ADB376, vignette = 0x42000000,
        )

        /** Follows the app's appearance: its own choice, or the device's. */
        fun resolve(context: Context, snapshot: PrayerWidgetSnapshot): PrayerGarlandColors {
            val dark = isDark(context, snapshot)
            val colors = snapshot.look.colors
                ?.get(if (dark) "dark" else "light")
                ?.takeIf { it.isJsonObject }?.asJsonObject
            return parse(colors) ?: if (dark) fallbackDark else fallbackLight
        }

        fun isDark(context: Context, snapshot: PrayerWidgetSnapshot): Boolean =
            when (snapshot.appearanceMode) {
                "dark" -> true
                "light" -> false
                else -> context.resources.configuration.uiMode and
                        Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
            }
    }
}

internal enum class PrayerRoseState { PASSED, NEXT, FUTURE }

/** The garland's drawing, in canvas pixels. */
internal class PrayerGarlandDraw(
    private val canvas: Canvas,
    private val colors: PrayerGarlandColors,
) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val unit = RectF(-1f, -1f, 1f, 1f)

    /**
     * The plate (owner pick "A + B", 2026-12-10), as Dart's `PrayerPlate`: a
     * deeper 170° fall, a lantern light from above, the next prayer's rose
     * ([lightX], [lightY]; nearness [near]) lighting the plate, and a faint
     * vignette. Fills [width] × [height]; the caller clips the corners.
     */
    fun plate(width: Float, height: Float, lightX: Float?, lightY: Float?, near: Float) {
        val c = colors
        val dx = 0.17365f
        val dy = 0.98481f
        val half = (width * dx + height * dy) / 2f
        val cx = width / 2f
        val cy = height / 2f
        paint.reset(); paint.isAntiAlias = true
        paint.shader = LinearGradient(
            cx - dx * half, cy - dy * half, cx + dx * half, cy + dy * half,
            intArrayOf(c.plateTop, c.plate, c.plateBottom), floatArrayOf(0f, 0.42f, 1f), Shader.TileMode.CLAMP,
        )
        canvas.drawRect(0f, 0f, width, height, paint)
        ellipse(width, height, width * 0.5f, -height * 0.08f, width * 0.9f, height * 0.55f,
            intArrayOf(c.lantern, alphaOf(c.lantern, 0f)), floatArrayOf(0f, 0.75f))
        if (Color.alpha(c.roseLight) > 0) {
            val a = (Color.alpha(c.roseLight) / 255f + 0.13f * near).coerceIn(0f, 1f)
            val opaque = c.roseLight or (0xFF shl 24)
            val r = max(width, height) * 1.05f
            ellipse(width, height, lightX ?: (width * 0.2f), lightY ?: 0f, r, r,
                intArrayOf(alphaOf(opaque, a), alphaOf(opaque, a * 0.45f), alphaOf(opaque, 0f)),
                floatArrayOf(0f, 0.3f, 0.7f))
        }
        ellipse(width, height, width * 0.5f, height * 0.45f, width * 0.75f, height * 0.8f,
            intArrayOf(alphaOf(c.vignette, 0f), c.vignette), floatArrayOf(0.58f, 1f))
        paint.shader = null
    }

    /** A radial gradient stretched to an ellipse of radii [rx] × [ry], over the whole plate. */
    private fun ellipse(
        width: Float, height: Float, cx: Float, cy: Float, rx: Float, ry: Float, stops: IntArray, at: FloatArray,
    ) {
        if (rx <= 0f || ry <= 0f) return
        paint.reset(); paint.isAntiAlias = true
        paint.shader = RadialGradient(0f, 0f, rx, stops, at, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(Matrix().apply { setScale(1f, ry / rx); postTranslate(cx, cy) })
        }
        canvas.drawRect(0f, 0f, width, height, paint)
        paint.shader = null
    }

    /** A hollow five-petal rose of [r] at ([cx], [cy]): the mark for "something to check". */
    fun hollowRose(cx: Float, cy: Float, r: Float, color: Int, stroke: Float) {
        paint.reset(); paint.isAntiAlias = true
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = stroke
        paint.color = color
        val rr = r * 0.92f
        for (i in 0 until 5) {
            val a = Math.toRadians(-90.0 + i * 72.0).toFloat()
            canvas.save()
            canvas.translate(cx + rr * 0.5f * cos(a), cy + rr * 0.5f * sin(a))
            canvas.rotate(Math.toDegrees(a.toDouble()).toFloat())
            canvas.drawOval(-rr * 0.42f, -rr * 0.3f, rr * 0.42f, rr * 0.3f, paint)
            canvas.restore()
        }
        paint.style = Paint.Style.FILL
    }

    /** A soft pool of light. */
    fun glow(cx: Float, cy: Float, r: Float, color: Int, alpha: Float) {
        if (r <= 0f || alpha <= 0f) return
        paint.reset(); paint.isAntiAlias = true
        paint.shader = RadialGradient(
            cx, cy, r,
            intArrayOf(alphaOf(color, alpha), alphaOf(color, alpha * 0.38f), alphaOf(color, 0f)),
            floatArrayOf(0f, 0.45f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, r, paint)
        paint.shader = null
    }

    /** A rose of light: five soft petals; [bloom] opens it from a bud (0) to a flower (1). */
    fun rose(
        cx: Float, cy: Float, r: Float,
        alpha: Float = 0.85f, bloom: Float = 1f, rotation: Float = 0f, glowAlpha: Float = 0f,
    ) {
        if (glowAlpha > 0f) glow(cx, cy, r * 2.6f, colors.glow, glowAlpha)
        val offset = r * (0.26f + 0.28f * bloom)
        val rx = r * (0.28f + 0.20f * bloom)
        val ry = r * (0.20f + 0.15f * bloom)
        val shader = RadialGradient(
            -0.4f, 0f, 1.4f,
            alphaOf(colors.petalIn, alpha), alphaOf(colors.petalOut, alpha * 0.3f),
            Shader.TileMode.CLAMP,
        )
        paint.reset(); paint.isAntiAlias = true
        paint.shader = shader
        for (i in 0 until 5) {
            val deg = rotation - 90f + i * 72f
            val a = Math.toRadians(deg.toDouble())
            canvas.save()
            canvas.translate(cx + offset * cos(a).toFloat(), cy + offset * sin(a).toFloat())
            canvas.rotate(deg)
            canvas.scale(rx, ry)
            canvas.drawOval(unit, paint)
            canvas.restore()
        }
        paint.shader = null
        paint.color = alphaOf(colors.petalIn, min(1f, alpha + 0.1f))
        canvas.drawCircle(cx, cy, r * 0.16f, paint)
    }

    /** A leaf [length] long, turned [degrees] from upright. */
    fun leaf(x: Float, y: Float, length: Float, degrees: Float, alpha: Float) {
        val h = length / 2f
        val b = length * 0.3f
        val path = Path().apply {
            moveTo(0f, -h)
            quadTo(b, 0f, 0f, h)
            quadTo(-b, 0f, 0f, -h)
            close()
        }
        paint.reset(); paint.isAntiAlias = true
        paint.color = alphaOf(colors.leaf, alpha)
        canvas.save()
        canvas.translate(x, y)
        canvas.rotate(degrees)
        canvas.drawPath(path, paint)
        canvas.restore()
    }

    /** The wreath: roses and pairs of leaves round a hairline, open up to [progress]. */
    fun garland(
        cx: Float, cy: Float, radius: Float, roses: Int, progress: Float,
        rtl: Boolean, hairline: Float, roseScale: Float = 1f,
    ) {
        val n = progress.coerceIn(0f, 1f)
        glow(cx, cy, radius * 1.15f, colors.glow, 0.14f + 0.3f * n)
        paint.reset(); paint.isAntiAlias = true
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = hairline * 0.8f
        paint.color = alphaOf(colors.leaf, 0.22f)
        canvas.drawCircle(cx, cy, radius, paint)
        val dir = if (rtl) -1f else 1f
        for (i in 0 until roses) {
            val fraction = i.toFloat() / roses
            val on = fraction <= n
            val deg = -90f + dir * (fraction + 0.5f / roses) * 360f
            val rad = Math.toRadians(deg.toDouble())
            for (side in floatArrayOf(-1f, 1f)) {
                val rr = radius + side * radius * 0.05f
                leaf(
                    cx + rr * cos(rad).toFloat(), cy + rr * sin(rad).toFloat(),
                    radius * 0.13f, deg + side * 35f, if (on) 0.5f else 0.2f,
                )
            }
        }
        for (i in 0 until roses) {
            val fraction = i.toFloat() / roses
            val on = fraction <= n
            val a = angle(fraction, rtl)
            rose(
                cx + radius * cos(a), cy + radius * sin(a),
                radius * (if (i % 2 == 0) BIG_ROSE else SMALL_ROSE) * roseScale,
                alpha = if (on) 0.9f else 0.28f, bloom = if (on) 1f else 0.4f, rotation = i * 23f,
            )
        }
        val head = angle(n, rtl)
        rose(
            cx + radius * cos(head), cy + radius * sin(head), radius * HEAD_ROSE * roseScale,
            alpha = 1f, bloom = 1f, rotation = 11f, glowAlpha = 0.7f,
        )
    }

    /** A prayer's rose on the vine. */
    fun mark(cx: Float, cy: Float, r: Float, state: PrayerRoseState, rotationSeed: Float) {
        val rotation = rotationSeed % 72f
        when (state) {
            PrayerRoseState.NEXT -> rose(cx, cy, r * 1.15f, alpha = 1f, rotation = rotation, glowAlpha = 0.6f)
            PrayerRoseState.PASSED -> rose(cx, cy, r * 0.95f, alpha = 0.5f, rotation = rotation)
            PrayerRoseState.FUTURE -> rose(cx, cy, r * 0.95f, alpha = 0.32f, bloom = 0.42f, rotation = rotation)
        }
    }

    /**
     * "The day": a soft stem through the roses with a pair of leaves between
     * each, across ([vertical] false) or down. [unit] is one design point in
     * pixels, for the nudges and the stroke; seeds keep each rose's turn the
     * same as on iOS.
     */
    fun vine(
        slots: List<Triple<Float, Float, PrayerRoseState>>,
        seeds: List<Float>,
        r: Float,
        vertical: Boolean,
        unit: Float,
    ) {
        if (slots.size < 2) {
            slots.forEachIndexed { i, s -> mark(s.first, s.second, r, s.third, seeds[i]) }
            return
        }
        val first = slots.first()
        val last = slots.last()
        val forward = if (vertical) 1f else if (last.first > first.first) 1f else -1f
        val path = Path()
        if (vertical) path.moveTo(first.first, first.second - r * 2) else path.moveTo(first.first - forward * r * 2, first.second)
        path.lineTo(first.first, first.second)
        for (i in 1 until slots.size) {
            val p0 = slots[i - 1]
            val p1 = slots[i]
            val mx = (p0.first + p1.first) / 2f
            val my = (p0.second + p1.second) / 2f
            val sign = if (i % 2 == 1) 1f else -1f
            val qx = if (vertical) mx + sign * r * 0.9f else mx
            val qy = if (vertical) my else my + sign * r * 0.9f
            path.quadTo(qx, qy, p1.first, p1.second)
            val ax = (mx + qx) / 2f
            val ay = (my + qy) / 2f
            val degrees = if (vertical) (if (sign > 0) 50f else -50f) else (if (sign > 0) 140f else 40f)
            val lit = if (p0.third == PrayerRoseState.PASSED) 0.45f else 0.25f
            val nx = if (vertical) sign * 2 * unit else 0f
            val ny = if (vertical) 0f else sign * 2 * unit
            leaf(ax + nx, ay + ny, r * 1.1f, degrees, lit)
            leaf(ax - nx, ay - ny, r * 0.8f, degrees + 70f, lit * 0.8f)
        }
        if (vertical) path.lineTo(last.first, last.second + r * 2) else path.lineTo(last.first + forward * r * 2, last.second)
        paint.reset(); paint.isAntiAlias = true
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = unit
        paint.color = alphaOf(colors.leaf, 0.35f)
        canvas.drawPath(path, paint)
        slots.forEachIndexed { i, s -> mark(s.first, s.second, r, s.third, seeds[i]) }
    }

    companion object {
        const val ROSES_SMALL = 18
        const val ROSES_LARGE = 28
        const val ROSES_TINY = 12
        const val BIG_ROSE = 0.11f
        const val SMALL_ROSE = 0.075f
        const val HEAD_ROSE = 0.16f

        /** Radians of [fraction] round the wreath: from the top, clockwise (anticlockwise in RTL). */
        fun angle(fraction: Float, rtl: Boolean): Float =
            Math.toRadians((-90.0 + (if (rtl) -1 else 1) * fraction * 360.0)).toFloat()

        fun alphaOf(color: Int, alpha: Float): Int {
            val a = (Color.alpha(color) * alpha.coerceIn(0f, 1f)).roundToInt()
            return (color and 0x00FFFFFF) or (a shl 24)
        }
    }
}
