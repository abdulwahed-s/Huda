package com.aw.huda.prayer

import android.content.Context
import android.graphics.*
import android.graphics.drawable.Drawable
import android.view.View
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

internal fun withAlpha(color: Int, alpha: Float) =
    (color and 0x00FFFFFF) or ((alpha.coerceIn(0f, 1f) * 255).toInt() shl 24)

/**
 * Lantern light (owner's pick "A", 2026-12-11): a pierced lantern seen from
 * below throws a ring of five-petal roses of light on the ceiling, one for
 * each prayer, the sounding prayer's rose brightest, with a heart rose in the
 * middle and fifteen pin-holes of light around. Light on a ceiling, not a
 * garland: soft pools and petals, no outlines.
 */
internal class LanternLightView(context: Context, private val colors: AdhanAlarmLook.Colors) : View(context) {
    /** 0 Fajr … 4 Isha; -1 lights none brighter. */
    var current = -1
        set(value) { field = value; invalidate() }
    var rtl = false
    var centerX = 0f
    var centerY = 0f
    var radius = 0f
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val oval = RectF()

    init { importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO }

    fun place(x: Float, y: Float, r: Float) { centerX = x; centerY = y; radius = r; invalidate() }

    private fun pool(canvas: Canvas, x: Float, y: Float, r: Float, color: Int, a: Float) {
        if (r <= 0f) return
        paint.shader = RadialGradient(x, y, r, intArrayOf(withAlpha(color, a), withAlpha(color, a * .35f), withAlpha(color, 0f)),
            floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP)
        canvas.drawCircle(x, y, r, paint)
        paint.shader = null
    }

    /** Five soft petals of light around a bright heart. */
    private fun rose(canvas: Canvas, x: Float, y: Float, r: Float, a: Float, bloom: Float, rotation: Float) {
        val d = r * (.26f + .28f * bloom)
        val rx = r * (.28f + .2f * bloom)
        val ry = r * (.2f + .15f * bloom)
        for (i in 0 until 5) {
            val angle = rotation - 90f + i * 72f
            val rad = Math.toRadians(angle.toDouble())
            val px = x + d * cos(rad).toFloat()
            val py = y + d * sin(rad).toFloat()
            canvas.save()
            canvas.translate(px, py)
            canvas.rotate(angle)
            // Brightest toward the heart, as light through a petal-shaped piercing.
            paint.shader = RadialGradient(-.4f * rx, 0f, 1.4f * rx, withAlpha(colors.glowHi, a), withAlpha(colors.glow, a * .3f),
                Shader.TileMode.CLAMP)
            oval.set(-rx, -ry, rx, ry)
            canvas.drawOval(oval, paint)
            canvas.restore()
        }
        paint.shader = null
        paint.color = withAlpha(colors.glowHi, min(1f, a + .1f))
        canvas.drawCircle(x, y, r * .16f, paint)
    }

    override fun onDraw(canvas: Canvas) {
        val r = radius
        if (r <= 0f) return
        val cx = centerX
        val cy = centerY
        paint.style = Paint.Style.FILL
        pool(canvas, cx, cy, r * 2.3f, colors.glow, .30f)
        pool(canvas, cx, cy, r * .9f, colors.glowHi, .35f)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = resources.displayMetrics.density
        paint.color = withAlpha(colors.gilt, .18f)
        canvas.drawCircle(cx, cy, r * 1.02f, paint)
        paint.style = Paint.Style.FILL
        // Fajr at the top, then the day's prayers clockwise (anticlockwise right to left).
        for (i in 0 until 5) {
            val rad = Math.toRadians((-90.0 + (if (rtl) -1 else 1) * i * 72.0))
            val x = cx + r * cos(rad).toFloat()
            val y = cy + r * sin(rad).toFloat()
            val on = i == current
            if (on) pool(canvas, x, y, r * .7f, colors.glowHi, .45f)
            rose(canvas, x, y, r * (if (on) .36f else .26f), if (on) 1f else .45f, if (on) 1f else .7f, i * 72f)
        }
        paint.color = withAlpha(colors.glowHi, .35f)
        for (i in 0 until 15) {
            val rad = Math.toRadians(-90.0 + i * 24 + 12)
            canvas.drawCircle(cx + r * 1.5f * cos(rad).toFloat(), cy + r * 1.5f * sin(rad).toFloat(), r * .035f, paint)
        }
        rose(canvas, cx, cy, r * .42f, .95f, 1f, 36f)
    }
}

/** A gilt rule that fills from the start edge as the adhan plays, led by a small diamond. */
internal class GiltRuleView(context: Context, private val colors: AdhanAlarmLook.Colors) : View(context) {
    var fraction = 0f
        set(value) { if (field != value) { field = value.coerceIn(0f, 1f); invalidate() } }
    var rtl = false
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val diamond = Path()

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        setLayerType(LAYER_TYPE_SOFTWARE, null) // for the gilt's soft glow
    }

    override fun onDraw(canvas: Canvas) {
        val dp = resources.displayMetrics.density
        val inset = 5 * dp
        val w = width - inset * 2
        val y = height / 2f
        paint.clearShadowLayer()
        paint.color = withAlpha(colors.ink, .16f)
        canvas.drawRect(inset, y - dp / 2, inset + w, y + dp / 2, paint)
        val end = if (rtl) inset + w - w * fraction else inset + w * fraction
        paint.color = colors.gilt
        paint.setShadowLayer(4 * dp, 0f, 0f, withAlpha(colors.gilt, .6f))
        if (fraction > 0f) canvas.drawRoundRect(if (rtl) end else inset, y - dp, if (rtl) inset + w else end, y + dp, dp, dp, paint)
        val s = 4 * dp
        diamond.reset()
        diamond.moveTo(end, y - s); diamond.lineTo(end + s, y); diamond.lineTo(end, y + s); diamond.lineTo(end - s, y); diamond.close()
        canvas.drawPath(diamond, paint)
    }
}

/**
 * The design system's engraving on a lit control: a six-circle rosette and
 * two rings, cut by the control's trailing-bottom corner.
 */
internal class EngravingDrawable(private val color: Int, private val strokeWidth: Float, private val rtl: Boolean) : Drawable() {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    override fun draw(canvas: Canvas) {
        val b = bounds
        val cx = if (rtl) b.left.toFloat() else b.right.toFloat()
        val cy = b.bottom.toFloat()
        val r = b.height() * .62f
        paint.color = color
        paint.strokeWidth = strokeWidth
        canvas.save()
        canvas.clipRect(b)
        canvas.drawCircle(cx, cy, r * 1.18f, paint)
        canvas.drawCircle(cx, cy, r * 1.36f, paint)
        for (i in 0 until 6) {
            val rad = Math.toRadians(i * 60.0)
            canvas.drawCircle(cx + r * .5f * cos(rad).toFloat(), cy + r * .5f * sin(rad).toFloat(), r * .5f, paint)
        }
        canvas.restore()
    }
    override fun setAlpha(alpha: Int) { paint.alpha = alpha }
    override fun setColorFilter(colorFilter: ColorFilter?) { paint.colorFilter = colorFilter }
    @Deprecated("Deprecated in Java")
    override fun getOpacity() = PixelFormat.TRANSLUCENT
}
