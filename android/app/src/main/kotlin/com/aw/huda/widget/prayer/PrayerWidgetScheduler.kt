package com.aw.huda.widget.prayer

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.aw.huda.widget.lockscreen.PrayerWidgetPresence
import com.aw.huda.widget.lockscreen.SamsungLockWidgetRegistry
import java.util.Date

internal enum class PrayerAlarmPrecision { EXACT_IDLE, INEXACT_IDLE, NONE }

internal data class PrayerAlarmScheduleResult(
    val scheduled: Boolean,
    val triggerAtMillis: Long?,
    val precision: PrayerAlarmPrecision,
    val error: String? = null,
)

internal object PrayerWidgetScheduler {
    private const val TAG = "PrayerWidgetScheduler"
    private const val REQUEST_CODE = 0xA01
    private const val LEGACY_REQUEST_CODE_MINUTE_TICK = 0xA02
    private const val REDRAW_REQUEST_CODE = 0xA03
    internal const val EXTRA_EXPECTED_TRIGGER = "expectedTriggerAtMillis"
    internal const val EXTRA_SETTINGS_REVISION = "settingsRevision"

    fun scheduleNext(
        context: Context,
        now: Date = Date(),
        snapshot: PrayerWidgetSnapshot = PrayerWidgetRepository.readSnapshot(context),
        presence: PrayerWidgetPresence = SamsungLockWidgetRegistry.prayers(context).presence,
        events: List<PrayerWidgetCalculator.PrayerEvent>? = null,
    ): PrayerAlarmScheduleResult {
        return try {
            val target = computeTargetTimeMillis(snapshot, now, presence, events) ?: run {
                cancel(context)
                Log.d(TAG, "No future prayer-state transition; alarm cancelled")
                return PrayerAlarmScheduleResult(false, null, PrayerAlarmPrecision.NONE)
            }
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = buildPendingIntent(context, target, snapshot.revision)
            am.cancel(pi)
            val precision = scheduleAt(am, target, pi)
            PrayerWidgetReliabilityManager.scheduleTransitionSafetyNet(context, target)
            Log.i(
                TAG,
                "Scheduled revision=${snapshot.revision} transition=$target precision=$precision",
            )
            PrayerAlarmScheduleResult(true, target, precision)
        } catch (e: Exception) {
            Log.e(TAG, "scheduleNext failed", e)
            PrayerAlarmScheduleResult(
                scheduled = false,
                triggerAtMillis = null,
                precision = PrayerAlarmPrecision.NONE,
                error = e.message ?: e.javaClass.simpleName,
            )
        }
    }

    fun cancel(context: Context) {
        runCatching {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(buildPendingIntent(context, 0L, 0L))
            am.cancel(buildLegacyMinutePendingIntent(context))
            am.cancel(buildPendingIntent(context, 0L, 0L, REDRAW_REQUEST_CODE))
        }.onFailure { Log.w(TAG, "Alarm cancellation failed", it) }
        PrayerWidgetReliabilityManager.cancelTransitionSafetyNet(context)
    }

    /**
     * The garland's next bloom step or line change: cosmetic, so it waits
     * for the device to wake rather than waking it. [atMillis] null clears it.
     */
    fun scheduleRedraw(context: Context, atMillis: Long?) {
        runCatching {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = buildPendingIntent(context, atMillis ?: 0L, 0L, REDRAW_REQUEST_CODE)
            am.cancel(pi)
            if (atMillis != null) am.set(AlarmManager.RTC, atMillis, pi)
        }.onFailure { Log.w(TAG, "Redraw alarm failed", it) }
    }

    fun ensureAlarmsActive(context: Context): PrayerAlarmScheduleResult = scheduleNext(context)

    @Deprecated("The launcher Chronometer makes per-minute process wakeups unnecessary")
    fun scheduleMinuteTick(context: Context) {
        cancelLegacyMinuteTick(context)
    }

    fun cancelMinuteTick(context: Context) = cancelLegacyMinuteTick(context)

    fun logDelivery(intent: Intent, nowMillis: Long = System.currentTimeMillis()) {
        val expected = intent.getLongExtra(EXTRA_EXPECTED_TRIGGER, 0L)
        if (expected <= 0L) return
        val lateness = (nowMillis - expected).coerceAtLeast(0L)
        val revision = intent.getLongExtra(EXTRA_SETTINGS_REVISION, 0L)
        val level = if (lateness >= 60_000L) Log.WARN else Log.INFO
        Log.println(
            level,
            TAG,
            "Transition delivered revision=$revision latenessMs=$lateness expected=$expected",
        )
    }

    internal fun computeTargetTimeMillis(
        snapshot: PrayerWidgetSnapshot,
        now: Date,
        presence: PrayerWidgetPresence = PrayerWidgetPresence(home = 1),
        events: List<PrayerWidgetCalculator.PrayerEvent>? = null,
    ): Long? {
        if (presence.count == 0) return null
        val timeline = events ?: PrayerWidgetCalculator.eventTimeline(snapshot, now)
        val homeTransition = if (presence.hasHome || presence.hasLock)
            PrayerWidgetMomentResolver.resolve(now, timeline, snapshot.iqamahMinutes)?.stateEnd?.time else null
        val lockTransition = if (presence.hasHome || presence.hasLock)
            timeline.firstOrNull { it.time.after(now) }?.time?.time else null
        return listOfNotNull(homeTransition, lockTransition).filter { it > now.time }.minOrNull()
    }

    internal fun desiredPrecision(
        sdkInt: Int,
        exactAlarmAccess: Boolean,
    ): PrayerAlarmPrecision = if (sdkInt < Build.VERSION_CODES.S || exactAlarmAccess) {
        PrayerAlarmPrecision.EXACT_IDLE
    } else {
        PrayerAlarmPrecision.INEXACT_IDLE
    }

    internal fun scheduleAt(
        alarmManager: AlarmManager,
        triggerAtMillis: Long,
        pendingIntent: PendingIntent,
    ): PrayerAlarmPrecision {
        return if (desiredPrecision(
                Build.VERSION.SDK_INT,
                Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                        alarmManager.canScheduleExactAlarms(),
            ) == PrayerAlarmPrecision.EXACT_IDLE
        ) {
            try {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent,
                )
                PrayerAlarmPrecision.EXACT_IDLE
            } catch (security: SecurityException) {
                Log.w(
                    TAG,
                    "Exact alarm access changed while scheduling; using inexact idle",
                    security
                )
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent,
                )
                PrayerAlarmPrecision.INEXACT_IDLE
            }
        } else {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent,
            )
            PrayerAlarmPrecision.INEXACT_IDLE
        }
    }

    private fun buildPendingIntent(
        context: Context,
        expectedTrigger: Long,
        revision: Long,
        requestCode: Int = REQUEST_CODE,
    ): PendingIntent {
        val intent = Intent(ACTION_PRAYER_WIDGET_UPDATE).apply {
            component = ComponentName(context, PrayerWidgetReceiver::class.java)
            putExtra(EXTRA_EXPECTED_TRIGGER, expectedTrigger)
            putExtra(EXTRA_SETTINGS_REVISION, revision)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_IMMUTABLE
                } else 0
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun buildLegacyMinutePendingIntent(context: Context): PendingIntent {
        val intent = Intent(ACTION_PRAYER_WIDGET_MINUTE_TICK).apply {
            component = ComponentName(context, PrayerWidgetReceiver::class.java)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_IMMUTABLE
                } else 0
        return PendingIntent.getBroadcast(
            context,
            LEGACY_REQUEST_CODE_MINUTE_TICK,
            intent,
            flags,
        )
    }

    private fun cancelLegacyMinuteTick(context: Context) {
        runCatching {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(buildLegacyMinutePendingIntent(context))
        }.onFailure { Log.w(TAG, "Legacy minute alarm cancellation failed", it) }
    }
}
