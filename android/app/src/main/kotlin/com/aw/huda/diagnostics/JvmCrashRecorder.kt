package com.aw.huda.diagnostics

import java.util.Collections
import java.util.IdentityHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Records uncaught JVM exceptions into the native inbox (plan Phase 4 item 2),
 * then **always** hands the exception to the handler that was installed before
 * (in `finally`), so the OS still records the crash and kills the process
 * exactly as it would without us.
 *
 * - Language-level hook only (principle 1): no signal handlers.
 * - Synchronous, bounded write (≤ [MAX_RECORD_BYTES], temp file + `fd.sync()` +
 *   rename) into device-protected storage, so it works before the first unlock
 *   (direct-boot adhan) and is never backed up.
 * - One record per process: a second crash on another thread while the first
 *   is being written only delegates.
 */
internal object JvmCrashRecorder {
    const val MAX_RECORD_BYTES = 64 * 1024

    private val recording = AtomicBoolean(false)
    private val replaced = AtomicInteger(0)

    @Volatile private var installed: CrashHandler? = null
    @Volatile private var store: (() -> InboxStore?)? = null
    @Volatile private var facts: (() -> CrashFacts)? = null
    @Volatile private var generation: (() -> String?)? = null
    @Volatile private var capture: ((String, String, String) -> Unit)? = null
    @Volatile private var mainThread: Thread? = null

    /** What the record needs from Android, gathered at crash time. */
    class CrashFacts(
        val pid: Int,
        val processName: String?,
        val uptimeMs: Long?,
        val versionCode: Long?,
        val versionName: String?,
        val userUnlocked: Boolean?,
        val sdkInt: Int,
        val processState: ProcessStateSummary.Decoded?,
    )

    /**
     * Wraps the current default handler. Called first thing in
     * `HudaApplication.onCreate`; does no I/O ([store] and [facts] are only
     * called when an exception arrives).
     */
    fun install(
        store: () -> InboxStore?,
        mainThread: Thread?,
        facts: () -> CrashFacts,
        capture: ((String, String, String) -> Unit)? = null,
        generation: (() -> String?)? = null,
    ) {
        this.store = store
        this.mainThread = mainThread
        this.facts = facts
        this.capture = capture
        this.generation = generation
        wrapCurrent()
    }

    /**
     * Chain check (plan Phase 4 item 2): `true` when another SDK or plugin
     * replaced the default handler since [install]. Then the replacement is
     * wrapped in turn (it keeps running after us) and the `handler_replaced`
     * statistic is bumped.
     *
     * `handler_replaced` means "the default handler was not ours", not "our
     * record was lost": a replacement that delegates back to us is counted
     * too, because its inside can't be seen. Re-wrapping keeps recording
     * correct in both cases (our older handler then only delegates).
     */
    fun verifyChain(): Boolean {
        if (installed == null) return false
        val current = Thread.getDefaultUncaughtExceptionHandler()
        if (current is CrashHandler) return false
        replaced.incrementAndGet()
        wrapCurrent()
        return true
    }

    /** Takes the `handler_replaced` count gathered so far. */
    fun takeReplaced(): Int = replaced.getAndSet(0)

    private fun wrapCurrent() {
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        if (previous is CrashHandler && previous === installed) return
        val handler = CrashHandler(previous, ::record, release = { recording.set(false) })
        installed = handler
        Thread.setDefaultUncaughtExceptionHandler(handler)
    }

    /**
     * Writes the record. Returns whether this call took the once-at-a-time
     * flag (then the handler releases it after the previous handler
     * returned, which only happens when the process survives the crash, for
     * example behind a crash dialog).
     */
    private fun record(thread: Thread, error: Throwable): Boolean {
        if (!recording.compareAndSet(false, true)) return false
        val consent = generation
        val started = if (consent == null) null else consent() ?: return true
        val target = store?.invoke() ?: return true
        val info = facts?.invoke() ?: return true
        val timestamp = System.currentTimeMillis()
        val text = buildRecord(thread, error, info, timestamp, isMain = thread === mainThread)
        val name = InboxEntry.jvmName(info.pid, timestamp, info.uptimeMs)
        val publish = capture
        if (publish != null && started != null) publish(name, text, started) else target.write(name, text)
        return true
    }

    /**
     * The record as JSON, at most [MAX_RECORD_BYTES] UTF-8 bytes: fewer
     * frames and causes are kept until it fits.
     */
    fun buildRecord(thread: Thread, error: Throwable, facts: CrashFacts, timestamp: Long, isMain: Boolean): String {
        for ((frames, otherFrames, causes) in BUDGETS) {
            val map = linkedMapOf<String, Any?>(
                "v" to 1,
                "type" to "jvm",
                "pid" to facts.pid,
                "process" to facts.processName,
                "thread" to capText(thread.name, 64),
                "main_thread" to isMain,
                "timestamp" to timestamp,
                "uptime_ms" to facts.uptimeMs,
                "version_code" to facts.versionCode,
                "version_name" to facts.versionName,
                "user_unlocked" to facts.userUnlocked,
                "sdk_int" to facts.sdkInt,
                "process_state" to facts.processState?.toMap(),
                "exception" to describe(error, frames, otherFrames, causes),
            )
            val text = Json.write(map)
            if (text.toByteArray(Charsets.UTF_8).size <= MAX_RECORD_BYTES) return text
        }
        return Json.write(
            linkedMapOf(
                "v" to 1, "type" to "jvm", "pid" to facts.pid, "timestamp" to timestamp,
                "uptime_ms" to facts.uptimeMs, "version_code" to facts.versionCode,
                "user_unlocked" to facts.userUnlocked, "sdk_int" to facts.sdkInt,
                "exception" to linkedMapOf("type" to error.javaClass.name, "message" to null, "frames" to emptyList<Any>()),
            ),
        )
    }

    private val BUDGETS = listOf(Triple(64, 16, 5), Triple(32, 8, 3), Triple(16, 4, 1), Triple(8, 0, 0))

    /**
     * Exception chain (plan Phase 4 item 2): the top exception with up to
     * [frames] frames, up to [causes] causes and 3 suppressed exceptions with
     * [otherFrames] frames each. Cycles are cut.
     */
    fun describe(error: Throwable, frames: Int, otherFrames: Int, causes: Int): Map<String, Any?> {
        val seen = Collections.newSetFromMap(IdentityHashMap<Throwable, Boolean>())
        seen.add(error)
        val top = one(error, frames)
        val chain = ArrayList<Map<String, Any?>>()
        var cause = safeCause(error)
        while (cause != null && chain.size < causes && seen.add(cause)) {
            chain.add(one(cause, otherFrames))
            cause = safeCause(cause)
        }
        val suppressed = try {
            error.suppressed.filter { seen.add(it) }.take(if (causes == 0) 0 else 3).map { one(it, otherFrames) }
        } catch (_: Throwable) {
            emptyList()
        }
        top["causes"] = chain
        top["suppressed"] = suppressed
        return top
    }

    private fun safeCause(error: Throwable): Throwable? = try {
        error.cause
    } catch (_: Throwable) {
        null
    }

    private fun one(error: Throwable, maxFrames: Int): MutableMap<String, Any?> {
        val message = try {
            error.message
        } catch (_: Throwable) {
            null
        }
        val trace = try {
            error.stackTrace
        } catch (_: Throwable) {
            emptyArray()
        }
        return linkedMapOf(
            "type" to error.javaClass.name,
            "message" to capText(message, 2000),
            "frames" to trace.take(maxFrames).map { element ->
                linkedMapOf<String, Any?>(
                    "class" to element.className,
                    "method" to element.methodName,
                    "file" to element.fileName,
                    "line" to element.lineNumber,
                )
            },
            "frames_total" to trace.size,
        )
    }

    /** For tests: forget the process-wide state. */
    internal fun resetForTest() {
        recording.set(false)
        replaced.set(0)
        installed = null
        store = null
        facts = null
        capture = null
        generation = null
        mainThread = null
    }
}

/**
 * The installed handler. Whatever happens while recording, the previous
 * handler runs afterwards with the same thread and exception.
 */
internal class CrashHandler(
    private val previous: Thread.UncaughtExceptionHandler?,
    /** Returns whether it took the recording flag. */
    private val recorder: (Thread, Throwable) -> Boolean,
    private val noPrevious: (Thread, Throwable) -> Unit = ::terminate,
    private val release: () -> Unit = {},
) : Thread.UncaughtExceptionHandler {
    override fun uncaughtException(thread: Thread, error: Throwable) {
        var took = false
        try {
            took = recorder(thread, error)
        } catch (_: Throwable) {
            // Recording must never change how the app dies (or fails to).
            took = true
        } finally {
            val next = previous
            if (next != null) next.uncaughtException(thread, error) else noPrevious(thread, error)
            // Only reached when the process outlived the crash: the next
            // uncaught exception may be recorded again.
            if (took) release()
        }
    }

    companion object {
        /**
         * Android always installs its own default handler before the
         * Application starts; this only runs if something removed it. It does
         * what that handler would: report and end the process.
         */
        fun terminate(thread: Thread, error: Throwable) {
            try {
                System.err.println("FATAL EXCEPTION: ${thread.name}")
                error.printStackTrace()
            } finally {
                android.os.Process.killProcess(android.os.Process.myPid())
                kotlin.system.exitProcess(10)
            }
        }
    }
}
