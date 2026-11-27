package com.aw.huda.diagnostics

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import androidx.annotation.RequiresApi
import java.io.ByteArrayOutputStream
import java.io.InputStream

/**
 * Reads `ApplicationExitInfo` records (API 30+, plan Phase 4 item 3) into the
 * native inbox.
 *
 * The OS keeps only 16 records per package (spike S2), and widget ticks,
 * alarms and WorkManager runs use slots too, so a crash could be evicted
 * before the person reopens the app. [drain] therefore also runs from
 * `HudaApplication.onCreate` on a background thread ([scheduleDrain],
 * throttled to once an hour), and the trace is parsed at drain time because
 * it goes away with its record.
 *
 * Two-phase handoff (principle 3): a record is written to the inbox (`fsync`)
 * **before** the cursor moves past it, and the inbox file is deleted only when
 * Dart acknowledges it after writing its outbox file.
 *
 * Cursor: first run sets it to "now" (older records predate this feature and
 * their build is unknown). After that a record is new when its timestamp is
 * past the cursor, or equal with an unseen `(pid, timestamp)`.
 *
 * Nothing here throws.
 */
internal object ExitInfoCollector {
    const val DRAIN_INTERVAL_MS = 60 * 60 * 1000L
    private const val DRAIN_DELAY_MS = 2_000L
    private const val MAX_TOMBSTONE_BYTES = TombstoneParser.MAX_INPUT_BYTES
    private const val MAX_ANR_BYTES = 4 * 1024 * 1024

    /** From `HudaApplication.onCreate`: a low-priority thread, after a short delay. */
    fun scheduleDrain(context: Context) {
        val app = context.applicationContext ?: context
        try {
            Thread({
                try {
                    NativeDiagnostics.warmUp(app)
                    NativeDiagnostics.applyBaselineSummary(app)
                    // Every process start (the hourly throttle below doesn't
                    // apply): a crash loop must not grow the inbox between drains.
                    capInbox(app)
                    Thread.sleep(DRAIN_DELAY_MS)
                    drainIfDue(app)
                } catch (_: Throwable) {
                }
            }, "huda-diag-drain").apply {
                isDaemon = true
                priority = Thread.MIN_PRIORITY
            }.start()
        } catch (_: Throwable) {
        }
    }

    fun drainIfDue(context: Context, now: Long = System.currentTimeMillis()) {
        if (Build.VERSION.SDK_INT < 30) return
        val store = NativeDiagnostics.store(context) ?: return
        synchronized(NativeStats.lock) {
            if (NativeConsent.generation(context) == null) {
                // The last collection may predate withdrawal. A native-only
                // process still retries an interrupted discard after restart.
                discardPending(context, now)
                return
            }
            val last = store.loadState().drainAt
            if (last in 1..now && now - last < DRAIN_INTERVAL_MS) return
            drain(context, now)
        }
    }

    /**
     * Persists every new record. Returns how many inbox files were written.
     * Skipped entirely before the first unlock: the trace streams need it, and
     * the records stay in the OS history until then.
     */
    fun drain(context: Context, now: Long = System.currentTimeMillis()): Int {
        if (Build.VERSION.SDK_INT < 30) return 0
        return try {
            drain30(context, now)
        } catch (_: Throwable) {
            0
        }
    }

    /**
     * Inbox caps, counted as `native_evicted`. Device-protected only, so it
     * also runs before the first unlock: a direct-boot component
     * crash-looping for days must not grow the inbox without bound.
     */
    fun capInbox(context: Context, now: Long = System.currentTimeMillis()) {
        try {
            val store = NativeDiagnostics.store(context) ?: return
            synchronized(NativeStats.lock) {
                if (NativeConsent.generation(context) == null) return
                val evicted = store.enforceCaps(now = now)
                if (evicted > 0) {
                    val state = store.loadState()
                    state.add(state.stats, "native_evicted", evicted)
                    store.saveState(state)
                }
            }
        } catch (_: Throwable) {
        }
    }

    @RequiresApi(30)
    private fun drain30(context: Context, now: Long): Int {
        val store = NativeDiagnostics.store(context) ?: return 0
        // Caps first, and before the unlock check (see [capInbox]).
        capInbox(context, now)
        if (NativeDiagnostics.userUnlocked(context) != true) return 0
        val manager = context.getSystemService(ActivityManager::class.java) ?: return 0
        synchronized(NativeStats.lock) {
            if (NativeConsent.generation(context) == null) return 0
            val state = store.loadState()
            val infos = manager.getHistoricalProcessExitReasons(context.packageName, 0, 0)
            val keys = infos.map { ExitCursor.Key(it.pid, it.timestamp) }
            var selection = ExitCursor.select(state.cursor, state.seen, keys)
            if (selection.firstRun || state.cursor == null) {
                // First run: start at this build's install/update time, so a
                // crash before the first drain (a startup crash loop on a
                // fresh install) is still read, and nothing older is (its
                // build is unknown).
                state.cursor = ExitCursor.firstRunCursor(NativeDiagnostics.lastUpdateTime(context), now)
                state.seen.clear()
                selection = ExitCursor.select(state.cursor, state.seen, keys)
            }
            val cursor = state.cursor ?: now
            val wanted = selection.fresh.map { it.id }.toHashSet()
            val fresh = infos.filter { ExitCursor.Key(it.pid, it.timestamp).id in wanted }.sortedBy { it.timestamp }
            val handled = ArrayList<ExitCursor.Key>()
            var written = 0
            for (info in fresh) {
                val key = ExitCursor.Key(info.pid, info.timestamp)
                when (val disposition = ExitReasons.classify(info.reason, info.importance)) {
                    is ExitReasons.Disposition.Ignore -> {}
                    is ExitReasons.Disposition.Count -> state.add(
                        state.counts,
                        ExitCursor.countKey(disposition.name, ProcessStateSummary.decode(safe { info.processStateSummary })?.build),
                    )
                    is ExitReasons.Disposition.Event -> {
                        val (name, text) = record(info, disposition.kind, state)
                        if (!store.write(name, text)) {
                            // Keep it in the OS history; the cursor stops here.
                            state.add(state.stats, "native_write_failures")
                            break
                        }
                        written += 1
                    }
                }
                handled.add(key)
            }
            val (nextCursor, nextSeen) = ExitCursor.advance(cursor, state.seen, handled)
            state.cursor = nextCursor
            state.seen = nextSeen
            state.drainAt = now
            val evicted = store.enforceCaps(now = now)
            state.add(state.stats, "native_evicted", evicted)
            store.saveState(state)
            return written
        }
    }

    /**
     * Advance past the retired interval, including OS records which only
     * become visible after this call. Verify both the state and inbox cleanup
     * before acknowledging a discard or opening a new native generation.
     */
    fun discardPending(
        context: Context,
        now: Long = System.currentTimeMillis(),
        completeGrant: Boolean = false,
        verifyConsent: Boolean = false,
        expectedConsent: String? = null,
    ): Boolean {
        return try {
            val store = NativeDiagnostics.store(context) ?: return false
            synchronized(NativeStats.lock) {
                if (verifyConsent && !NativeConsent.matches(context, expectedConsent)) return false
                val state = store.loadState()
                val keys = if (Build.VERSION.SDK_INT >= 30) {
                    val manager = context.getSystemService(ActivityManager::class.java) ?: return false
                    manager.getHistoricalProcessExitReasons(context.packageName, 0, 0)
                        .map { ExitCursor.Key(it.pid, it.timestamp) }
                } else emptyList()
                val cutoff = maxOf(state.cursor ?: 0, now + 1)
                val (cursor, seen) = ExitCursor.advance(cutoff, emptySet(), keys)
                state.cursor = cursor
                state.seen = seen
                state.drainAt = now
                state.counts.clear()
                state.stats.clear()
                state.countBatch += 1
                store.saveState(state) && store.discardInbox() &&
                    (!completeGrant || NativeConsent.finishDiscard(context)).also {
                        if (it) JvmCrashRecorder.takeReplaced()
                    }
            }
        } catch (_: Throwable) {
            false
        }
    }

    fun lowMemoryKillReportSupported(): Boolean? = try {
        if (Build.VERSION.SDK_INT >= 30) ActivityManager.isLowMemoryKillReportSupported() else null
    } catch (_: Throwable) {
        null
    }

    @RequiresApi(30)
    private fun record(info: ApplicationExitInfo, kind: String, state: NativeState): Pair<String, String> {
        val importance = info.importance
        val map = linkedMapOf<String, Any?>(
            "v" to 1,
            "type" to "exit",
            "kind" to kind,
            "pid" to info.pid,
            "process" to info.processName,
            "reason" to info.reason,
            "reason_name" to ExitReasons.name(info.reason),
            "status" to info.status,
            "importance" to importance,
            "user_perceptible" to ExitReasons.userPerceptible(importance),
            "pss_kb" to info.pss,
            "rss_kb" to info.rss,
            "timestamp" to info.timestamp,
            "description" to capText(info.description, 500),
            "process_state" to ProcessStateSummary.decode(safe { info.processStateSummary })?.toMap(),
            "sdk_int" to Build.VERSION.SDK_INT,
        )
        var uptimeMs: Long? = null
        when (kind) {
            "native_crash" -> if (Build.VERSION.SDK_INT >= 31) {
                val bytes = readTrace(info, MAX_TOMBSTONE_BYTES)
                if (bytes == null) {
                    map["trace"] = "none"
                } else {
                    val tombstone = TombstoneParser.parse(bytes)
                    if (tombstone == null) {
                        map["trace"] = "parse_failed"
                        state.add(state.stats, "native_parse_failures")
                    } else {
                        map["trace"] = "tombstone"
                        map["tombstone"] = tombstone
                        uptimeMs = (tombstone["process_uptime_s"] as? Long)?.let { it * 1000 }
                    }
                }
            } else {
                // Android 11 has the record but no tombstone (plan section 6).
                map["trace"] = "no_trace"
            }
            "anr" -> {
                val bytes = readTrace(info, MAX_ANR_BYTES)
                val anr = bytes?.let { AnrTraceParser.parse(String(it, Charsets.UTF_8)) }
                when {
                    bytes == null -> map["trace"] = "none"
                    anr == null -> {
                        map["trace"] = "parse_failed"
                        state.add(state.stats, "native_parse_failures")
                    }
                    else -> {
                        map["trace"] = "anr"
                        map["anr"] = anr
                    }
                }
            }
        }
        val name = InboxEntry.exitName(info.pid, info.timestamp, info.reason, importance, uptimeMs)
        return name to Json.write(map)
    }

    @RequiresApi(30)
    private fun readTrace(info: ApplicationExitInfo, cap: Int): ByteArray? = try {
        info.traceInputStream?.use { readCapped(it, cap) }
    } catch (_: Throwable) {
        null
    }

    /** At most [cap] bytes; a longer stream is cut (the parsers cope). */
    fun readCapped(stream: InputStream, cap: Int): ByteArray {
        val out = ByteArrayOutputStream(64 * 1024)
        val buffer = ByteArray(16 * 1024)
        var total = 0
        while (total < cap) {
            val read = stream.read(buffer, 0, minOf(buffer.size, cap - total))
            if (read < 0) break
            out.write(buffer, 0, read)
            total += read
        }
        return out.toByteArray()
    }

    private inline fun <T> safe(block: () -> T): T? = try {
        block()
    } catch (_: Throwable) {
        null
    }
}
