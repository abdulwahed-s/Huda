package com.aw.huda.prayer

import org.json.JSONObject
import java.time.LocalDate
import java.time.ZonedDateTime
import java.time.chrono.HijrahDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * How the Adhan alarm screen looks and speaks. Huda sends it (`NativeAlarmLook`
 * in Flutter) from the chosen palette, Pure black, Numerals, Time format and
 * language; it's kept in device-protected storage, so it's there before the
 * first unlock. Until Huda has sent one (a fresh install), the screen uses
 * Huda's default palette, the language's own digits and its own words.
 */
internal class AdhanAlarmLook private constructor(private val json: JSONObject?, val language: String) {
    /** The night field, top to bottom; the lantern's light; Stop's lit tone; text and the palette's details. */
    data class Colors(val top: Int, val mid: Int, val bottom: Int, val glow: Int, val glowHi: Int,
        val lit: Int, val litEnd: Int, val ink: Int, val gilt: Int)

    private val strings = json?.optJSONObject("strings")
    private val days = json?.optJSONObject("days")
    private val words = NativeAlarmWords.forLocale(language)

    val colors: Colors = json?.optJSONObject("colors")?.let { parseColors(it) } ?: fallbackColors

    /**
     * The one tone of Huda's notifications: the palette's light shade on a
     * dark phone, its lit tone on a light one. A look sent by an older Huda
     * has none; its light tone serves until the app is next opened.
     */
    fun notice(night: Boolean): Int = json?.optJSONObject("notice")?.let { color(it.optString(if (night) "dark" else "light")) }
        ?: if (json == null) (if (night) FALLBACK_NOTICE_NIGHT else FALLBACK_NOTICE_DAY) else if (night) colors.gilt else colors.lit

    /** western, arabicIndic, urdu or bengali. */
    val digits: String = json?.optString("digits")?.takeIf { it in zeros } ?: when (language) {
        "ar" -> "arabicIndic"; "ur" -> "urdu"; "bn" -> "bengali"; else -> "western"
    }

    /** The app's Time format; null follows the phone. */
    val use24h: Boolean? = json?.takeIf { it.has("use24h") && !it.isNull("use24h") }?.optBoolean("use24h")

    val rtl get() = language in setOf("ar", "ur", "fa", "he")

    private fun string(key: String, fallback: String) = strings?.optString(key)?.takeIf { it.isNotEmpty() } ?: fallback

    /** ASCII digits to the chosen digits. */
    fun digits(text: String): String {
        val zero = zeros[digits] ?: return text
        if (zero == '0') return text
        return buildString(text.length) { text.forEach { append(if (it in '0'..'9') zero + (it - '0') else it) } }
    }

    /** Between a number and its neighbours; a middle dot beside Arabic-script digits reads as zero. */
    val separator get() = if (digits == "arabicIndic" || digits == "urdu") "، " else " · "

    fun prayerName(prayer: String, localDate: String?): String {
        val key = if (NativePrayerStrings.isJumuah(prayer, localDate)) "jumuah" else prayer
        return string(key, NativePrayerStrings.prayerName(language, prayer, localDate))
    }

    /** The clock and its day period (null on the 24-hour clock), and whether the period comes first. */
    data class Clock(val time: String, val period: String?, val periodFirst: Boolean)
    fun clock(at: ZonedDateTime, device24h: Boolean): Clock {
        val h24 = use24h ?: device24h
        val minute = at.minute.toString().padStart(2, '0')
        if (h24) return Clock(digits("${at.hour.toString().padStart(2, '0')}:$minute"), null, false)
        val hour = if (at.hour % 12 == 0) 12 else at.hour % 12
        val pattern = string("timeWithPeriod", words.timeWithPeriod)
        return Clock(digits("$hour:$minute"), string(if (at.hour < 12) "am" else "pm", if (at.hour < 12) words.am else words.pm),
            pattern.indexOf("{period}") in 0 until pattern.indexOf("{time}"))
    }

    /** Weekday, date and Hijri date, e.g. "Friday · 11 December · 21 Jumada al-Thani 1448". */
    fun eyebrow(date: LocalDate): String {
        val sent = days?.optJSONObject(date.toString())
        val locale = Locale.forLanguageTag(language)
        val weekday = sent?.optString("weekday")?.takeIf { it.isNotEmpty() }
            ?: digits(DateTimeFormatter.ofPattern("EEEE", locale).format(date))
        val day = sent?.optString("date")?.takeIf { it.isNotEmpty() }
            ?: digits(toAscii(DateTimeFormatter.ofPattern(android.text.format.DateFormat.getBestDateTimePattern(locale, "dMMMM"), locale).format(date)))
        val hijri = sent?.optString("hijri")?.takeIf { it.isNotEmpty() } ?: runCatching {
            digits(toAscii(DateTimeFormatter.ofPattern("d MMMM y", locale).format(HijrahDate.from(date))))
        }.getOrNull()
        return listOfNotNull(weekday, day, hijri).joinToString(separator)
    }

    /** The adhan's own words: Fajr's "prayer is better than sleep", otherwise "come to prayer". */
    fun call(prayer: String) = if (prayer == "fajr") "الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ" else "حَيَّ عَلَى الصَّلَاةِ"

    /** The call's meaning in the app's language; none in Arabic, where the call already reads. */
    fun callMeaning(prayer: String): String? = if (language == "ar") null else
        if (prayer == "fajr") string("callFajrMeaning", words.callFajrMeaning) else string("callMeaning", words.callMeaning)

    val line get() = string("line", words.line)
    val source get() = digits(toAscii(string("source", words.source)))
    val huda get() = string("huda", words.huda)
    val recordingMissing get() = string("recordingMissing", words.recordingMissing)
    fun left(time: String) = string("timeLeft", words.timeLeft).replace("{time}", time)

    companion object {
        const val KEY = "alarmLook"
        private val zeros = mapOf("western" to '0', "arabicIndic" to '٠', "urdu" to '۰', "bengali" to '০')

        /** Huda's default palette (teal), dark, as `NativeAlarmLook` derives it. */
        val fallbackColors = Colors(0xFF051413.toInt(), 0xFF071D1C.toInt(), 0xFF092724.toInt(), 0xFFADB376.toInt(),
            0xFFC7C99F.toInt(), 0xFF1A6B65.toInt(), 0xFF165954.toInt(), 0xFFF7F3EA.toInt(), 0xFFDECB7C.toInt())

        private val FALLBACK_NOTICE_NIGHT = 0xFF9AD1CB.toInt()
        private val FALLBACK_NOTICE_DAY = 0xFF165A56.toInt()

        private fun color(value: String?): Int? {
            val hex = value?.removePrefix("#") ?: return null
            return when (hex.length) {
                8 -> hex.toLongOrNull(16)?.toInt()
                6 -> hex.toLongOrNull(16)?.let { (it or 0xFF000000L).toInt() }
                else -> null
            }
        }
        private fun parseColors(o: JSONObject): Colors? {
            val keys = listOf("top", "mid", "bottom", "glow", "glowHi", "lit", "litEnd", "ink", "gilt")
            val values = keys.map { color(o.optString(it)) ?: return null }
            return Colors(values[0], values[1], values[2], values[3], values[4], values[5], values[6], values[7], values[8])
        }
        fun toAscii(text: String) = buildString(text.length) {
            text.forEach { c ->
                append(when (c) { in '٠'..'٩' -> '0' + (c - '٠'); in '۰'..'۹' -> '0' + (c - '۰'); in '০'..'৯' -> '0' + (c - '০'); else -> c })
            }
        }

        /** Validates what Huda sends; the screen never trusts a payload it can't read. */
        fun validate(raw: String): String {
            require(raw.length <= 256_000) { "invalidLook" }
            val json = runCatching { JSONObject(raw) }.getOrNull() ?: error("invalidLook")
            require(json.optInt("version") == 1) { "invalidLook" }
            require(json.optJSONObject("colors")?.let { parseColors(it) } != null) { "invalidLook" }
            return raw
        }

        /**
         * The look for [locale] (the session's language). A look sent for another
         * language (the app's language changed since) keeps its colours and
         * numerals, but the words come from the screen's own tables.
         */
        fun parse(raw: String?, locale: String): AdhanAlarmLook {
            val language = locale.substringBefore('-').substringBefore('_')
            val json = raw?.takeIf { it.isNotBlank() }?.let { runCatching { JSONObject(it) }.getOrNull() }
                ?.takeIf { it.optInt("version") == 1 }
            if (json != null && json.optString("language") != language) {
                json.remove("strings"); json.remove("days")
            }
            return AdhanAlarmLook(json, language)
        }
    }
}

/** The alarm screen's words before Huda has sent its own (and before the first unlock). */
internal data class NativeAlarmWords(val am: String, val pm: String, val timeWithPeriod: String, val huda: String,
    val callFajrMeaning: String, val callMeaning: String, val line: String, val source: String,
    val recordingMissing: String, val timeLeft: String) {
    companion object {
        fun forLocale(locale: String): NativeAlarmWords = when (locale.substringBefore('-').substringBefore('_')) {
            "ar" -> NativeAlarmWords("ص", "م", "{time}\u00A0{period}", "هُدَى", "الصلاة خير من النوم", "حيّ على الصلاة",
                "«إِذَا سَمِعْتُمُ النِّدَاءَ فَقُولُوا مِثْلَ مَا يَقُولُ الْمُؤَذِّنُ»", "البخاري 611",
                "الأذان الذي اخترته غير موجود على هذا الهاتف، فيُشغَّل أذان هدى.", "متبقٍ {time}")
            "de" -> NativeAlarmWords("AM", "PM", "{time}\u00A0{period}", "Huda", "Das Gebet ist besser als der Schlaf", "Kommt zum Gebet",
                "„Wenn ihr den Gebetsruf hört, sagt, was der Muezzin sagt.“", "Buchari 611",
                "Der gewählte Adhan ist nicht auf diesem Handy. Hudas Adhan wird abgespielt.", "noch {time}")
            "es" -> NativeAlarmWords("a. m.", "p. m.", "{time}\u00A0{period}", "Huda", "La oración es mejor que el sueño", "Venid a la oración",
                "«Cuando oigáis la llamada, decid lo mismo que dice el almuédano».", "Bujari 611",
                "El adhan que elegiste no está en este teléfono. Suena el adhan de Huda.", "quedan {time}")
            "fr" -> NativeAlarmWords("AM", "PM", "{time}\u00A0{period}", "Huda", "La prière vaut mieux que le sommeil", "Venez à la prière",
                "« Lorsque vous entendez l’appel, répétez ce que dit le muezzin. »", "Boukhari 611",
                "L’adhan choisi n’est pas sur ce téléphone. L’adhan de Huda est joué.", "encore {time}")
            "ms" -> NativeAlarmWords("PG", "PTG", "{time}\u00A0{period}", "Huda", "Solat itu lebih baik daripada tidur", "Marilah menunaikan solat",
                "“Apabila kamu mendengar azan, ucapkanlah seperti yang diucapkan oleh muazin.”", "Bukhari 611",
                "Azan pilihan anda tiada pada telefon ini. Azan Huda dimainkan.", "{time} lagi")
            "ru" -> NativeAlarmWords("ДП", "ПП", "{time}\u00A0{period}", "Худа", "Молитва лучше сна", "Спешите на молитву",
                "«Когда слышите призыв, повторяйте то, что говорит муэдзин».", "аль-Бухари 611",
                "Выбранного азана нет на этом телефоне. Звучит азан Худы.", "осталось {time}")
            "tr" -> NativeAlarmWords("ÖÖ", "ÖS", "{period}\u00A0{time}", "Huda", "Namaz uykudan hayırlıdır", "Haydi namaza",
                "“Ezanı işittiğinizde müezzinin söylediğini söyleyin.”", "Buhârî 611",
                "Seçtiğiniz ezan bu telefonda yok. Huda'nın ezanı çalıyor.", "{time} kaldı")
            "ur" -> NativeAlarmWords("ق.د.", "ب.د.", "{time}\u00A0{period}", "ہدیٰ", "نماز نیند سے بہتر ہے", "آؤ نماز کی طرف",
                "”جب تم اذان سنو تو وہی کہو جو مؤذن کہتا ہے۔“", "بخاری 611",
                "آپ کی منتخب اذان اس فون پر موجود نہیں، اس لیے ہدیٰ کی اذان چل رہی ہے۔", "{time} باقی")
            "bn" -> NativeAlarmWords("পূর্বাহ্ণ", "অপরাহ্ণ", "{time}\u00A0{period}", "হুদা", "ঘুমের চেয়ে নামাজ উত্তম", "নামাজের দিকে এসো",
                "“যখন তোমরা আজান শোনো, মুয়াজ্জিন যা বলে তোমরাও তা-ই বলো।”", "বুখারি 611",
                "আপনার বেছে নেওয়া আজান এই ফোনে নেই, তাই হুদার আজান বাজছে।", "{time} বাকি")
            else -> NativeAlarmWords("AM", "PM", "{time}\u00A0{period}", "Huda", "Prayer is better than sleep", "Come to prayer",
                "“When you hear the call, say what the muezzin says.”", "Bukhari 611",
                "The adhan you chose isn't on this phone. Playing Huda's adhan.", "{time} left")
        }
    }
}
