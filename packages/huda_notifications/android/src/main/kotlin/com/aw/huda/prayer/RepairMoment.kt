package com.aw.huda.prayer

import kotlin.math.abs

internal data class RepairMoment(val elapsed: Long, val wall: Long, val exact: Boolean) {
    fun covers(next: RepairMoment) = exact == next.exact && next.elapsed - elapsed in 0 until GOOD_FOR_MS &&
        abs((next.wall - next.elapsed) - (wall - elapsed)) < CLOCK_MOVED_MS

    private companion object {
        const val GOOD_FOR_MS = 60_000L
        const val CLOCK_MOVED_MS = 2_000L
    }
}
