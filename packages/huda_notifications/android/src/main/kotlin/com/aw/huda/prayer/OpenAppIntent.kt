package com.aw.huda.prayer

import android.content.Context
import android.content.Intent

fun Context.openAppIntent(): Intent? {
    val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
    val target = intent.component?.let {
        runCatching { packageManager.getActivityInfo(it, 0).targetActivity }.getOrNull()
    }
    return if (target == null) intent else intent.setClassName(packageName, target)
}
