package com.aw.huda.video

import java.nio.Buffer
import java.nio.ByteBuffer

internal class Nv12Writer(private val width: Int, private val height: Int) {

    class Plane(val buffer: ByteBuffer, val rowStride: Int, val pixelStride: Int)

    val frameBytes = width * height * 3 / 2

    private val pairs = ByteArray(width)
    private val one = ByteArray(width / 2)

    fun write(frame: ByteBuffer, y: Plane, u: Plane, v: Plane) {
        val from = frame.duplicate()
        val start = from.position()
        for (row in 0 until height) copy(from, start + row * width, y, row)
        val chroma = start + width * height
        val order = order(u, v)
        for (row in 0 until height / 2) {
            val at = chroma + row * width
            if (order == UV && row < height / 2 - 1) {
                from.window(at)
                u.buffer.at(row * u.rowStride)
                u.buffer.put(from)
                continue
            }
            from.window(at)
            from.get(pairs)
            if (order == VU && row < height / 2 - 1) {
                for (i in 0 until width step 2) {
                    val first = pairs[i]
                    pairs[i] = pairs[i + 1]
                    pairs[i + 1] = first
                }
                v.buffer.at(row * v.rowStride)
                v.buffer.put(pairs)
                continue
            }
            spread(0, u, row)
            spread(1, v, row)
        }
    }

    private fun ByteBuffer.at(index: Int) {
        (this as Buffer).position(index)
    }

    private fun ByteBuffer.window(start: Int) {
        (this as Buffer).limit(start + width)
        (this as Buffer).position(start)
    }

    private fun copy(from: ByteBuffer, at: Int, to: Plane, row: Int) {
        from.window(at)
        if (to.pixelStride == 1) {
            to.buffer.at(row * to.rowStride)
            to.buffer.put(from)
            return
        }
        for (x in 0 until width) to.buffer.put(row * to.rowStride + x * to.pixelStride, from.get(at + x))
    }

    private fun spread(first: Int, to: Plane, row: Int) {
        val start = row * to.rowStride
        if (to.pixelStride == 1) {
            for (i in one.indices) one[i] = pairs[2 * i + first]
            to.buffer.at(start)
            to.buffer.put(one)
            return
        }
        for (i in one.indices) to.buffer.put(start + i * to.pixelStride, pairs[2 * i + first])
    }

    private fun order(u: Plane, v: Plane): Int {
        if (u.pixelStride != 2 || v.pixelStride != 2 || u.rowStride != v.rowStride || height < 4) return APART
        fun follows(a: ByteBuffer, b: ByteBuffer): Boolean {
            for (probe in byteArrayOf(0x55, 0x2A)) {
                a.put(1, probe)
                if (b.get(0) != probe) return false
            }
            return true
        }
        return if (follows(u.buffer, v.buffer)) UV else if (follows(v.buffer, u.buffer)) VU else APART
    }

    private companion object {
        const val APART = 0
        const val UV = 1
        const val VU = 2
    }
}
