package com.aw.huda.widget.prayer

import android.content.Context
import android.os.Build
import com.google.gson.JsonObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * Formats the widget's numbers, times, names and dates the way the app does
 * (`HudaFormat`): the Numerals setting, Huda's own AM/PM words, Jumuʿah on a
 * Friday Dhuhr. Words come from the app's text payload
 * (`PrayerWidgetText.payload` in Dart); before the first sync a small table
 * and the device's formats stand in. Mirrors `PrayerWidgetFormat` (Swift).
 */
internal class PrayerGarlandFormat(context: Context, snapshot: PrayerWidgetSnapshot) {
    private val text: JsonObject? = snapshot.look.text
    private val strings: JsonObject? = text?.objectOrNull("strings")
    private val days: JsonObject? = text?.objectOrNull("days")

    val language: String = PrayerWidgetLocalization.canonical(
        text?.stringOrNull("language") ?: snapshot.effectiveLocale,
    )
    val rtl: Boolean = text?.boolOrNull("rtl") ?: PrayerWidgetLocalization.isRTL(language)
    val use24Hour: Boolean = text?.boolOrNull("use24h") ?: PrayerTimeFormatter.resolveIs24Hour(
        snapshot.timeFormat,
        android.text.format.DateFormat.is24HourFormat(context),
    )
    val digitSystem: String = text?.stringOrNull("digits")
        ?: if (snapshot.useArabicNumeralsForWidget()) "arabicIndic" else "western"
    val timeZone: TimeZone = snapshot.displayTimeZone

    /**
     * Between two parts of a line: the Arabic comma in Arabic script, where a
     * middle dot next to Arabic-Indic digits reads as a zero ("٢ · رجب" as ٢٠).
     */
    val separator: String get() = if (language in setOf("ar", "ur", "fa")) "، " else " · "

    /** Scripts that write small capitals for their eyebrows. */
    val latin: Boolean get() = language !in setOf("ar", "ur", "bn", "fa")

    /** Western digits to the chosen digits; a left-to-right mark keeps Arabic-script numbers in order in LTR text. */
    fun digits(ascii: String): String {
        val set = DIGITS[digitSystem] ?: return ascii
        val mapped = buildString(ascii.length) {
            ascii.forEach { ch -> append(if (ch in '0'..'9') set[ch - '0'] else ch) }
        }
        val marks = (digitSystem == "arabicIndic" || digitSystem == "urdu") &&
                language !in setOf("ar", "ur", "fa", "he")
        return if (marks) ARABIC_NUMBER.replace(mapped) { it.value + "‎" } else mapped
    }

    /** A string sent by the app, or the widget's own table before the first sync. */
    fun string(key: String): String {
        strings?.stringOrNull(key)?.takeIf { it.isNotEmpty() }?.let { return it }
        return FALLBACK[key]?.let { it[language] ?: it["en"] }
            ?: PrayerWidgetLocalization.string(key, language)
    }

    /** [key]'s template with `{time}`/`{prayer}` filled in. */
    fun string(key: String, time: String? = null, prayer: String? = null): String {
        var value = string(key)
        if (time != null) value = value.replace("{time}", time)
        if (prayer != null) value = value.replace("{prayer}", prayer)
        return value
    }

    /** Whether the app sent a line for [key] (`line.*`, `source.*`). */
    fun has(key: String): Boolean = strings?.stringOrNull(key)?.isNotEmpty() == true

    private fun calendar(date: Date) = Calendar.getInstance(timeZone).apply { time = date }

    /** The prayer's name on that day: Jumuʿah for a Friday Dhuhr in the prayer location's zone. */
    fun prayerName(kind: PrayerKind, date: Date): String {
        if (kind == PrayerKind.DHUHR && calendar(date).get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY) {
            return string("jumuah")
        }
        if (strings == null) return PrayerWidgetLocalization.prayerName(kind, language)
        return string(kind.name.lowercase(Locale.ROOT))
    }

    /** The clock and its day period: ("5:10", "PM") or ("17:10", null). */
    fun clockParts(date: Date): Pair<String, String?> {
        val c = calendar(date)
        val hour = c.get(Calendar.HOUR_OF_DAY)
        val minute = c.get(Calendar.MINUTE)
        val mm = if (minute < 10) "0$minute" else "$minute"
        if (use24Hour) return digits("${if (hour < 10) "0" else ""}$hour:$mm") to null
        val twelve = if (hour % 12 == 0) 12 else hour % 12
        return digits("$twelve:$mm") to string(if (hour < 12) "am" else "pm")
    }

    /** Whether this language writes the period before the clock (Turkish). */
    val periodFirst: Boolean
        get() {
            val template = string("timeWithPeriod")
            val t = template.indexOf("{time}")
            val p = template.indexOf("{period}")
            return t >= 0 && p >= 0 && p < t
        }

    /** "17:10", "5:10 PM", "٥:١٠ م", "ÖS 5:10". */
    fun time(date: Date): String {
        val (clock, period) = clockParts(date)
        period ?: return clock
        return string("timeWithPeriod").replace("{time}", clock).replace("{period}", period)
    }

    /** The remaining time without seconds, where the live timer can't go: "1:11". */
    fun duration(millis: Long): String {
        val minutes = ((millis.coerceAtLeast(0L) + 59_999L) / 60_000L)
        val mm = minutes % 60
        return digits("${minutes / 60}:${if (mm < 10) "0" else ""}$mm")
    }

    /**
     * The day's words: weekday, weekdayShort, date ("10 December"),
     * dateShort, day, hijri, hijriShort. Formatted here when the app hasn't
     * sent them (Hijri then by the Umm al-Qura calendar, unadjusted).
     */
    fun day(date: Date): Map<String, String> {
        val c = calendar(date)
        val key = String.format(
            Locale.ROOT, "%04d-%02d-%02d",
            c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH),
        )
        days?.objectOrNull(key)?.let { sent ->
            return sent.entrySet().mapNotNull { (k, v) ->
                v.takeIf { it.isJsonPrimitive }?.asString?.let { k to it }
            }.toMap()
        }
        val locale = Locale.forLanguageTag("$language-u-nu-latn")
        fun format(skeleton: String): String {
            val pattern = android.text.format.DateFormat.getBestDateTimePattern(locale, skeleton)
            return digits(SimpleDateFormat(pattern, locale).apply { timeZone = this@PrayerGarlandFormat.timeZone }.format(date))
        }
        val words = mutableMapOf(
            "weekday" to format("EEEE"),
            "weekdayShort" to format("EEE"),
            "date" to format("dMMMM"),
            "dateShort" to format("dMMM"),
            "day" to digits(c.get(Calendar.DAY_OF_MONTH).toString()),
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            runCatching {
                val uLocale = android.icu.util.ULocale.forLocale(locale)
                val hijri = android.icu.util.IslamicCalendar(
                    android.icu.util.TimeZone.getTimeZone(timeZone.id), uLocale,
                ).apply {
                    calculationType = android.icu.util.IslamicCalendar.CalculationType.ISLAMIC_UMALQURA
                }
                fun islamic(skeleton: String) = digits(
                    android.icu.text.DateFormat.getInstanceForSkeleton(hijri, skeleton, uLocale)
                        .format(date),
                )
                words["hijri"] = islamic("dMMMMy")
                words["hijriShort"] = islamic("dMMMM")
            }
        }
        return words
    }

    companion object {
        private val DIGITS = mapOf(
            "arabicIndic" to "٠١٢٣٤٥٦٧٨٩",
            "urdu" to "۰۱۲۳۴۵۶۷۸۹",
            "bengali" to "০১২৩৪৫৬৭৮৯",
        )
        private val ARABIC_NUMBER =
            Regex("[٠-٩۰-۹]+(?:[:.,٫٬/][٠-٩۰-۹]+)*")

        /** "Jumu'ah" in [language], for surfaces that don't carry the app's words. */
        fun jumuah(language: String): String =
            FALLBACK.getValue("jumuah").let { it[language] ?: it.getValue("en") }

        /** Before the first sync only: the words the app would send. */
        private val FALLBACK: Map<String, Map<String, String>> = mapOf(
            "am" to mapOf("en" to "AM", "ar" to "ص", "ur" to "صبح", "bn" to "AM", "tr" to "ÖÖ"),
            "pm" to mapOf("en" to "PM", "ar" to "م", "ur" to "شام", "bn" to "PM", "tr" to "ÖS"),
            "timeWithPeriod" to mapOf("en" to "{time} {period}", "tr" to "{period} {time}"),
            "jumuah" to mapOf(
                "en" to "Jumu'ah", "ar" to "الجمعة", "tr" to "Cuma", "ur" to "جمعہ", "bn" to "জুমা",
                "ms" to "Jumaat", "ru" to "Джума", "de" to "Dschumu'a", "fr" to "Joumou’a", "es" to "Yumu'a",
            ),
            "atTime" to mapOf("en" to "at {time}", "ar" to "الساعة {time}"),
            "inTime" to mapOf("en" to "in {time}", "ar" to "بعد {time}"),
            "prayerInTime" to mapOf("en" to "{prayer} in {time}", "ar" to "{prayer} بعد {time}"),
            "untilIqamah" to mapOf("en" to "until iqamah", "ar" to "حتى الإقامة"),
            "iqamahInTime" to mapOf("en" to "iqamah in {time}", "ar" to "الإقامة بعد {time}"),
            "middleOfNight" to mapOf("en" to "Middle of the night", "ar" to "منتصف الليل"),
            "lastThird" to mapOf("en" to "Last third", "ar" to "الثلث الأخير"),
            "setTitle" to mapOf("en" to "Set your location", "ar" to "حدد موقعك"),
            "setBody" to mapOf("en" to "Open Huda to show today’s prayer times.", "ar" to "افتح هدى لعرض مواقيت اليوم."),
            "verify" to mapOf("en" to "Location to verify · open Huda", "ar" to "تحقق من الموقع · افتح هدى"),
            "verifyShort" to mapOf("en" to "Location to verify", "ar" to "تحقق من الموقع"),
        )
    }
}

/**
 * Which line from the Qur'an or Sunnah suits this moment (the Mac
 * companion's `lineKey`): null while the sun is rising or when times are
 * missing. Mirrors `PrayerWidgetVoice` (Swift).
 */
internal object PrayerWidgetVoice {
    private const val MINUTE = 60_000L

    fun lineKey(
        now: Date,
        today: PrayerWidgetCalculator.DayTimes?,
        yesterdayMaghrib: Date?,
        tomorrowFajr: Date?,
        iqamahMinutes: Map<String, Int>,
        elapsed: Boolean,
        current: Pair<PrayerKind, Date>?,
        upcoming: Date?,
        friday: Boolean,
    ): String? {
        val t = now.time
        if (!elapsed && upcoming != null && upcoming.time - t <= 10 * MINUTE) return "wudu"
        if (elapsed && current != null) {
            if (t - current.second.time < 4 * MINUTE) return "adhan"
            return if (current.first == PrayerKind.FAJR) "fajrSunnah" else "iqamah"
        }
        today ?: return null
        val fajr = today.fajr?.time ?: return null
        val sunrise = today.sunrise?.time ?: return null
        val dhuhr = today.dhuhr?.time ?: return null
        val asr = today.asr?.time ?: return null
        val maghrib = today.maghrib?.time ?: return null
        val isha = today.isha?.time ?: return null
        fun end(kind: PrayerKind, time: Long) = time + PrayerIqamahWindows.millis(kind, iqamahMinutes)
        fun within(start: Long, stop: Long) = t >= start && t < stop
        if (within(end(PrayerKind.FAJR, fajr), sunrise)) return "morning"
        if (within(sunrise, sunrise + 20 * MINUTE)) return null
        if (within(sunrise + 20 * MINUTE, dhuhr - 45 * MINUTE)) return if (friday) "kahf" else "duha"
        if (within(dhuhr - 45 * MINUTE, dhuhr)) return if (friday) "salawat" else "beforeDhuhr"
        if (within(end(PrayerKind.DHUHR, dhuhr), asr - 45 * MINUTE)) return if (friday) "salawat" else "middle"
        if (within(asr - 45 * MINUTE, asr)) return "beforeAsr"
        if (within(end(PrayerKind.ASR, asr), maghrib)) return if (friday) "fridayHour" else "evening"
        if (within(end(PrayerKind.MAGHRIB, maghrib), isha)) return "afterMaghrib"
        val ishaEnd = end(PrayerKind.ISHA, isha)
        if (within(ishaEnd, ishaEnd + 120 * MINUTE)) return "witr"
        val (start, stop) = when {
            t < fajr -> (yesterdayMaghrib?.time ?: (maghrib - 86_400_000L)) to fajr
            t >= ishaEnd -> maghrib to (tomorrowFajr?.time ?: (fajr + 86_400_000L))
            else -> return null
        }
        val lastThird = stop - (stop - start) / 3
        return if (t >= lastThird) "lastThird" else "kursi"
    }

    /** The moments the line changes, so the widget can redraw then. */
    fun boundaries(
        today: PrayerWidgetCalculator.DayTimes?,
        yesterdayMaghrib: Date?,
        tomorrowFajr: Date?,
        iqamahMinutes: Map<String, Int>,
    ): List<Long> {
        today ?: return emptyList()
        val fajr = today.fajr?.time ?: return emptyList()
        val sunrise = today.sunrise?.time ?: return emptyList()
        val dhuhr = today.dhuhr?.time ?: return emptyList()
        val asr = today.asr?.time ?: return emptyList()
        val maghrib = today.maghrib?.time ?: return emptyList()
        val isha = today.isha?.time ?: return emptyList()
        val points = mutableListOf(sunrise + 20 * MINUTE, dhuhr - 45 * MINUTE, asr - 45 * MINUTE)
        for (time in listOf(fajr, dhuhr, asr, maghrib, isha)) {
            points += time - 10 * MINUTE
            points += time + 4 * MINUTE
        }
        points += isha + PrayerIqamahWindows.millis(PrayerKind.ISHA, iqamahMinutes) + 120 * MINUTE
        yesterdayMaghrib?.let { points += fajr - (fajr - it.time) / 3 }
        tomorrowFajr?.let { points += it.time - (it.time - maghrib) / 3 }
        return points
    }
}

private fun JsonObject.objectOrNull(key: String): JsonObject? =
    get(key)?.takeIf { it.isJsonObject }?.asJsonObject

private fun JsonObject.stringOrNull(key: String): String? =
    get(key)?.takeIf { it.isJsonPrimitive }?.asString

private fun JsonObject.boolOrNull(key: String): Boolean? =
    get(key)?.takeIf { it.isJsonPrimitive && it.asJsonPrimitive.isBoolean }?.asBoolean

/** The widget's Numerals choice; Arabic digits by default only in Arabic. */
internal fun PrayerWidgetSnapshot.useArabicNumeralsForWidget(): Boolean = when (numerals) {
    PrayerWidgetNumerals.ARABIC -> true
    PrayerWidgetNumerals.LATIN -> false
    PrayerWidgetNumerals.AUTO -> effectiveLocale.startsWith("ar")
}
