package com.aw.huda.prayer

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process

object MiuiPermissions {
    private const val OP_BACKGROUND_START_ACTIVITY = 10021
    private const val OP_SHOW_WHEN_LOCKED = 10020

    val isMiui: Boolean by lazy {
        Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true) &&
            !systemProperty("ro.miui.ui.version.name").isNullOrEmpty()
    }

    fun showOnLockScreen(context: Context) = allowed(context, OP_SHOW_WHEN_LOCKED)

    fun backgroundPopups(context: Context) = allowed(context, OP_BACKGROUND_START_ACTIVITY)

    fun settingsIntent(context: Context): Intent? {
        if (!isMiui) return null
        return listOf("com.miui.permcenter.permissions.PermissionsEditorActivity",
            "com.miui.permcenter.permissions.AppPermissionsEditorActivity")
            .map {
                Intent("miui.intent.action.APP_PERM_EDITOR")
                    .setClassName("com.miui.securitycenter", it)
                    .putExtra("extra_pkgname", context.packageName)
            }
            .firstOrNull { it.resolveActivity(context.packageManager) != null }
    }

    private fun allowed(context: Context, op: Int): Boolean {
        if (!isMiui) return true
        return try {
            val ops = context.getSystemService(AppOpsManager::class.java)
            val check = AppOpsManager::class.java.getMethod("checkOpNoThrow",
                Int::class.javaPrimitiveType, Int::class.javaPrimitiveType, String::class.java)
            check.invoke(ops, op, Process.myUid(), context.packageName) as Int == AppOpsManager.MODE_ALLOWED
        } catch (_: Throwable) {
            true
        }
    }

    private fun systemProperty(name: String): String? = try {
        Class.forName("android.os.SystemProperties").getMethod("get", String::class.java)
            .invoke(null, name) as String?
    } catch (_: Throwable) { null }
}
