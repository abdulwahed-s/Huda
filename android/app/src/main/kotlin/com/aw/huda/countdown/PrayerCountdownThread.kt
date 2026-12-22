package com.aw.huda.countdown

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import kotlin.math.cos
import kotlin.math.sin

/**
 * C2 "String of lights" (owner's pick, 2026-12-11): the day as a thread
 * strung with a soft five-petal rosette for each prayer, evenly spaced so the
 * names under them never collide. Passed prayers glow softly, the prayer the
 * timer is about is lit with a halo, and the light runs along the thread up
 * to now. Drawn as a bitmap for RemoteViews; the rosette is the prayer
 * widget's (five round petals around a heart).
 */
internal object PrayerCountdownThread {
    data class Colors(val gold: Int, val muted: Int)

    /**
     * [count] rosettes; [lit] is the one the timer is about; [now] is where
     * the light has reached, in rosette units (2.4 = 40% of the way from the
     * third rosette to the fourth), or negative before the first.
     */
    fun draw(
        count: Int,
        lit: Int,
        now: Float,
        rtl: Boolean,
        colors: Colors,
        widthPx: Int,
        density: Float,
        compact: Boolean = false,
    ): Bitmap {
        // Compact: the collapsed card, which most phones cap at a few dp of
        // height; a 34 dp bitmap is scaled down there to a third of its width.
        val height = ((if (compact) 18 else 34) * density).toInt()
        val bitmap = Bitmap.createBitmap(widthPx.coerceAtLeast(1), height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val y = height / 2f
        val cell = widthPx / count.coerceAtLeast(1).toFloat()
        // The cells under the thread are equal weights, so rosette i sits over cell i.
        fun at(position: Float): Float {
            val x = cell * (position + 0.5f)
            return if (rtl) widthPx - x else x
        }

        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1.4f * density
        paint.strokeCap = Paint.Cap.ROUND
        paint.color = withAlpha(colors.muted, 0.35f)
        canvas.drawLine(at(0f), y, at(count - 1f), y, paint)
        val reach = now.coerceAtMost(count - 1f)
        if (reach > 0f) {
            paint.color = withAlpha(colors.gold, 0.75f)
            canvas.drawLine(at(0f), y, at(reach), y, paint)
        }
        paint.style = Paint.Style.FILL
        for (i in 0 until count) {
            val x = at(i.toFloat())
            when {
                i == lit -> rosette(canvas, paint, x, y, (if (compact) 7f else 8f) * density, colors.gold, 1f,
                    halo = true, haloReach = if (compact) 1.25f else 2f)
                i < lit -> rosette(canvas, paint, x, y, 5.5f * density, colors.gold, 0.6f)
                else -> rosette(canvas, paint, x, y, 5.5f * density, colors.muted, 0.35f)
            }
        }
        // The light's leading point, between two rosettes.
        if (reach > 0f && reach < lit.toFloat()) {
            paint.shader = null
            paint.color = colors.gold
            canvas.drawCircle(at(reach), y, 2.6f * density, paint)
        }
        return bitmap
    }

    /** One lit rosette, for the start of the line. */
    fun single(colors: Colors, sizePx: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(sizePx.coerceAtLeast(1), sizePx.coerceAtLeast(1), Bitmap.Config.ARGB_8888)
        rosette(Canvas(bitmap), Paint(Paint.ANTI_ALIAS_FLAG), sizePx / 2f, sizePx / 2f, sizePx * 0.46f, colors.gold, 1f)
        return bitmap
    }

    fun rosette(
        canvas: Canvas, paint: Paint, x: Float, y: Float, r: Float, color: Int, alpha: Float,
        halo: Boolean = false, haloReach: Float = 2f,
    ) {
        paint.style = Paint.Style.FILL
        if (halo) {
            val reach = r * haloReach
            paint.shader = RadialGradient(
                x, y, reach,
                intArrayOf(withAlpha(color, 0.45f), withAlpha(color, 0f)), null, Shader.TileMode.CLAMP,
            )
            canvas.drawCircle(x, y, reach, paint)
            paint.shader = null
        }
        paint.color = withAlpha(color, 0.85f * alpha)
        for (i in 0 until 5) {
            val angle = Math.toRadians(-90.0 + i * 72.0)
            canvas.drawCircle(x + (cos(angle) * r * 0.5f).toFloat(), y + (sin(angle) * r * 0.5f).toFloat(), r * 0.42f, paint)
        }
        paint.color = withAlpha(color, (alpha + 0.15f).coerceAtMost(1f))
        canvas.drawCircle(x, y, r * 0.26f, paint)
    }

    fun withAlpha(color: Int, alpha: Float): Int =
        (color and 0x00FFFFFF) or ((alpha.coerceIn(0f, 1f) * ((color ushr 24) and 0xFF)).toInt() shl 24)
}
