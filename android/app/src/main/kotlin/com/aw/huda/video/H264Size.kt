package com.aw.huda.video

import java.nio.ByteBuffer

/**
 * The picture size an H.264 stream really has, read from its sequence
 * parameter set (`csd-0`). A player shows this size, whatever the encoder's
 * own MediaFormat says.
 */
internal object H264Size {

    /** Width and height after cropping, or null when there is no readable SPS. */
    fun read(csd: ByteBuffer): Pair<Int, Int>? {
        val source = csd.duplicate()
        val bytes = ByteArray(source.remaining()).also { source.get(it) }
        return try {
            sps(bytes)?.let { size(Bits(it)) }
        } catch (_: IndexOutOfBoundsException) {
            null
        }
    }

    /** The SPS payload after its NAL header, without emulation bytes. */
    private fun sps(bytes: ByteArray): ByteArray? {
        var i = 0
        while (i + 3 < bytes.size) {
            val start = bytes[i].toInt() == 0 && bytes[i + 1].toInt() == 0 && bytes[i + 2].toInt() == 1
            if (!start) {
                i++
                continue
            }
            if (bytes[i + 3].toInt() and 0x1F == 7) return payload(bytes, i + 4)
            i += 3
        }
        return null
    }

    private fun payload(bytes: ByteArray, from: Int): ByteArray {
        val out = ArrayList<Byte>(bytes.size - from)
        var zeros = 0
        for (i in from until bytes.size) {
            val value = bytes[i].toInt()
            if (zeros >= 2 && value == 1) break // the next start code
            if (zeros >= 2 && value == 3) {
                zeros = 0
                continue
            }
            zeros = if (value == 0) zeros + 1 else 0
            out.add(bytes[i])
        }
        return out.toByteArray()
    }

    private fun size(b: Bits): Pair<Int, Int> {
        val profile = b.take(8)
        b.take(16) // constraint flags, level
        b.unsigned() // SPS id
        var chroma = 1
        var separatePlanes = false
        if (profile in HIGH_PROFILES) {
            chroma = b.unsigned()
            if (chroma == 3) separatePlanes = b.flag()
            b.unsigned() // luma bit depth
            b.unsigned() // chroma bit depth
            b.flag()
            if (b.flag()) repeat(if (chroma == 3) 12 else 8) { if (b.flag()) skipScalingList(b, if (it < 6) 16 else 64) }
        }
        b.unsigned() // frame number bits
        when (b.unsigned()) { // picture order count type
            0 -> b.unsigned()
            1 -> {
                b.flag()
                b.signed()
                b.signed()
                repeat(b.unsigned()) { b.signed() }
            }
        }
        b.unsigned() // reference frames
        b.flag()
        val columns = b.unsigned() + 1
        val rows = b.unsigned() + 1
        val framesOnly = b.flag()
        if (!framesOnly) b.flag()
        b.flag()
        val fields = if (framesOnly) 1 else 2
        var width = columns * 16
        var height = rows * 16 * fields
        if (b.flag()) {
            val planar = if (separatePlanes) 0 else chroma
            val cropX = if (planar == 1 || planar == 2) 2 else 1
            val cropY = (if (planar == 1) 2 else 1) * fields
            width -= (b.unsigned() + b.unsigned()) * cropX
            height -= (b.unsigned() + b.unsigned()) * cropY
        }
        return width to height
    }

    private fun skipScalingList(b: Bits, count: Int) {
        var last = 8
        var next = 8
        repeat(count) {
            if (next != 0) next = (last + b.signed() + 256) % 256
            if (next != 0) last = next
        }
    }

    private val HIGH_PROFILES = setOf(100, 110, 122, 244, 44, 83, 86, 118, 128, 138, 139, 134, 135)

    private class Bits(private val bytes: ByteArray) {
        private var at = 0

        fun flag(): Boolean {
            val bit = bytes[at / 8].toInt() shr (7 - at % 8) and 1
            at++
            return bit == 1
        }

        fun take(count: Int): Int {
            var value = 0
            repeat(count) { value = value shl 1 or (if (flag()) 1 else 0) }
            return value
        }

        /** Exp-Golomb. */
        fun unsigned(): Int {
            var zeros = 0
            while (!flag()) if (++zeros > 31) throw IndexOutOfBoundsException()
            return (1 shl zeros) - 1 + take(zeros)
        }

        fun signed(): Int {
            val k = unsigned()
            return if (k % 2 == 0) -(k / 2) else (k + 1) / 2
        }
    }
}
