package com.aw.huda.miqaat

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
 * Light behind the door (owner's pick "M2", 2026-12-11): Miqaat Lock's carved
 * double door (`MiqaatDoorPainter` in Flutter) standing ajar by the share of
 * the goal already spent in Huda, with Huda's light pouring through the gap
 * and across the floor. The lintel's lozenges are today's windows, the done
 * ones filled.
 */
internal class MiqaatDoorView(context: Context, private val colors: MiqaatLockLook.Colors) : View(context) {
    /** 1 shut … 0 wide open. */
    var closed = 1f
        set(value) { field = value.coerceIn(0f, 1f); invalidate() }
    /** Share of the goal done (0–1): how much light comes through. */
    var progress = 0f
    var windows = 1
    var done = 0
    var rtl = false
    private var doorX = 0f
    private var doorY = 0f
    private var doorW = 0f
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()

    init { importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO }

    fun place(x: Float, y: Float, width: Float) { doorX = x; doorY = y; doorW = width; invalidate() }
    val doorHeight get() = doorW / .78f

    override fun onDraw(canvas: Canvas) {
        val w = doorW
        if (w <= 0f) return
        val x0 = doorX
        val y0 = doorY
        val h = w / .78f
        val s = 1.5f * resources.displayMetrics.density
        val open = 1f - closed
        // The lamp-lit room behind, and the light that falls on the floor.
        paint.style = Paint.Style.FILL
        val poolR = w * 1.2f
        paint.shader = RadialGradient(x0 + w / 2, y0 + h * .55f, poolR,
            intArrayOf(withAlpha(colors.glow, .1f + .25f * progress), withAlpha(colors.glow, (.1f + .25f * progress) * .35f), withAlpha(colors.glow, 0f)),
            floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP)
        canvas.drawCircle(x0 + w / 2, y0 + h * .55f, poolR, paint)
        val floor = 90 * resources.displayMetrics.density * (w / (230 * resources.displayMetrics.density)).coerceAtLeast(.6f)
        paint.shader = LinearGradient(0f, y0 + h, 0f, y0 + h + floor,
            withAlpha(colors.glowHi, .75f * open + .12f), withAlpha(colors.glowHi, 0f), Shader.TileMode.CLAMP)
        path.reset()
        path.moveTo(x0 + w * .3f, y0 + h); path.lineTo(x0 + w * .7f, y0 + h)
        path.lineTo(x0 + w * 1.1f, y0 + h + floor); path.lineTo(x0 - w * .1f, y0 + h + floor); path.close()
        canvas.drawPath(path, paint)

        val lintel = h * .17f
        val jamb = w * .07f
        val l = x0 + jamb; val t = y0 + lintel; val r = x0 + w - jamb; val b = y0 + h - s
        paint.shader = LinearGradient(0f, b, 0f, t, withAlpha(colors.glowHi, min(1f, .25f + 1.6f * open)),
            withAlpha(colors.glowHi, 0f), Shader.TileMode.CLAMP)
        canvas.drawRect(l, t, r, b, paint)
        paint.shader = null

        val pen = colors.gilt
        val faint = withAlpha(colors.gilt, .45f)
        stroke(pen, s)
        canvas.drawRect(x0, y0, x0 + w, y0 + h, paint)
        canvas.drawRect(x0, y0, x0 + w, y0 + lintel, paint)
        stroke(faint, s * .7f)
        canvas.drawLine(l, t, l, y0 + h, paint)
        canvas.drawLine(r, t, r, y0 + h, paint)

        // Today's windows as lozenges in the lintel; the done ones filled, from the start edge.
        val n = windows.coerceIn(1, 5)
        val cell = (w - jamb * 2) / n
        val ry = lintel * .28f
        val rx = min(cell * .32f, ry * 1.4f)
        for (i in 0 until n) {
            val cx = x0 + jamb + cell * (i + .5f)
            val cy = y0 + lintel / 2
            val index = if (rtl) n - 1 - i else i
            lozenge(cx, cy, rx, ry)
            if (index < done) { fill(pen); canvas.drawPath(path, paint) }
            stroke(pen, s); canvas.drawPath(path, paint)
        }

        // The two leaves, swung open by the share done.
        val half = (r - l) / 2
        val leafW = half * (.16f + .84f * closed)
        val skew = open * (b - t) * .06f
        for (start in listOf(true, false)) {
            val hinge = if (start) l else r
            val edge = if (start) hinge + leafW else hinge - leafW
            path.reset()
            path.moveTo(hinge, t); path.lineTo(edge, t + skew); path.lineTo(edge, b - skew); path.lineTo(hinge, b); path.close()
            fill(colors.wood); canvas.drawPath(path, paint)
            stroke(pen, s); canvas.drawPath(path, paint)
            if (leafW < 6 * resources.displayMetrics.density) continue
            val rows = floatArrayOf(0f, .26f, .74f, 1f)
            fun at(xx: Float, tt: Float): PointF {
                val ty = t + skew * xx; val by = b - skew * xx
                return PointF(hinge + (edge - hinge) * xx, ty + (by - ty) * tt)
            }
            for (row in 0 until 3) {
                val ta = rows[row] + .05f; val tb = rows[row + 1] - .05f
                val p = listOf(at(.16f, ta), at(.84f, ta), at(.84f, tb), at(.16f, tb))
                path.reset(); path.moveTo(p[0].x, p[0].y); p.drop(1).forEach { path.lineTo(it.x, it.y) }; path.close()
                stroke(faint, s * .7f); canvas.drawPath(path, paint)
                val c = at(.5f, (ta + tb) / 2)
                val rx2 = leafW * .16f
                val ry2 = min(rx2 * 1.5f, (tb - ta) * (b - t) * .3f)
                lozenge(c.x, c.y, rx2, ry2); canvas.drawPath(path, paint)
            }
        }
    }

    private fun lozenge(cx: Float, cy: Float, rx: Float, ry: Float) {
        path.reset(); path.moveTo(cx, cy - ry); path.lineTo(cx + rx, cy); path.lineTo(cx, cy + ry); path.lineTo(cx - rx, cy); path.close()
    }
    private fun stroke(color: Int, width: Float) { paint.shader = null; paint.style = Paint.Style.STROKE; paint.strokeWidth = width; paint.color = color }
    private fun fill(color: Int) { paint.shader = null; paint.style = Paint.Style.FILL; paint.color = color }
}

/** The design system's engraving on a lit control, cut by its trailing-bottom corner. */
internal class MiqaatEngravingDrawable(private val color: Int, private val strokeWidth: Float, private val rtl: Boolean) : Drawable() {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    override fun draw(canvas: Canvas) {
        val b = bounds
        val cx = if (rtl) b.left.toFloat() else b.right.toFloat()
        val cy = b.bottom.toFloat()
        val r = b.height() * .62f
        paint.color = color; paint.strokeWidth = strokeWidth
        canvas.save(); canvas.clipRect(b)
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
