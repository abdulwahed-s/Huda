package com.aw.huda.diagnostics

import android.content.Context
import android.content.pm.PackageManager
import java.io.File

internal object NativeConsent {
    private const val DEFAULT_ON = "default-on"
    private val decisionPattern = Regex("^(off|pending|granted):[0-9a-f-]{36}$")
    private val lock = Any()
    @Volatile private var optIn: Boolean? = null

    fun requiresOptIn(context: Context): Boolean {
        optIn?.let { return it }
        val enabled = context.packageManager.getApplicationInfo(context.packageName, PackageManager.GET_META_DATA)
            .metaData?.getBoolean("com.aw.huda.DIAGNOSTICS_OPT_IN") == true
        optIn = enabled
        return enabled
    }

    fun directory(context: Context): File = File(NativeDiagnostics.deviceContext(context).noBackupFilesDir, "diagnostics_consent")

    private fun file(context: Context) = File(directory(context), "decision")

    private fun decision(context: Context): String? = try {
        file(context).readText().takeIf(decisionPattern::matches)
    } catch (_: Throwable) {
        null
    }

    fun matches(context: Context, expected: String?): Boolean =
        requiresOptIn(context) && decision(context) == expected

    fun generation(context: Context): String? =
        if (requiresOptIn(context)) decision(context)?.takeIf { it.startsWith("granted:") } else DEFAULT_ON

    fun <T> capture(context: Context, generation: String, write: () -> T): T? {
        if (generation == DEFAULT_ON) return write()
        synchronized(lock) {
            if (generation != generation(context)) return null
            return write()
        }
    }

    fun set(context: Context, value: String): Boolean {
        if (!requiresOptIn(context) || !decisionPattern.matches(value) || value.startsWith("granted:")) return false
        synchronized(NativeStats.lock) {
            synchronized(lock) {
                val saved = save(context, value)
                if (saved && value.startsWith("off:")) {
                    NativeDiagnostics.clearProcessSummary(context)
                }
                return saved
            }
        }
    }

    fun finishDiscard(context: Context): Boolean = synchronized(lock) {
        if (!requiresOptIn(context)) return@synchronized true
        val pending = decision(context)?.takeIf { it.startsWith("pending:") }
        pending == null || save(context, "granted:" + pending.substringAfter(':'))
    }

    internal fun resetForTest() {
        optIn = null
    }

    private fun save(context: Context, value: String): Boolean = try {
        InboxStore.writeAtomic(file(context), value.toByteArray(Charsets.UTF_8))
        decision(context) == value
    } catch (_: Throwable) {
        false
    }
}
