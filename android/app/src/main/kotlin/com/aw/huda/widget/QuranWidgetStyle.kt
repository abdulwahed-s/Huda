package com.aw.huda.widget

/**
 * One appearance of the Quran widget's colours. The app computes these from
 * its palette (`quran_widget_style.dart`) and syncs them as
 * `quranWidgetColors`; the widget never invents a colour of its own.
 */
data class QuranWidgetColorSet(
    val field: Int,
    val fieldEnd: Int,
    val strapEdge: Int,
    val strapFill: Int,
    val medallion: Int,
    val medallionEnd: Int,
    val rim: Int,
    val cartouche: Int,
    val name: Int,
    val ayah: Int,
    val translation: Int,
    val rosette: Int,
)

object QuranWidgetColors {
    /**
     * Teal before the app's first sync, copied from
     * `QuranWidgetColors.payload(AppColorTheme.teal)`.
     */
    internal const val FALLBACK =
        """{"version":1,"palette":"teal",""" +
            """"light":{"field":"#FFD1DCDB","fieldEnd":"#FFBFD0CE","strapEdge":"#8C806C1E",""" +
            """"strapFill":"#FFDFE6E5","medallion":"#FFF1F3F2","medallionEnd":"#FFF1F3F2",""" +
            """"rim":"#FF806C1E","cartouche":"#FFF1F3F2","name":"#FF806C1E","ayah":"#FF0E3936",""" +
            """"translation":"#B31A1C1B","rosette":"#FF806C1E"},""" +
            """"dark":{"field":"#FF0B2D2B","fieldEnd":"#FF114642","strapEdge":"#9EDECB7C",""" +
            """"strapFill":"#FF0B2D2B","medallion":"#FF265348","medallionEnd":"#FF0B2D2B",""" +
            """"rim":"#FFDECB7C","cartouche":"#FF0B2D2B","name":"#FFDECB7C","ayah":"#FFF7F3EA",""" +
            """"translation":"#B8F7F3EA","rosette":"#FFDECB7C"}}"""

    private val entry = Regex("\"(\\w+)\"\\s*:\\s*\"#([0-9A-Fa-f]{8})\"")

    fun resolve(payload: String?, dark: Boolean): QuranWidgetColorSet =
        payload?.let { parse(it, dark) } ?: parse(FALLBACK, dark)!!

    /** The `light` or `dark` set from a payload, or null when it is unusable. */
    internal fun parse(payload: String, dark: Boolean): QuranWidgetColorSet? {
        val key = if (dark) "dark" else "light"
        val body = Regex("\"$key\"\\s*:\\s*\\{([^}]*)\\}").find(payload)?.groupValues?.get(1)
            ?: return null
        val values = entry.findAll(body).associate { match ->
            match.groupValues[1] to match.groupValues[2].toLong(16).toInt()
        }
        fun c(name: String) = values[name]
        return QuranWidgetColorSet(
            field = c("field") ?: return null,
            fieldEnd = c("fieldEnd") ?: return null,
            strapEdge = c("strapEdge") ?: return null,
            strapFill = c("strapFill") ?: return null,
            medallion = c("medallion") ?: return null,
            medallionEnd = c("medallionEnd") ?: return null,
            rim = c("rim") ?: return null,
            cartouche = c("cartouche") ?: return null,
            name = c("name") ?: return null,
            ayah = c("ayah") ?: return null,
            translation = c("translation") ?: return null,
            rosette = c("rosette") ?: return null,
        )
    }
}

/** Mirrors `QuranWidgetGeometry.cycle` / `patternAt` in quran_widget_style.dart. */
object QuranPatternCycle {
    /**
     * All thirteen patterns, the owner's four favourites twice, never the
     * same one twice running.
     */
    val cycle = intArrayOf(4, 5, 0, 6, 2, 7, 3, 8, 1, 9, 4, 10, 0, 11, 2, 12, 3)

    fun index(position: Int, count: Int): Int {
        var k = position.coerceAtLeast(0) % cycle.size
        if (count > 1 && position == count - 1 && cycle[k] == cycle[0]) {
            k = (k + 1) % cycle.size
        }
        return cycle[k]
    }
}
