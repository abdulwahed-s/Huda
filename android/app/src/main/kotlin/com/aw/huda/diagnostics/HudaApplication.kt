package com.aw.huda.diagnostics

import android.app.Application
import android.os.Looper
import com.aw.huda.prayer.HudaPrayerNotificationsPlugin
import com.aw.huda.prayer.PrayerDiagnostics

class HudaApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        val app = this
        HudaPrayerNotificationsPlugin.engineAttachment = DiagnosticsChannel::registerConsent
        try {
            JvmCrashRecorder.install(
                store = { NativeDiagnostics.store(app) },
                mainThread = Looper.getMainLooper().thread,
                facts = { NativeDiagnostics.crashFacts(app) },
                capture = { name, text, generation ->
                    NativeConsent.capture(app, generation) { NativeDiagnostics.store(app)?.write(name, text) }
                },
                generation = { NativeConsent.generation(app) },
            )
        } catch (_: Throwable) {
        }
        try {
            PrayerDiagnostics.sink = NativeHandledRecorder.sink(app)
        } catch (_: Throwable) {
        }
        ExitInfoCollector.scheduleDrain(app)
    }
}
