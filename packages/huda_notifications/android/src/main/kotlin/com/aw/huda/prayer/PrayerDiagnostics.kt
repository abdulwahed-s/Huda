package com.aw.huda.prayer

object PrayerDiagnostics {
    @Volatile
    var sink: ((tag: String, error: Throwable?, extra: Map<String, Any?>) -> Unit)? = null

    @JvmStatic
    fun report(tag: String, error: Throwable? = null, extra: Map<String, Any?> = emptyMap()) {
        val target = sink ?: return
        try {
            target(tag, error, extra)
        } catch (_: Throwable) {
        }
    }
}
