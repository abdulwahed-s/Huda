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

class LabCrashReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val mode = intent.getStringExtra("mode") ?: return
        runTrigger(context, mode)
    }

    companion object {
        const val TAG = "HudaLabCrash"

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
                    Log.w(TAG, "HUDA_LAB service start refused", error)
                }
                "handled" -> PrayerDiagnostics.report("lab_handled", IllegalStateException("labcrash: handled failure"))
            }
        }
    }
}

class LabCrashService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        throw IllegalStateException("labcrash: service crash")
    }
}
