package com.aw.huda.widget.prayer

import com.aw.huda.prayer.core.NativePrayerCalculator
import com.aw.huda.prayer.core.PrayerCalculationInput
import io.github.abdulwaheds.prayertimeplus.CalculationMethod
import io.github.abdulwaheds.prayertimeplus.DateComponents
import io.github.abdulwaheds.prayertimeplus.HighLatitudeRule
import io.github.abdulwaheds.prayertimeplus.Madhab
import io.github.abdulwaheds.prayertimeplus.SunnahTimes
import java.time.OffsetDateTime
import java.time.LocalDate
import java.time.LocalTime
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField
import java.util.Calendar
import java.util.Date
import kotlin.math.ceil

internal object PrayerWidgetCalculator {
    private const val DEFAULT_FUTURE_DAYS = 8
    private const val MAX_OFFSET_MINUTES = 7 * 24 * 60

    data class DayTimes(
        val civilDate: DateComponents,
        val fajr: Date?,
        val sunrise: Date?,
        val dhuhr: Date?,
        val asr: Date?,
        val maghrib: Date?,
        val isha: Date?,
    ) {
        val ordered: List<Pair<PrayerKind, Date>>
            get() = listOfNotNull(
                fajr?.let { PrayerKind.FAJR to it },
                dhuhr?.let { PrayerKind.DHUHR to it },
                asr?.let { PrayerKind.ASR to it },
                maghrib?.let { PrayerKind.MAGHRIB to it },
                isha?.let { PrayerKind.ISHA to it },
            )

        fun timeOf(kind: PrayerKind): Date? = when (kind) {
            PrayerKind.FAJR -> fajr
            PrayerKind.SUNRISE -> sunrise
            PrayerKind.DHUHR -> dhuhr
            PrayerKind.ASR -> asr
            PrayerKind.MAGHRIB -> maghrib
            PrayerKind.ISHA -> isha
        }
    }

    data class PrayerEvent(
        val kind: PrayerKind,
        val time: Date,
        val day: DayTimes,
    )

    fun computeDay(snapshot: PrayerWidgetSnapshot, day: Calendar): DayTimes? {
        val key = String.format(java.util.Locale.ROOT, "%04d-%02d-%02d", day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH))
        snapshot.precomputedDays[key]?.let { values ->
            return DayTimes(DateComponents(day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH)),
                values["fajr"]?.let(::Date), values["sunrise"]?.let(::Date), values["dhuhr"]?.let(::Date),
                values["asr"]?.let(::Date), values["maghrib"]?.let(::Date), values["isha"]?.let(::Date))
        }
        val input = calculationInput(snapshot) ?: return null
        val date = LocalDate.of(
            day.get(Calendar.YEAR),
            day.get(Calendar.MONTH) + 1,
            day.get(Calendar.DAY_OF_MONTH),
        )
        val times = try {
            NativePrayerCalculator.adjustedTimes(input, date)
        } catch (_: Exception) { return null }
        return DayTimes(
            civilDate = DateComponents(date.year, date.monthValue, date.dayOfMonth),
            fajr = times["fajr"]?.let(Date::from),
            sunrise = times["sunrise"]?.let(Date::from),
            dhuhr = times["dhuhr"]?.let(Date::from),
            asr = times["asr"]?.let(Date::from),
            maghrib = times["maghrib"]?.let(Date::from),
            isha = times["isha"]?.let(Date::from),
        ).takeIf { displayList(it).isNotEmpty() }
    }

    private fun calculationInput(snapshot: PrayerWidgetSnapshot): PrayerCalculationInput? {
        val latitude = snapshot.latitude ?: return null
        val longitude = snapshot.longitude ?: return null
        return PrayerCalculationInput(
            latitude = latitude, longitude = longitude, countryCode = snapshot.countryCode?.trim().orEmpty(),
            timeZoneId = snapshot.displayTimeZone.id, method = snapshot.calculationMethod ?: "auto",
            madhab = snapshot.madhab ?: "shafi", highLatitude = snapshot.highLatitudeRule ?: "automatic",
            fajrAngle = snapshot.customFajrAngle, maghribAngle = snapshot.customMaghribAngle,
            ishaAngle = snapshot.customIshaAngle, offsets = snapshot.offsets,
        )
    }

    fun computeSunnah(snapshot: PrayerWidgetSnapshot, day: Calendar): SunnahTimesResult? {
        val input = calculationInput(snapshot) ?: return null
        return try {
            val date = LocalDate.of(day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH))
            val sunnah = SunnahTimes(NativePrayerCalculator.rawTimes(input, date))
            val middle = sunnah.middleOfTheNight?.toDate() ?: return null
            val lastThird = sunnah.lastThirdOfTheNight?.toDate() ?: return null
            SunnahTimesResult(middleOfNight = middle, lastThirdOfNight = lastThird)
        } catch (_: Exception) {
            null
        }
    }

    fun displayList(day: DayTimes): List<Pair<PrayerKind, Date>> = listOfNotNull(
        day.fajr?.let { PrayerKind.FAJR to it },
        day.sunrise?.let { PrayerKind.SUNRISE to it },
        day.dhuhr?.let { PrayerKind.DHUHR to it },
        day.asr?.let { PrayerKind.ASR to it },
        day.maghrib?.let { PrayerKind.MAGHRIB to it },
        day.isha?.let { PrayerKind.ISHA to it },
    )

    fun eventTimeline(
        snapshot: PrayerWidgetSnapshot,
        around: Date,
        futureDays: Int = DEFAULT_FUTURE_DAYS,
    ): List<PrayerEvent> {
        if (!snapshot.hasCoordinates) return emptyList()
        val offsetDays = ceil(
            snapshot.offsets.keys.maxOfOrNull { kotlin.math.abs(offset(snapshot, it)) }
                .orZero() / (24.0 * 60.0),
        ).toInt()
        val anchor = calendarFor(snapshot, around)
        val events = ArrayList<PrayerEvent>()
        for (dayOffset in -(offsetDays + 2)..(futureDays + offsetDays)) {
            val dayCalendar = (anchor.clone() as Calendar).apply {
                add(Calendar.DATE, dayOffset)
            }
            val day = computeDay(snapshot, dayCalendar) ?: continue
            for ((kind, time) in day.ordered) {
                events += PrayerEvent(kind, time, day)
            }
        }
        return events.sortedWith(compareBy<PrayerEvent> { it.time.time }.thenBy { it.kind.ordinal })
    }

    fun nextAfter(snapshot: PrayerWidgetSnapshot, now: Date): NextPrayer? =
        eventTimeline(snapshot, now).firstOrNull { it.time.after(now) }
            ?.let { NextPrayer(it.kind, it.time, it.day) }

    fun previousBefore(snapshot: PrayerWidgetSnapshot, now: Date): PreviousPrayer? =
        eventTimeline(snapshot, now).lastOrNull { !it.time.after(now) }
            ?.let { PreviousPrayer(it.kind, it.time) }

    @Suppress("UNUSED_PARAMETER")
    private fun isRamadan(snapshot: PrayerWidgetSnapshot, day: Calendar): Boolean = try {
        val civilDate = LocalDate.of(
            day.get(Calendar.YEAR),
            day.get(Calendar.MONTH) + 1,
            day.get(Calendar.DAY_OF_MONTH),
        )
        HijrahDate.from(civilDate).get(ChronoField.MONTH_OF_YEAR) == 9
    } catch (_: Exception) {
        false
    }

    private fun OffsetDateTime.toDate(): Date = Date.from(toInstant())
    private fun madhabFrom(token: String?): Madhab =
        if (token == "hanafi") Madhab.HANAFI else Madhab.SHAFI

    private fun highLatitudeRuleFrom(token: String?): HighLatitudeRule = when (token) {
        "automatic" -> HighLatitudeRule.AUTOMATIC
        "middleOfTheNight" -> HighLatitudeRule.MIDDLE_OF_THE_NIGHT
        "seventhOfTheNight" -> HighLatitudeRule.SEVENTH_OF_THE_NIGHT
        "twilightAngle" -> HighLatitudeRule.TWILIGHT_ANGLE
        "none" -> HighLatitudeRule.NONE
        else -> HighLatitudeRule.AUTOMATIC
    }

    internal fun methodFrom(token: String?, countryCode: String): CalculationMethod =
        NativePrayerCalculator.methodFrom(token, countryCode)

    private fun offset(snapshot: PrayerWidgetSnapshot, key: String): Int =
        (snapshot.offsets[key] ?: 0).coerceIn(-MAX_OFFSET_MINUTES, MAX_OFFSET_MINUTES)

    private fun calendarFor(snapshot: PrayerWidgetSnapshot, now: Date): Calendar =
        Calendar.getInstance(snapshot.displayTimeZone).apply { time = now }

    private fun Int?.orZero(): Int = this ?: 0
}

internal enum class PrayerKind { FAJR, SUNRISE, DHUHR, ASR, MAGHRIB, ISHA }

internal data class NextPrayer(
    val kind: PrayerKind,
    val time: Date,
    val day: PrayerWidgetCalculator.DayTimes,
    val elapsedUntil: Date? = null,
)

internal data class PreviousPrayer(val kind: PrayerKind, val time: Date)
internal data class SunnahTimesResult(val middleOfNight: Date, val lastThirdOfNight: Date)

internal fun progressStart(previous: PreviousPrayer?, target: Date): Date {
    if (previous != null && previous.time.before(target)) return previous.time
    return Date(target.time - 6L * 60L * 60L * 1_000L)
}
