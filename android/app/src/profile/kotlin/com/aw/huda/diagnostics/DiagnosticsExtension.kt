package com.aw.huda.diagnostics

import android.content.Context
import com.aw.huda.lab.LabCrashReceiver
import io.flutter.plugin.common.MethodCall

internal object DiagnosticsExtension {
    fun handle(context: Context, call: MethodCall): Any? {
        if (call.method == "labStartupReady") return true
        if (call.method != "labTrigger") return null
        val mode = call.argument<String>("mode") ?: return false
        return LabCrashReceiver.trigger(context, mode)
    }
}
