package com.aw.huda.diagnostics

import android.app.ActivityManager
import android.content.Context
import android.content.pm.FeatureInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Debug
import android.os.Environment
import android.os.PowerManager
import android.os.StatFs
import android.os.SystemClock
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * `com.aw.huda/diagnostics` (plan Phase 4 item 7). Native code captures,
 * persists and hands over; Dart maps, scrubs and sends (principle 2).
 *
 * - `collectPending` → `{records: [{file, json}], exit_counts, stats, lmk_report_supported, sdk_int}`
 *   (drains new `ApplicationExitInfo` records into the inbox first)
 * - `ack({files, exit_counts, stats})` → deletes those inbox files and takes
 *   the acknowledged counts out of the state file
 * - `discardPending` → FOSS without consent: moves the cursor past everything
 *   and deletes the inbox
 * - `setProcessState({session_id, foreground, route})`
 * - `crashLoopHint` → the fatal records in the inbox, from their file names
 * - `processInfo` → boot time, debugger, unlock state
 * - `deviceSnapshot` → memory, power, thermal, disk, GPU API levels, ABIs
 *
 * All work runs on `Dispatchers.IO`; replies go back on the main thread.
 */
internal object DiagnosticsChannel {
    const val NAME = "com.aw.huda/diagnostics"

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** From `MainActivity.configureFlutterEngine`, after the plugins registered. */
    fun register(engine: FlutterEngine, context: Context) {
        val app = context.applicationContext ?: context
        // Chain check: a plugin may have replaced the default handler while
        // registering (plan Phase 4 item 2). `handler_replaced` counts any
        // replacement, including one that delegates back to us.
        JvmCrashRecorder.verifyChain()
        MethodChannel(engine.dartExecutor.binaryMessenger, NAME).setMethodCallHandler { call, result ->
            scope.launch {
                val reply = try {
                    Reply.Value(handle(app, call))
                } catch (error: Throwable) {
                    Reply.Error(error.javaClass.simpleName)
                }
                withContext(Dispatchers.Main) {
                    when (reply) {
                        is Reply.Value -> if (reply.value === NotImplemented) result.notImplemented() else result.success(reply.value)
                        is Reply.Error -> result.error("DIAGNOSTICS_ERROR", reply.type, null)
                    }
                }
            }
        }
    }

    /** Registered by the prayer plugin in UI and headless Flutter engines. */
    fun registerConsent(binding: FlutterPlugin.FlutterPluginBinding) {
        val app = binding.applicationContext
        val queue = binding.binaryMessenger.makeBackgroundTaskQueue()
        MethodChannel(
            binding.binaryMessenger, "com.aw.huda/diagnostics_consent",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE, queue,
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "directory" -> if (NativeConsent.requiresOptIn(app)) {
                        result.success(NativeConsent.directory(app).path)
                    } else result.notImplemented()
                    "set" -> result.success(NativeConsent.set(app, call.arguments as String))
                    "discard" -> result.success(ExitInfoCollector.discardPending(
                        app, completeGrant = true, verifyConsent = true, expectedConsent = call.arguments as String?,
                    ))
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("DIAGNOSTICS_CONSENT", null, null)
            }
        }
    }

    private object NotImplemented

    private sealed class Reply {
        class Value(val value: Any?) : Reply()
        class Error(val type: String) : Reply()
    }

    private fun handle(context: Context, call: MethodCall): Any? = when (call.method) {
        "collectPending" -> synchronized(NativeStats.lock) {
            if (NativeConsent.generation(context) == null) emptyMap<String, Any?>() else collectPending(context)
        }
        "ack" -> synchronized(NativeStats.lock) {
            NativeConsent.generation(context) != null && ack(context, call)
        }
        "discardPending" -> ExitInfoCollector.discardPending(context, completeGrant = true)
        "setProcessState" -> synchronized(NativeStats.lock) {
            if (NativeConsent.generation(context) == null) 0 else setProcessState(context, call)
        }
        "crashLoopHint" -> synchronized(NativeStats.lock) {
            if (NativeConsent.generation(context) == null) emptyList<Map<String, Any?>>() else crashLoopHint(context)
        }
        "processInfo" -> processInfo(context)
        "deviceSnapshot" -> deviceSnapshot(context)
        else -> DiagnosticsExtension.handle(context, call) ?: NotImplemented
    }

    private fun collectPending(context: Context): Map<String, Any?> {
        // `handler_replaced` counts every time the default handler was not
        // ours: a replacement that delegates back to us is counted too (we
        // can't see inside it), and it is wrapped again either way.
        JvmCrashRecorder.verifyChain()
        ExitInfoCollector.drain(context)
        val store = NativeDiagnostics.store(context) ?: return emptyMap()
        val state = synchronized(NativeStats.lock) {
            val state = store.loadState()
            state.add(state.stats, "native_evicted", store.enforceCaps())
            state.add(state.stats, "handler_replaced", JvmCrashRecorder.takeReplaced())
            store.saveState(state)
            state
        }
        val records = ArrayList<Map<String, Any?>>()
        for (entry in store.collectable(android.os.Process.myPid())) {
            when (val read = store.read(entry)) {
                is InboxStore.Read.Text -> records.add(mapOf("file" to entry.name, "json" to read.text))
                // Can never be read: Dart acknowledges it and counts a parse failure.
                is InboxStore.Read.TooLarge -> records.add(mapOf("file" to entry.name, "json" to null, "reason" to "too_large"))
                // An I/O error: left in the inbox for the next collect.
                is InboxStore.Read.Failed -> {}
            }
        }
        return mapOf(
            "records" to records,
            "exit_counts" to HashMap(state.counts),
            "count_batch" to state.countBatch,
            "stats" to HashMap(state.stats),
            "lmk_report_supported" to ExitInfoCollector.lowMemoryKillReportSupported(),
            "sdk_int" to Build.VERSION.SDK_INT,
        )
    }


    private fun ack(context: Context, call: MethodCall): Boolean {
        val store = NativeDiagnostics.store(context) ?: return false
        val files = (call.argument<List<*>>("files") ?: emptyList<Any>()).mapNotNull { it as? String }
        store.delete(files)
        val counts = intMap(call.argument<Map<*, *>>("exit_counts"))
        val stats = intMap(call.argument<Map<*, *>>("stats"))
        val batch = (call.argument<Any>("count_batch") as? Number)?.toLong()
        if (counts.isNotEmpty() || stats.isNotEmpty()) {
            synchronized(NativeStats.lock) {
                val state = store.loadState()
                // Counts and stats are one batch (fix round 2 #5).
                state.acknowledgeBatch(counts, stats, batch)
                store.saveState(state)
            }
        }
        return true
    }

    private fun setProcessState(context: Context, call: MethodCall): Int {
        val sessionId = call.argument<String>("session_id")
        val foreground = call.argument<Boolean>("foreground") ?: false
        val route = call.argument<String>("route")
        val versionCode = NativeDiagnostics.versionCode(context)
        val bytes = ProcessStateSummary.encode(versionCode, sessionId, foreground, route)
        ProcessState.set(bytes) { summary ->
            if (Build.VERSION.SDK_INT >= 30) {
                context.getSystemService(ActivityManager::class.java)?.setProcessStateSummary(summary)
            }
        }
        return bytes.size
    }

    private fun crashLoopHint(context: Context): List<Map<String, Any?>> {
        ExitInfoCollector.drain(context)
        val store = NativeDiagnostics.store(context) ?: return emptyList()
        return store.collectable(android.os.Process.myPid()).mapNotNull { entry ->
            val fatal = when (entry.type) {
                "jvm" -> true
                "exit" -> ExitReasons.isFatalEvent(entry.reason ?: -1, entry.importance ?: 1000)
                else -> false
            }
            if (!fatal) null else mapOf(
                "file" to entry.name,
                "type" to entry.type,
                "pid" to entry.pid,
                "timestamp" to entry.timestamp,
                "reason" to entry.reason,
                "importance" to entry.importance,
                "uptime_ms" to entry.uptimeMs,
            )
        }
    }

    private fun processInfo(context: Context): Map<String, Any?> = mapOf(
        "boot_time_ms" to System.currentTimeMillis() - SystemClock.elapsedRealtime(),
        "debugger_attached" to Debug.isDebuggerConnected(),
        "user_unlocked" to NativeDiagnostics.userUnlocked(context),
        "sdk_int" to Build.VERSION.SDK_INT,
        "uptime_ms" to NativeDiagnostics.uptimeMs(),
    )

    private fun deviceSnapshot(context: Context): Map<String, Any?> {
        val out = linkedMapOf<String, Any?>()
        val manager = context.getSystemService(ActivityManager::class.java)
        try {
            val memory = ActivityManager.MemoryInfo()
            manager?.getMemoryInfo(memory)
            out["mem_total_mb"] = memory.totalMem / (1024 * 1024)
            out["mem_avail_mb"] = memory.availMem / (1024 * 1024)
            out["low_memory"] = memory.lowMemory
        } catch (_: Throwable) {
        }
        try {
            out["low_ram_device"] = manager?.isLowRamDevice
        } catch (_: Throwable) {
        }
        try {
            val power = context.getSystemService(PowerManager::class.java)
            out["power_save"] = power?.isPowerSaveMode
            if (Build.VERSION.SDK_INT >= 29) out["thermal"] = thermalName(power?.currentThermalStatus ?: -1)
        } catch (_: Throwable) {
        }
        try {
            out["disk_free_mb"] = StatFs(Environment.getDataDirectory().path).availableBytes / (1024 * 1024)
        } catch (_: Throwable) {
        }
        try {
            out["installer"] = installer(context)
        } catch (_: Throwable) {
        }
        try {
            val features = context.packageManager.systemAvailableFeatures
            features.firstOrNull { it.name == PackageManager.FEATURE_VULKAN_HARDWARE_VERSION }?.let {
                out["vulkan_version"] = "0x" + Integer.toHexString(it.version).padStart(8, '0')
            }
            features.firstOrNull { it.name == PackageManager.FEATURE_VULKAN_HARDWARE_LEVEL }?.let {
                out["vulkan_hw_level"] = it.version
            }
            val gles = manager?.deviceConfigurationInfo?.reqGlEsVersion ?: 0
            if (gles > 0 && gles != FeatureInfo.GL_ES_VERSION_UNDEFINED) {
                out["gles_version"] = "${gles shr 16}.${gles and 0xFFFF}"
            }
        } catch (_: Throwable) {
        }
        out["abis"] = Build.SUPPORTED_ABIS.toList()
        out["os_build"] = Build.DISPLAY
        out["security_patch"] = Build.VERSION.SECURITY_PATCH
        out["sdk_int"] = Build.VERSION.SDK_INT
        return out
    }

    private fun installer(context: Context): String? = if (Build.VERSION.SDK_INT >= 30) {
        context.packageManager.getInstallSourceInfo(context.packageName).installingPackageName
    } else {
        @Suppress("DEPRECATION")
        context.packageManager.getInstallerPackageName(context.packageName)
    }

    private fun thermalName(status: Int): String? = when (status) {
        PowerManager.THERMAL_STATUS_NONE -> "nominal"
        PowerManager.THERMAL_STATUS_LIGHT -> "light"
        PowerManager.THERMAL_STATUS_MODERATE -> "moderate"
        PowerManager.THERMAL_STATUS_SEVERE -> "severe"
        PowerManager.THERMAL_STATUS_CRITICAL -> "critical"
        PowerManager.THERMAL_STATUS_EMERGENCY -> "emergency"
        PowerManager.THERMAL_STATUS_SHUTDOWN -> "shutdown"
        else -> null
    }

    private fun intMap(raw: Map<*, *>?): Map<String, Int> {
        if (raw == null) return emptyMap()
        val out = HashMap<String, Int>()
        for ((key, value) in raw) {
            val name = key as? String ?: continue
            val amount = (value as? Number)?.toInt() ?: continue
            if (amount > 0) out[name] = amount
        }
        return out
    }
}
