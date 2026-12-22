package com.aw.huda.shortcuts

import com.aw.huda.widget.prayer.PrayerKind
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import org.json.JSONObject

/** One app-icon shortcut: its id (what Huda opens), labels and icon. */
internal data class ShortcutLine(
    val id: String,
    val label: String,
    val short: String,
    val icon: String,
)

/** A plain shortcut the app named: its long and short label (launchers show either). */
internal data class ShortcutEntry(
    val id: String,
    val label: String,
    val short: String,
    val icon: String,
)

/**
 * The app's words for the shortcuts (`AppShortcuts` in Dart). Everything
 * that depends on the clock (next prayer, which athkar, Friday, Ramadan) is
 * left as a template and filled in here, at each prayer, so a label is never
 * older than the last prayer time.
 */
internal data class ShortcutSpec(
    val language: String,
    val quran: ShortcutEntry,
    val kahf: ShortcutEntry,
    val prayer: ShortcutEntry,
    /** "Next: {prayer} at {time}". */
    val nextPrayer: String,
    /** The short label, "{prayer} {time}": Samsung's menu shows only this one. */
    val nextPrayerShort: String,
    val athkar: ShortcutEntry,
    val morningAthkar: String,
    val eveningAthkar: String,
    /** Recent listening or the fallback (Tasbih). */
    val slot: ShortcutEntry,
    val ramadan: Ramadan?,
    /** Prayer names before the prayer widget's words reach this phone. */
    val names: Map<String, String>,
) {
    data class Ramadan(
        /** First and last fasting day, "yyyy-MM-dd" in the prayer place's zone. */
        val start: String,
        val end: String,
        /** "Iftar · {time}" and "Suhoor · {time}". */
        val iftar: String,
        val suhoor: String,
    )

    fun fallbackName(kind: PrayerKind, friday: Boolean): String {
        if (kind == PrayerKind.DHUHR && friday) names["jumuah"]?.let { return it }
        return names[kind.name.lowercase(Locale.ROOT)] ?: kind.name.lowercase(Locale.ROOT)
    }

    companion object {
        fun decode(json: String): ShortcutSpec? = runCatching {
            val o = JSONObject(json)
            fun entry(key: String): ShortcutEntry {
                val e = o.getJSONObject(key)
                return ShortcutEntry(
                    id = e.getString("id"),
                    label = e.getString("label"),
                    short = e.optString("short").ifBlank { e.getString("label") },
                    icon = e.getString("icon"),
                )
            }
            val names = o.optJSONObject("names")?.let { n ->
                n.keys().asSequence().associateWith { n.getString(it) }
            }.orEmpty()
            ShortcutSpec(
                language = o.getString("language"),
                quran = entry("quran"),
                kahf = entry("kahf"),
                prayer = entry("prayer"),
                nextPrayer = o.getString("nextPrayer"),
                nextPrayerShort = o.optString("nextPrayerShort").ifBlank { "{prayer} {time}" },
                athkar = entry("athkar"),
                morningAthkar = o.getString("morningAthkar"),
                eveningAthkar = o.getString("eveningAthkar"),
                slot = entry("slot"),
                ramadan = o.optJSONObject("ramadan")?.let { r ->
                    Ramadan(
                        start = r.getString("start"),
                        end = r.getString("end"),
                        iftar = r.getString("iftar"),
                        suhoor = r.getString("suhoor"),
                    )
                },
                names = names,
            )
        }.getOrNull()
    }
}

internal object ShortcutComposer {
    data class Event(val kind: PrayerKind, val time: Date)

    data class Result(
        val lines: List<ShortcutLine>,
        /** When a label next changes (the next prayer), or null without prayer times. */
        val nextChange: Date?,
    )

    /**
     * The four shortcuts at [now]. [events] is the prayer timeline around
     * now; [name] and [clock] word a prayer and a time the way the app does.
     */
    fun compose(
        spec: ShortcutSpec,
        now: Date,
        events: List<Event>,
        zone: TimeZone,
        name: (PrayerKind, Date) -> String,
        clock: (Date) -> String,
    ): Result {
        val prayers = events.filter { it.kind != PrayerKind.SUNRISE }.sortedBy { it.time }
        val previous = prayers.lastOrNull { !it.time.after(now) }
        val next = prayers.firstOrNull { it.time.after(now) }

        fun day(date: Date): Calendar = Calendar.getInstance(zone).apply { time = date }
        fun key(date: Date): String = day(date).let {
            String.format(
                Locale.ROOT, "%04d-%02d-%02d",
                it.get(Calendar.YEAR), it.get(Calendar.MONTH) + 1, it.get(Calendar.DAY_OF_MONTH),
            )
        }

        // Friday from Fajr to Maghrib: Al-Kahf takes the Quran's place.
        val kahfDay = previous != null &&
            previous.kind in setOf(PrayerKind.FAJR, PrayerKind.DHUHR, PrayerKind.ASR) &&
            day(previous.time).get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY &&
            key(previous.time) == key(now)
        val quran = if (kahfDay) spec.kahf else spec.quran

        // Launchers show either label (Samsung's menu: the short one), so both
        // carry the live words.
        val prayer = if (next != null) {
            fun fill(template: String) = template
                .replace("{prayer}", name(next.kind, next.time))
                .replace("{time}", clock(next.time))
            spec.prayer.copy(label = fill(spec.nextPrayer), short = fill(spec.nextPrayerShort))
        } else {
            spec.prayer
        }

        // Morning athkar from Fajr to Dhuhr, evening from Asr to Isha.
        val athkar = when (previous?.kind) {
            PrayerKind.FAJR -> spec.athkar.copy(label = spec.morningAthkar, short = spec.morningAthkar)
            PrayerKind.ASR, PrayerKind.MAGHRIB ->
                spec.athkar.copy(label = spec.eveningAthkar, short = spec.eveningAthkar)
            else -> spec.athkar
        }

        // In Ramadan: iftar until Maghrib, then the coming suhoor (until Fajr).
        val ramadan = spec.ramadan?.let { r ->
            val upcoming = prayers.firstOrNull {
                it.time.after(now) && (it.kind == PrayerKind.MAGHRIB || it.kind == PrayerKind.FAJR)
            } ?: return@let null
            val fastDay = key(upcoming.time)
            if (fastDay < r.start || fastDay > r.end) return@let null
            val template = if (upcoming.kind == PrayerKind.MAGHRIB) r.iftar else r.suhoor
            val words = template.replace("{time}", clock(upcoming.time))
            ShortcutEntry(id = "ramadan", label = words, short = words, icon = "ramadan")
        }
        val slot = ramadan ?: spec.slot

        val lines = listOf(quran, prayer, athkar, slot).map {
            ShortcutLine(id = it.id, label = it.label, short = it.short, icon = it.icon)
        }
        return Result(lines, next?.time)
    }
}
