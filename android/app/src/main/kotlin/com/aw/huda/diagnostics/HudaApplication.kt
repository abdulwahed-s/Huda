package com.aw.huda.diagnostics

import android.app.Application
import android.os.Looper
import com.aw.huda.prayer.HudaPrayerNotificationsPlugin
import com.aw.huda.prayer.PrayerDiagnostics

/**
 * The app's `Application` (plan Phase 4 item 1). The merged manifest's
 * `${applicationName}` resolved to `android.app.Application` (spike S3), so
 * this extends it directly.
 *
 * `onCreate` runs in every process start, including background-only ones
 * (widgets, WorkManager, tile, alarm receivers) and **before the first unlock**
 * (the plugin's direct-boot-aware adhan receivers and service). So it does
 * three cheap things and touches no credential-encrypted storage:
 * 1. wraps the JVM uncaught-exception handler (no I/O until a crash),
 * 2. sets the `PrayerDiagnostics` sink (writes happen on a background thread),
 * 3. starts the throttled exit-record drain on a low-priority thread.
 */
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
