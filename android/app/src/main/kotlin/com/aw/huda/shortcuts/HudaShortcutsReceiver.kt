package com.aw.huda.shortcuts

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class HudaShortcutsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != HudaShortcuts.ACTION_REFRESH) return
        HudaShortcuts.refresh(context.applicationContext)
    }
}
