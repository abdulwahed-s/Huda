package com.aw.huda.prayer

import android.content.Context
import android.content.Intent

/**
 * The launcher's intent for this app, aimed at the activity itself. The
 * launcher entry can be an alias that changes with the app icon, and a
 * notification posted before the change must still open the app. Null before
 * the first unlock, when Android hides the ordinary launcher.
 */
fun Context.openAppIntent(): Intent? {
    val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
    val target = intent.component?.let {
        runCatching { packageManager.getActivityInfo(it, 0).targetActivity }.getOrNull()
    }
    return if (target == null) intent else intent.setClassName(packageName, target)
}
