package com.aw.huda.prayer

/**
 * Native handled failures in the adhan pipeline (crash-reporting plan Phase 4
 * item 10). This module can't depend on the app, so the app sets [sink] in its
 * `Application.onCreate`; the sink writes a `native_handled` record.
 *
 * Only called at the approved catch sites where a failure means a missed or
 * late adhan. [report] costs one volatile read when no sink is set, never
 * throws, and never changes what the catch block does.
 */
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
