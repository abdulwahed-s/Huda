package com.aw.huda.video

internal object AudioSamples {
    const val RATE = 44_100
    const val AAC_PACKET = 1024

    const val FALLBACK_DELAY = 2048
    const val MAX_DELAY = AAC_PACKET * 8

    fun validDelay(frames: Int) = frames in 0..MAX_DELAY

    fun measuredDelay(impulseFrame: Int, peakFrame: Int, peak: Int): Int? =
        (peakFrame - impulseFrame).takeIf { peak >= 512 && validDelay(it) }

    fun primingPackets(delay: Int) = (delay + AAC_PACKET - 1) / AAC_PACKET
    fun leadingSilence(delay: Int) = primingPackets(delay) * AAC_PACKET - delay

    fun frameTimeUs(frames: Long) = frames * 1_000_000L / RATE
    fun packetTimeUs(packet: Long, delay: Int) =
        frameTimeUs((packet - primingPackets(delay)) * AAC_PACKET)

    fun trim(value: Int, rate: Int) = value.coerceIn(0, rate)

    fun available(buffered: Int, padding: Int) = (buffered - padding).coerceAtLeast(0)
}
