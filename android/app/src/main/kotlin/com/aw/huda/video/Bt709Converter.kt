package com.aw.huda.video

import android.media.Image
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.IntBuffer

/**
 * RGBA8888 → YUV 4:2:0, BT.709 matrix, limited ("TV") range, written into a
 * MediaCodec input [Image] of any layout (I420, NV12, NV21, padded strides).
 * The encoder is told the same (COLOR_STANDARD_BT709 + COLOR_RANGE_LIMITED),
 * so a player decoding with the tagged matrix gets the frame's own RGB back.
 *
 * Fixed point, 16-bit fractions:
 *   Y  = 16  + ( 0.1826 R + 0.6142 G + 0.0620 B)
 *   Cb = 128 + (-0.1006 R - 0.3386 G + 0.4392 B)
 *   Cr = 128 + ( 0.4392 R - 0.3989 G - 0.0403 B)
 * Chroma is taken from the 2×2 average (co-sited centre, as H.264 assumes
 * for 4:2:0 left/centre siting closely enough for painted art).
 */
internal class Bt709Converter(private val width: Int, private val height: Int) {

    private val rowA = IntArray(width)
    private val rowB = IntArray(width)
    private val yRowA = ByteArray(width)
    private val yRowB = ByteArray(width)
    private val uRow = ByteArray(width / 2)
    private val vRow = ByteArray(width / 2)

    fun convert(rgba: ByteBuffer, image: Image) {
        val planes = image.planes
        val yPlane = planes[0]
        val uPlane = planes[1]
        val vPlane = planes[2]
        val yBuf = yPlane.buffer
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer
        val yStride = yPlane.rowStride
        val yPixel = yPlane.pixelStride
        val uStride = uPlane.rowStride
        val uPixel = uPlane.pixelStride
        val vStride = vPlane.rowStride
        val vPixel = vPlane.pixelStride

        val ints: IntBuffer = rgba.duplicate().order(ByteOrder.LITTLE_ENDIAN).asIntBuffer()
        val half = width / 2
        var row = 0
        while (row < height) {
            ints.get(rowA, 0, width)
            ints.get(rowB, 0, width)
            var x = 0
            var c = 0
            while (x < width) {
                val p0 = rowA[x]
                val p1 = rowA[x + 1]
                val p2 = rowB[x]
                val p3 = rowB[x + 1]
                val r0 = p0 and 0xFF; val g0 = (p0 ushr 8) and 0xFF; val b0 = (p0 ushr 16) and 0xFF
                val r1 = p1 and 0xFF; val g1 = (p1 ushr 8) and 0xFF; val b1 = (p1 ushr 16) and 0xFF
                val r2 = p2 and 0xFF; val g2 = (p2 ushr 8) and 0xFF; val b2 = (p2 ushr 16) and 0xFF
                val r3 = p3 and 0xFF; val g3 = (p3 ushr 8) and 0xFF; val b3 = (p3 ushr 16) and 0xFF
                yRowA[x] = luma(r0, g0, b0)
                yRowA[x + 1] = luma(r1, g1, b1)
                yRowB[x] = luma(r2, g2, b2)
                yRowB[x + 1] = luma(r3, g3, b3)
                val r = r0 + r1 + r2 + r3
                val g = g0 + g1 + g2 + g3
                val b = b0 + b1 + b2 + b3
                // Sums of four: 18-bit shift = 16-bit fraction + divide by 4.
                uRow[c] = clamp(((-6596 * r - 22189 * g + 28785 * b + (1 shl 17)) shr 18) + 128)
                vRow[c] = clamp(((28785 * r - 26145 * g - 2640 * b + (1 shl 17)) shr 18) + 128)
                x += 2
                c++
            }
            putRow(yBuf, row * yStride, yPixel, yRowA, width)
            putRow(yBuf, (row + 1) * yStride, yPixel, yRowB, width)
            val chromaRow = row / 2
            putRow(uBuf, chromaRow * uStride, uPixel, uRow, half)
            putRow(vBuf, chromaRow * vStride, vPixel, vRow, half)
            row += 2
        }
    }

    private fun luma(r: Int, g: Int, b: Int): Byte =
        (((11966 * r + 40254 * g + 4064 * b + 32768) shr 16) + 16).toByte()

    private fun clamp(v: Int): Byte = (if (v < 16) 16 else if (v > 240) 240 else v).toByte()

    private fun putRow(buf: ByteBuffer, offset: Int, pixelStride: Int, src: ByteArray, count: Int) {
        if (pixelStride == 1) {
            buf.position(offset)
            buf.put(src, 0, count)
        } else {
            var i = 0
            var at = offset
            while (i < count) {
                buf.put(at, src[i])
                at += pixelStride
                i++
            }
        }
    }
}
