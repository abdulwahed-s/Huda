package com.aw.huda.icon

import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.drawable.AdaptiveIconDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.RequiresApi
import com.aw.huda.shortcuts.HudaShortcuts

internal object HudaAppIcon {
    private const val TAG = "HudaAppIcon"
    private const val PREFS = "huda_app_icon"
    private const val K_ICON = "icon"
    private const val DEFAULT = "huda"

    private const val DELAY_MILLIS = 900L

    private val entries = mapOf(DEFAULT to "com.aw.huda.MainActivity") + listOf(
        "teal", "green", "blue", "indigo", "purple", "pink", "red", "orange", "gold", "brown",
        "maroon", "olive", "petrol", "silver",
    ).associateWith { "com.aw.huda.icon." + it.replaceFirstChar(Char::uppercase) }

    private val main = Handler(Looper.getMainLooper())
    private var pending: Runnable? = null

    fun choose(context: Context, icon: String?): Boolean {
        if (icon !in entries) return false
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(K_ICON, icon).apply()
        return true
    }

    fun onShown() {
        pending?.let(main::removeCallbacks)
        pending = null
    }

    fun onHidden(context: Context) {
        onShown()
        if (changes(context, chosen(context)).isEmpty()) return
        pending = Runnable {
            pending = null
            if (!isBusy(context)) apply(context, chosen(context))
        }.also { main.postDelayed(it, DELAY_MILLIS) }
    }

    fun shown(context: Context): String = entries.keys.firstOrNull {
        it != DEFAULT && context.packageManager.getComponentEnabledSetting(component(context, it)) ==
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    } ?: DEFAULT

    @RequiresApi(Build.VERSION_CODES.O)
    fun ground(context: Context): Drawable? {
        val entry = component(context, shown(context).takeIf { it != DEFAULT } ?: return null)
        val icon = context.packageManager.getActivityInfo(entry, 0).iconResource
        return (context.getDrawable(icon) as? AdaptiveIconDrawable)?.background
    }

    private fun chosen(context: Context): String =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(K_ICON, null)
            ?.takeIf(entries::containsKey) ?: DEFAULT

    private fun component(context: Context, icon: String) = ComponentName(context, entries.getValue(icon))

    private fun changes(context: Context, icon: String): Map<ComponentName, Int> =
        (listOf(icon) + (entries.keys - icon)).associate {
            component(context, it) to when {
                it == icon && it == DEFAULT -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                it == icon -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                it == DEFAULT -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                else -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
            }
        }.filter { (name, state) -> context.packageManager.getComponentEnabledSetting(name) != state }

    @Suppress("DEPRECATION")
    private fun isBusy(context: Context): Boolean = runCatching {
        val manager = context.getSystemService(ActivityManager::class.java)
        manager.getRunningServices(Int.MAX_VALUE).any { it.foreground } ||
            manager.appTasks.any { it.taskInfo?.topActivity?.packageName?.equals(context.packageName) == false }
    }.getOrDefault(true)

    private fun apply(context: Context, icon: String) {
        val packages = context.packageManager
        val states = changes(context, icon)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packages.setComponentEnabledSettings(
                    states.map { (name, state) ->
                        PackageManager.ComponentEnabledSetting(name, state, PackageManager.DONT_KILL_APP)
                    },
                )
            } else {
                for ((name, state) in states) {
                    packages.setComponentEnabledSetting(name, state, PackageManager.DONT_KILL_APP)
                }
            }
            HudaShortcuts.onIconChanged(context)
        } catch (error: Exception) {
            Log.w(TAG, "Changing the app icon failed", error)
        }
    }
}
