package com.ryanheise.audioservice

import android.content.Context

/**
 * Keeps the Quran player's notification in the app's palette. audio_service
 * takes its colour once, when it starts; this changes the stored one and the
 * running service's, which wears it from its next update (play, pause, the
 * next surah). In audio_service's own package because the running service is
 * package-private there.
 */
object QuranPlayerAccent {
    fun set(context: Context, color: Int) {
        val config = AudioServiceConfig(context)
        if (config.androidNotificationChannelId == null || config.notificationColor == color) return
        config.notificationColor = color
        config.save()
        AudioService.instance?.configure(config)
    }
}
