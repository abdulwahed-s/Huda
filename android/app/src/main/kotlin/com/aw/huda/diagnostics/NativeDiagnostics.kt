package com.aw.huda.diagnostics

import android.app.Application
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import android.os.SystemClock
import android.os.UserManager
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Process-wide pieces shared by the recorders, the collector and the channel.
 *
 * Storage is **only** the device-protected context's `no_backup/diagnostics/`
 * (plan section 3): it is readable before the first unlock, where the
 * direct-boot adhan receivers and service run, and `no_backup` is never
 * backed up. Nothing here touches credential-encrypted storage.
 */
internal object NativeDiagnostics {
    @Volatile private var deviceContext: Context? = null
    @Volatile private var storeRef: InboxStore? = null
    @Volatile private var versionCodeRef: Long? = null
    @Volatile private var versionNameRef: String? = null
    @Volatile private var lastUpdateTimeRef: Long? = null

    /** The device-protected context (no I/O to create it). */
    fun deviceContext(context: Context): Context {
        deviceContext?.let { return it }
        val app = context.applicationContext ?: context
        val created = if (app.isDeviceProtectedStorage) app else app.createDeviceProtectedStorageContext()
        deviceContext = created
        return created
    }

    /** `<device-protected no_backup>/diagnostics`; the first call creates `no_backup`. */
    fun store(context: Context): InboxStore? {
        storeRef?.let { return it }
        return try {
            InboxStore(File(deviceContext(context).noBackupFilesDir, "diagnostics")).also { storeRef = it }
        } catch (_: Throwable) {
            null
        }
    }

    /** Reads this build's version once (off the main thread, from the drain). */
    fun warmUp(context: Context) {
        if (versionCodeRef != null) return
        try {
            val info = context.packageManager.getPackageInfo(context.packageName, 0)
            versionNameRef = info.versionName
            lastUpdateTimeRef = info.lastUpdateTime.takeIf { it > 0 }
            versionCodeRef = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
        } catch (_: PackageManager.NameNotFoundException) {
        } catch (_: Throwable) {
        }
    }

    fun versionCode(context: Context): Long? {
        if (versionCodeRef == null) warmUp(context)
        return versionCodeRef
    }

    fun versionName(context: Context): String? {
        if (versionCodeRef == null) warmUp(context)
        return versionNameRef
    }

    /** When this build was installed or last updated (the first-run cursor). */
    fun lastUpdateTime(context: Context): Long? {
        if (versionCodeRef == null) warmUp(context)
        return lastUpdateTimeRef
    }

    fun clearProcessSummary(context: Context) {
        ProcessState.clear {
            if (Build.VERSION.SDK_INT >= 30) {
                context.getSystemService(android.app.ActivityManager::class.java)?.setProcessStateSummary(null)
            }
        }
    }

    /**
     * A build-only process-state summary for processes Dart never sets one
     * in: background-only ones (alarms, widgets, WorkManager) and those that
     * die before the first frame. One IPC, from the drain thread; a later
     * Dart value replaces it (see [ProcessState]).
     */
    fun applyBaselineSummary(context: Context) {
        if (Build.VERSION.SDK_INT < 30) return
        try {
            val generation = NativeConsent.generation(context) ?: return
            val code = versionCode(context) ?: return
            // Foreground unknown (not "background"): a cold start in the
            // visible activity dies before Dart says otherwise.
            val locked = userUnlocked(context) == false
            val bytes = ProcessStateSummary.encode(
                code,
                null,
                null,
                if (locked) ProcessStateSummary.STARTED_LOCKED else null,
            )
            NativeConsent.capture(context, generation) {
                ProcessState.setBaseline(bytes) { summary ->
                    context.getSystemService(android.app.ActivityManager::class.java)?.setProcessStateSummary(summary)
                }
            }
        } catch (_: Throwable) {
        }
    }

    fun userUnlocked(context: Context): Boolean? = try {
        context.getSystemService(UserManager::class.java)?.isUserUnlocked
    } catch (_: Throwable) {
        null
    }

    fun processName(context: Context): String? = try {
        if (Build.VERSION.SDK_INT >= 28) Application.getProcessName() else context.applicationInfo.processName
    } catch (_: Throwable) {
        null
    }

    fun uptimeMs(): Long? = try {
        (SystemClock.elapsedRealtime() - Process.getStartElapsedRealtime()).coerceAtLeast(0)
    } catch (_: Throwable) {
        null
    }

    /** For tests: forget the cached context, store and version. */
    internal fun resetForTest() {
        deviceContext = null
        storeRef = null
        versionCodeRef = null
        versionNameRef = null
        lastUpdateTimeRef = null
        NativeConsent.resetForTest()
    }

    /** Everything a JVM or handled record carries about this process. */
    fun crashFacts(context: Context): JvmCrashRecorder.CrashFacts = JvmCrashRecorder.CrashFacts(
        pid = Process.myPid(),
        processName = processName(context),
        uptimeMs = uptimeMs(),
        versionCode = versionCode(context),
        versionName = versionName(context),
        userUnlocked = userUnlocked(context),
        sdkInt = Build.VERSION.SDK_INT,
        processState = ProcessState.current,
    )
}

/**
 * The app's `PrayerDiagnostics.sink` (plan Phase 4 item 10): one
 * `native_handled` inbox record per call, at most [MAX_PER_PROCESS] per
 * process lifetime. The caller only pays for a counter and a queue hand-off;
 * the record is built and written on a background thread.
 */
internal object NativeHandledRecorder {
    const val MAX_PER_PROCESS = 20
    private val TAG = Regex("^[a-z0-9_]{1,64}$")

    private val count = AtomicInteger(0)
    private val sequence = AtomicInteger(0)
    @Volatile private var executor: ExecutorService? = null

    fun sink(context: Context): (String, Throwable?, Map<String, Any?>) -> Unit {
        val app = context.applicationContext ?: context
        return { tag, error, extra -> record(app, tag, error, extra) }
    }

    fun record(context: Context, tag: String, error: Throwable?, extra: Map<String, Any?>) {
        val generation = NativeConsent.generation(context) ?: return
        if (count.incrementAndGet() > MAX_PER_PROCESS) return
        val timestamp = System.currentTimeMillis()
        val thread = Thread.currentThread()
        val isMain = thread === android.os.Looper.getMainLooper()?.thread
        val seq = sequence.incrementAndGet()
        val safeExtra = sanitize(extra)
        background().execute {
            try {
                val store = NativeDiagnostics.store(context) ?: return@execute
                val facts = NativeDiagnostics.crashFacts(context)
                val text = Json.write(
                    linkedMapOf(
                        "v" to 1,
                        "type" to "handled",
                        "pid" to facts.pid,
                        "process" to facts.processName,
                        "thread" to capText(thread.name, 64),
                        "main_thread" to isMain,
                        "timestamp" to timestamp,
                        "uptime_ms" to facts.uptimeMs,
                        "tag" to (if (TAG.matches(tag)) tag else "invalid_tag"),
                        "extra" to safeExtra,
                        "version_code" to facts.versionCode,
                        "version_name" to facts.versionName,
                        "user_unlocked" to facts.userUnlocked,
                        "sdk_int" to facts.sdkInt,
                        "process_state" to facts.processState?.toMap(),
                        "exception" to error?.let { JvmCrashRecorder.describe(it, 32, 8, 3) },
                    ),
                )
                val written = NativeConsent.capture(context, generation) {
                    store.write(InboxEntry.handledName(facts.pid, timestamp, seq), text)
                }
                if (written == false) {
                    NativeStats.add(context, "native_write_failures")
                }
            } catch (_: Throwable) {
            }
        }
    }

    /** Short scalars only: the plugin passes enums and ids, never text. */
    fun sanitize(extra: Map<String, Any?>): Map<String, Any?> {
        if (extra.isEmpty()) return emptyMap()
        val out = linkedMapOf<String, Any?>()
        for ((key, value) in extra) {
            if (out.size >= 10) break
            val name = capText(key, 40) ?: continue
            out[name] = when (value) {
                null, is Boolean, is Int, is Long -> value
                is Number -> value.toDouble()
                is String -> capText(value, 100)
                else -> capText(value.toString(), 100)
            }
        }
        return out
    }

    private fun background(): ExecutorService {
        executor?.let { return it }
        synchronized(this) {
            executor?.let { return it }
            val created = Executors.newSingleThreadExecutor { runnable ->
                Thread(runnable, "huda-diag-handled").apply { isDaemon = true }
            }
            executor = created
            return created
        }
    }
}

/** Pipeline counters kept natively until Dart takes them (in the state file). */
internal object NativeStats {
    val lock = Any()

    fun add(context: Context, name: String, by: Int = 1) {
        if (by <= 0) return
        try {
            val store = NativeDiagnostics.store(context) ?: return
            synchronized(lock) {
                if (NativeConsent.generation(context) == null) return
                val state = store.loadState()
                state.add(state.stats, name, by)
                store.saveState(state)
            }
        } catch (_: Throwable) {
        }
    }
}
