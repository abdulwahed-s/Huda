package com.aw.huda.lab

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.system.OsConstants
import android.util.Log
import com.aw.huda.prayer.PrayerDiagnostics

/**
 * Crash-reporting lab triggers (plan Phase 4 item 11). This source set only
 * compiles into `*Profile` builds, so release builds contain none of it.
 *
 * Only the shell can send it (the receiver requires `android.permission.DUMP`):
 *
 *     adb shell am broadcast -n com.aw.huda/.lab.LabCrashReceiver --es mode <mode>
 *
 * Modes: `jvm_main`, `jvm_bg`, `native` (`SIGSEGV` via `sendSignal`), `anr`
 * (blocks the receiver's main thread for 25 s; send it with
 * `-f 0x10000000` so the 10 s foreground-broadcast timeout applies),
 * `service` (a direct-boot-aware service throws in `onStartCommand`),
 * `handled` (one `PrayerDiagnostics` record).
 */
class LabCrashReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val mode = intent.getStringExtra("mode") ?: return
        runTrigger(context, mode)
    }

    companion object {
        const val TAG = "HudaLabCrash"

        /** The receiver and the in-app Profile diagnostics channel share these triggers. */
        fun trigger(context: Context, mode: String): Boolean {
            if (mode !in setOf("jvm_main", "jvm_bg", "native", "anr", "service", "handled")) return false
            return Handler(Looper.getMainLooper()).post { runTrigger(context, mode) }
        }

        private fun runTrigger(context: Context, mode: String) {
            Log.w(TAG, "HUDA_LAB trigger: $mode")
            val main = Handler(Looper.getMainLooper())
            when (mode) {
                "jvm_main" -> main.post { throw IllegalStateException("labcrash: JVM main-thread crash") }
                "jvm_bg" -> Thread({ throw IllegalStateException("labcrash: JVM background-thread crash") }, "huda-lab-worker").start()
                "native" -> main.postDelayed({ Process.sendSignal(Process.myPid(), OsConstants.SIGSEGV) }, 200)
                "anr" -> Thread.sleep(25_000)
                "service" -> try {
                    context.startService(Intent(context, LabCrashService::class.java))
                } catch (error: IllegalStateException) {
                    // Background start limits: allow-list the app first
                    // (`adb shell cmd deviceidle whitelist +com.aw.huda`).
                    Log.w(TAG, "HUDA_LAB service start refused", error)
                }
                "handled" -> PrayerDiagnostics.report("lab_handled", IllegalStateException("labcrash: handled failure"))
            }
        }
    }
}

/** Throws as soon as it starts (the direct-boot crash scenario). */
class LabCrashService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        throw IllegalStateException("labcrash: service crash")
    }
}
