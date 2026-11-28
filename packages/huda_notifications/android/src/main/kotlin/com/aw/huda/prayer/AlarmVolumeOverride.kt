package com.aw.huda.prayer

import android.content.Context
import android.media.AudioManager

internal object AlarmVolumeOverride {
    private const val FILE = "huda_alarm_volume_override"
    private const val ORIGINAL = "original"
    private const val RAISED = "raised"
    private const val STREAM = AudioManager.STREAM_ALARM

    private fun prefs(context: Context) = context.createDeviceProtectedStorageContext()
        .getSharedPreferences(FILE, Context.MODE_PRIVATE)

    /** Raises the Alarm volume to full. Returns whether it is now full. */
    fun raise(context: Context): Boolean {
        val audio = context.getSystemService(AudioManager::class.java) ?: return false
        if (audio.isVolumeFixed) return false
        val max = audio.getStreamMaxVolume(STREAM)
        val current = audio.getStreamVolume(STREAM)
        val prefs = prefs(context)
        val saved = prefs.contains(ORIGINAL)
        if (current >= max && !saved) return true
        // A record left by an earlier session holds the user's level, not a raised one.
        val original = if (saved) prefs.getInt(ORIGINAL, current) else current
        if (!prefs.edit().putInt(ORIGINAL, original).putInt(RAISED, max).commit()) return false
        return try {
            audio.setStreamVolume(STREAM, max, 0)
            audio.getStreamVolume(STREAM) >= max
        } catch (_: SecurityException) {
            // Some phones refuse volume changes during Do Not Disturb.
            prefs.edit().clear().commit()
            false
        }
    }

    /** Puts back the level saved by [raise]. */
    fun restore(context: Context) = restore(context, onlyIfUnchanged = false)

    /**
     * After a killed session: restores only if the volume is still the raised
     * level, so a change the user made since is kept.
     */
    fun recover(context: Context) = restore(context, onlyIfUnchanged = true)

    private fun restore(context: Context, onlyIfUnchanged: Boolean) {
        val prefs = prefs(context)
        if (!prefs.contains(ORIGINAL)) return
        runCatching {
            val audio = context.getSystemService(AudioManager::class.java)
            if (!onlyIfUnchanged || audio.getStreamVolume(STREAM) == prefs.getInt(RAISED, -1)) {
                audio.setStreamVolume(STREAM, prefs.getInt(ORIGINAL, 0), 0)
            }
        }
        prefs.edit().clear().commit()
    }
}
