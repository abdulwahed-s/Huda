package com.aw.huda.miqaat

import org.json.JSONObject

/**
 * How Huda's native screens look and speak: the Miqaat lock screen, and the
 * palette's tone for the countdown, video and Quran player notifications. Sent by Huda
 * (`NativeMiqaatLook` in Flutter) from the palette, Pure black, language,
 * Numerals and Time format. Until Huda sends one, the screen uses Huda's
 * default palette and the phone's language ([fallback] strings).
 */
internal class MiqaatLockLook private constructor(private val json: JSONObject?) {
    data class Colors(val top: Int, val mid: Int, val bottom: Int, val glow: Int, val glowHi: Int,
        val lit: Int, val litEnd: Int, val ink: Int, val gilt: Int, val wood: Int)

    private val strings = json?.optJSONObject("strings")
    val colors: Colors = json?.optJSONObject("colors")?.let { parseColors(it) } ?: fallbackColors
    val language: String? = json?.optString("language")?.takeIf { it.isNotEmpty() }
    val digits: String = json?.optString("digits")?.takeIf { it in zeros } ?: "western"
    val use24h: Boolean? = json?.takeIf { it.has("use24h") && !it.isNull("use24h") }?.optBoolean("use24h")
    val rtl get() = language in setOf("ar", "ur", "fa", "he")

    /**
     * The one tone of Huda's notifications: the palette's light shade on a
     * dark phone, its lit tone on a light one (teal's before the first sync).
     */
    fun notice(night: Boolean): Int = json?.optJSONObject("notice")
        ?.optString(if (night) "dark" else "light")?.let { color(it) }
        ?: if (json == null) (if (night) FALLBACK_NOTICE_NIGHT else FALLBACK_NOTICE_DAY)
        else if (night) colors.gilt else colors.lit

    /** The string Huda sent, or null to use the app's own resources. */
    fun string(key: String): String? = strings?.optString(key)?.takeIf { it.isNotEmpty() }

    fun digits(text: String): String {
        val zero = zeros[digits] ?: '0'
        if (zero == '0') return text
        return buildString(text.length) { text.forEach { append(if (it in '0'..'9') zero + (it - '0') else it) } }
    }

    /** "6:00 AM", "٦:٠٠ ص", "ÖÖ 6:00" or "06:00", from minutes after midnight. */
    fun clock(minutes: Int, device24h: Boolean, am: String, pm: String, pattern: String): String {
        val hour = minutes / 60 % 24
        val minute = (minutes % 60).toString().padStart(2, '0')
        if (use24h ?: device24h) return digits("${hour.toString().padStart(2, '0')}:$minute")
        val h12 = if (hour % 12 == 0) 12 else hour % 12
        return (string("timeWithPeriod") ?: pattern)
            .replace("{time}", digits("$h12:$minute"))
            .replace("{period}", if (hour < 12) string("am") ?: am else string("pm") ?: pm)
    }

    companion object {
        const val KEY = "look"
        private val zeros = mapOf("western" to '0', "arabicIndic" to '٠', "urdu" to '۰', "bengali" to '০')

        private val FALLBACK_NOTICE_NIGHT = 0xFF9AD1CB.toInt()
        private val FALLBACK_NOTICE_DAY = 0xFF165A56.toInt()

        /** Huda's default palette (teal), as `NativeMiqaatLook` derives it. */
        val fallbackColors = Colors(0xFF051413.toInt(), 0xFF071D1C.toInt(), 0xFF092724.toInt(), 0xFFADB376.toInt(),
            0xFFC7C99F.toInt(), 0xFF1A6B65.toInt(), 0xFF165954.toInt(), 0xFFF7F3EA.toInt(), 0xFFDECB7C.toInt(),
            0xFF092422.toInt())

        fun color(value: String?): Int? {
            val hex = value?.removePrefix("#") ?: return null
            return when (hex.length) {
                8 -> hex.toLongOrNull(16)?.toInt()
                6 -> hex.toLongOrNull(16)?.let { (it or 0xFF000000L).toInt() }
                else -> null
            }
        }
        private fun parseColors(o: JSONObject): Colors? {
            val keys = listOf("top", "mid", "bottom", "glow", "glowHi", "lit", "litEnd", "ink", "gilt", "wood")
            val v = keys.map { color(o.optString(it)) ?: return null }
            return Colors(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9])
        }

        /** Only a readable version-1 look with every colour is kept. */
        fun validate(raw: String): Boolean = runCatching {
            val json = JSONObject(raw)
            json.optInt("version") == 1 && json.optJSONObject("colors")?.let { parseColors(it) } != null
        }.getOrDefault(false)

        /** [notice] of the stored look for the phone's shade as it is now. */
        fun notice(context: android.content.Context): Int = stored(context).notice(isNight(context))

        fun isNight(context: android.content.Context): Boolean =
            context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
                android.content.res.Configuration.UI_MODE_NIGHT_YES

        /** The look Huda last sent (the app's palette, words and Numerals). */
        fun stored(context: android.content.Context) = parse(
            context.getSharedPreferences(MiqaatLockAccessibilityService.PREFS_NAME, android.content.Context.MODE_PRIVATE)
                .getString(KEY, null),
        )

        fun parse(raw: String?) = MiqaatLockLook(raw?.takeIf { it.isNotBlank() }?.let { runCatching { JSONObject(it) }.getOrNull() }
            ?.takeIf { it.optInt("version") == 1 })
    }
}

/**
 * Minutes spent in Huda during a window, as the app last reported them
 * (when Huda goes to the background). Read when a limited app opens.
 */
internal data class MiqaatProgress(val slotId: String, val seconds: Int, val goalMinutes: Int, val completed: Boolean, val date: String) {
    fun toJson() = JSONObject().put("slot", slotId).put("seconds", seconds).put("goal", goalMinutes)
        .put("completed", completed).put("date", date).toString()
    companion object {
        const val KEY = "session_progress"
        fun parse(raw: String?): MiqaatProgress? = runCatching {
            val o = JSONObject(raw ?: return null)
            MiqaatProgress(o.getString("slot"), o.getInt("seconds"), o.getInt("goal"), o.optBoolean("completed"), o.getString("date"))
        }.getOrNull()
    }
}
