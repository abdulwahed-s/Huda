package com.ryanheise.audioservice

import android.content.Context

object QuranPlayerAccent {
    fun set(context: Context, color: Int) {
        val config = AudioServiceConfig(context)
        if (config.androidNotificationChannelId == null || config.notificationColor == color) return
        config.notificationColor = color
        config.save()
        AudioService.instance?.configure(config)
    }
}
