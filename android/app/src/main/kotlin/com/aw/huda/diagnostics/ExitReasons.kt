package com.aw.huda.diagnostics

/**
 * `ApplicationExitInfo` reason → what the pipeline does with it (plan section
 * 4.2). The numbers are the SDK constants (checked against android-37
 * `android.jar`), so this stays testable on the plain JVM.
 */
internal object ExitReasons {
    const val UNKNOWN = 0
    const val EXIT_SELF = 1
    const val SIGNALED = 2
    const val LOW_MEMORY = 3
    const val CRASH = 4
    const val CRASH_NATIVE = 5
    const val ANR = 6
    const val INITIALIZATION_FAILURE = 7
    const val PERMISSION_CHANGE = 8
    const val EXCESSIVE_RESOURCE_USAGE = 9
    const val USER_REQUESTED = 10
    const val USER_STOPPED = 11
    const val DEPENDENCY_DIED = 12
    const val OTHER = 13
    const val FREEZER = 14
    const val PACKAGE_STATE_CHANGE = 15
    const val PACKAGE_UPDATED = 16

    /** `ActivityManager.RunningAppProcessInfo.IMPORTANCE_PERCEPTIBLE`. */
    const val IMPORTANCE_PERCEPTIBLE = 230

    sealed class Disposition {
        /** Becomes one event of [kind]. */
        data class Event(val kind: String) : Disposition()

        /** Only counted in the heartbeat's `exit_counts` under [name]. */
        data class Count(val name: String) : Disposition()

        /** No event, no count. */
        object Ignore : Disposition()
    }

    fun name(reason: Int): String = when (reason) {
        UNKNOWN -> "UNKNOWN"
        EXIT_SELF -> "EXIT_SELF"
        SIGNALED -> "SIGNALED"
        LOW_MEMORY -> "LOW_MEMORY"
        CRASH -> "CRASH"
        CRASH_NATIVE -> "CRASH_NATIVE"
        ANR -> "ANR"
        INITIALIZATION_FAILURE -> "INITIALIZATION_FAILURE"
        PERMISSION_CHANGE -> "PERMISSION_CHANGE"
        EXCESSIVE_RESOURCE_USAGE -> "EXCESSIVE_RESOURCE_USAGE"
        USER_REQUESTED -> "USER_REQUESTED"
        USER_STOPPED -> "USER_STOPPED"
        DEPENDENCY_DIED -> "DEPENDENCY_DIED"
        OTHER -> "OTHER"
        FREEZER -> "FREEZER"
        PACKAGE_STATE_CHANGE -> "PACKAGE_STATE_CHANGE"
        PACKAGE_UPDATED -> "PACKAGE_UPDATED"
        else -> "REASON_$reason"
    }

    /**
     * FOREGROUND (100), FOREGROUND_SERVICE (125), VISIBLE (200), PERCEPTIBLE
     * (230): the person saw or heard the process (adhan and Quran audio run as
     * a foreground service).
     */
    fun userPerceptible(importance: Int): Boolean = importance in PERCEPTIBLE_SET

    private val PERCEPTIBLE_SET = setOf(100, 125, 200, 230)

    fun classify(reason: Int, importance: Int): Disposition = when (reason) {
        CRASH -> Disposition.Event("jvm_crash")
        CRASH_NATIVE -> Disposition.Event("native_crash")
        ANR -> Disposition.Event("anr")
        // A foreground OOM is a crash to the person; background LMK kills are
        // routine and only counted.
        LOW_MEMORY ->
            if (importance in 1..IMPORTANCE_PERCEPTIBLE) Disposition.Event("oom")
            else Disposition.Count("LOW_MEMORY_bg")
        SIGNALED -> Disposition.Count("SIGNALED")
        INITIALIZATION_FAILURE, EXCESSIVE_RESOURCE_USAGE, DEPENDENCY_DIED -> Disposition.Event("abnormal_exit")
        UNKNOWN, EXIT_SELF, PERMISSION_CHANGE, USER_REQUESTED, USER_STOPPED, OTHER, FREEZER,
        PACKAGE_STATE_CHANGE, PACKAGE_UPDATED -> Disposition.Ignore
        // A reason newer than this code: counted, so it shows up without
        // flooding the issue list.
        else -> Disposition.Count(name(reason))
    }

    /** Fatal for the crash-loop rule (plan Phase 4 item 9). */
    fun isFatalEvent(reason: Int, importance: Int): Boolean {
        val kind = (classify(reason, importance) as? Disposition.Event)?.kind ?: return false
        return kind != "abnormal_exit"
    }
}
