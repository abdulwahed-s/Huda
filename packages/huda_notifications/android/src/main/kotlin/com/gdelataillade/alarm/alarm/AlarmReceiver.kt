package com.gdelataillade.alarm.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.aw.huda.prayer.LegacySahurReceiver

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        LegacySahurReceiver.deliver(context, intent) { pending.finish() }
    }
}
