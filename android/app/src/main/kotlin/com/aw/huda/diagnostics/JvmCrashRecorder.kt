package com.aw.huda.diagnostics

import java.util.Collections
import java.util.IdentityHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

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

    fun verifyChain(): Boolean {
        if (installed == null) return false
        val current = Thread.getDefaultUncaughtExceptionHandler()
        if (current is CrashHandler) return false
        replaced.incrementAndGet()
        wrapCurrent()
        return true
    }

    fun takeReplaced(): Int = replaced.getAndSet(0)

    private fun wrapCurrent() {
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        if (previous is CrashHandler && previous === installed) return
        val handler = CrashHandler(previous, ::record, release = { recording.set(false) })
        installed = handler
        Thread.setDefaultUncaughtExceptionHandler(handler)
    }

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

internal class CrashHandler(
    private val previous: Thread.UncaughtExceptionHandler?,
    private val recorder: (Thread, Throwable) -> Boolean,
    private val noPrevious: (Thread, Throwable) -> Unit = ::terminate,
    private val release: () -> Unit = {},
) : Thread.UncaughtExceptionHandler {
    override fun uncaughtException(thread: Thread, error: Throwable) {
        var took = false
        try {
            took = recorder(thread, error)
        } catch (_: Throwable) {
            took = true
        } finally {
            val next = previous
            if (next != null) next.uncaughtException(thread, error) else noPrevious(thread, error)
            if (took) release()
        }
    }

    companion object {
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
