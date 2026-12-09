package com.aw.huda.prayer.core

import io.github.abdulwaheds.prayertimeplus.*
import java.time.*
import java.time.chrono.HijrahDate
import java.time.temporal.ChronoField
import java.time.temporal.ChronoUnit

/** Explicit accepted input, independent of widgets, Flutter and location discovery. */
data class PrayerCalculationInput(
    val latitude: Double, val longitude: Double, val countryCode: String,
    val timeZoneId: String, val method: String, val madhab: String,
    val highLatitude: String, val fajrAngle: Double = 18.0,
    val maghribAngle: Double = 0.0, val ishaAngle: Double = 17.0,
    val offsets: Map<String, Int> = emptyMap(),
)

object PrayerOccurrenceIdentity {
    val prayers = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")
    fun idFor(date: LocalDate, prayer: String): Long {
        val index = prayers.indexOf(prayer)
        require(index >= 0)
        val datePart = date.year * 10000L + date.monthValue * 100 + date.dayOfMonth
        return 300_000_000L + (datePart - 20_000_000L) * 10 + index + 1
    }
}

object NativePrayerCalculator {
    // Seven days of manual offset plus a possible astronomical date rollover.
    const val SOURCE_DAY_MARGIN = 8L
    private const val POLAR_BOUNDARY_LATITUDE = 60.0

    private fun key(token: String) = when (token) {
        "muslimWorldLeague" -> "mwl"
        "egyptian" -> "egypt"
        "ummAlQura" -> "makkah"
        "northAmerica" -> "isna"
        "southKorea" -> "southkorea"
        "other" -> "custom"
        else -> token
    }
    fun isKnownMethod(token: String) = CalculationMethod.fromKey(key(token)) != null
    fun methodFrom(token: String?, countryCode: String): CalculationMethod {
        if (token.isNullOrBlank() || token == "auto") {
            return if (countryCode.isBlank()) CalculationMethod.UMM_AL_QURA else AutoMethod.forCountry(countryCode)
        }
        return CalculationMethod.fromKey(key(token)) ?: CalculationMethod.UMM_AL_QURA
    }
    fun isRamadan(date: LocalDate) = HijrahDate.from(date).get(ChronoField.MONTH_OF_YEAR) == 9

    private fun parameters(input: PrayerCalculationInput, date: LocalDate): CalculationParameters {
        val method = methodFrom(input.method, input.countryCode)
        val ramadan = isRamadan(date)
        var parameters = method.parameters().copy(
            madhab = if (input.madhab == "hanafi") Madhab.HANAFI else Madhab.SHAFI,
            highLatitudeRule = when (input.highLatitude) {
                "middleOfTheNight" -> HighLatitudeRule.MIDDLE_OF_THE_NIGHT
                "seventhOfTheNight" -> HighLatitudeRule.SEVENTH_OF_THE_NIGHT
                "twilightAngle" -> HighLatitudeRule.TWILIGHT_ANGLE
                "none" -> HighLatitudeRule.NONE
                else -> HighLatitudeRule.TWILIGHT_ANGLE
            }, isRamadan = ramadan,
        )
        if (method == CalculationMethod.UMM_AL_QURA && ramadan && input.countryCode.uppercase() != "SA") {
            parameters = parameters.copy(ishaValue = 120.0)
        }
        if (method == CalculationMethod.OTHER) {
            parameters = parameters.copy(fajrAngle = input.fajrAngle,
                maghribIsInterval = false, maghribValue = input.maghribAngle,
                ishaIsInterval = false, ishaValue = input.ishaAngle)
        }
        return parameters
    }

    private data class CivilDay(
        val times: List<LocalDateTime?>,
        val estimated: Boolean,
    )

    private val prayers = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

    private fun solarTimes(
        input: PrayerCalculationInput, latitude: Double, date: LocalDate,
        parameters: CalculationParameters, offset: ZoneOffset,
    ) = PrayerTimes(Coordinates(latitude, input.longitude),
        DateComponents(date.year, date.monthValue, date.dayOfMonth),
        parameters, offset, countryCode = input.countryCode)

    /** Reinterpret library wall time in the accepted zone, as Dart does, then apply offsets. */
    fun adjustedTimes(input: PrayerCalculationInput, date: LocalDate): Map<String, Instant?> {
        require(input.latitude.isFinite() && input.latitude in -90.0..90.0)
        require(input.longitude.isFinite() && input.longitude in -180.0..180.0)
        val zone = ZoneId.of(input.timeZoneId)
        val parameters = parameters(input, date)
        val offset = date.atTime(LocalTime.NOON).atZone(zone).offset

        fun solve(day: LocalDate): CivilDay {
            fun solar(latitude: Double) = solarTimes(input, latitude, day, parameters, offset)
            val raw = solar(input.latitude)
            val times = civilTimes(raw)
            val allowMissingTwilight = parameters.highLatitudeRule == HighLatitudeRule.NONE
            val polarTwilightTie = kotlin.math.abs(input.latitude) >= POLAR_BOUNDARY_LATITUDE &&
                ((times[0] != null && times[0] == times[1]) || (times[5] != null && times[5] == times[4]))
            val rawDhuhr = raw.dhuhr
            if (raw.sunrise != null && raw.sunset != null && rawDhuhr != null &&
                raw.asr?.isAfter(rawDhuhr) == true && !polarTwilightTie) return CivilDay(times, false)
            val direction = kotlin.math.sign(input.latitude)
            var latitude = kotlin.math.abs(input.latitude)
            while (latitude > 0) {
                latitude = (latitude - 0.5).coerceAtLeast(0.0)
                val candidate = solar(latitude * direction)
                val candidateTimes = civilTimes(candidate)
                if (candidate.sunset != null && ordered(candidateTimes, allowMissingTwilight)) {
                    return CivilDay(candidateTimes, true)
                }
            }
            return CivilDay(times, false)
        }

        val center = solve(date)
        val times = if (center.estimated || kotlin.math.abs(input.latitude) >= POLAR_BOUNDARY_LATITUDE)
            blendPolarDays(date, center, ::solve) else center.times
        return prayers.zip(times).associate { (prayer, time) ->
            prayer to time?.atZone(zone)?.toInstant()
                ?.plusSeconds((input.offsets[prayer] ?: 0).coerceIn(-10080, 10080) * 60L)
        }
    }

    fun nightMarkers(input: PrayerCalculationInput, date: LocalDate): Pair<Instant, Instant>? {
        if (kotlin.math.abs(input.latitude) < POLAR_BOUNDARY_LATITUDE) {
            // Preserve the library's single offset for a night spanning a clock change.
            val offset = date.atTime(LocalTime.NOON).atZone(ZoneId.of(input.timeZoneId)).offset
            val sunnah = SunnahTimes(solarTimes(input, input.latitude, date, parameters(input, date), offset))
            return (sunnah.middleOfTheNight?.toInstant() ?: return null) to
                (sunnah.lastThirdOfTheNight?.toInstant() ?: return null)
        }

        val unoffset = input.copy(offsets = emptyMap())
        val dusk = adjustedTimes(unoffset, date)["maghrib"] ?: return null
        val dawn = adjustedTimes(unoffset, date.plusDays(1))["fajr"] ?: return null
        if (!dawn.isAfter(dusk)) return null
        val night = Duration.between(dusk, dawn).seconds
        fun rounded(seconds: Long) = dusk.plusSeconds(seconds + 30).truncatedTo(ChronoUnit.MINUTES)
        return rounded(night / 2) to rounded(night * 2 / 3)
    }

    private fun ordered(times: List<LocalDateTime?>, allowMissingTwilight: Boolean): Boolean {
        var previous: LocalDateTime? = null
        for ((index, time) in times.withIndex()) {
            if (time == null) {
                if (allowMissingTwilight && (index == 0 || index == times.lastIndex)) continue
                return false
            }
            if (previous != null && !time.isAfter(previous)) return false
            previous = time
        }
        return true
    }

    private fun blendPolarDays(date: LocalDate, center: CivilDay, solve: (LocalDate) -> CivilDay): List<LocalDateTime?> {
        // Symmetric seven-day blend, using the center's offset and method parameters.
        val radius = 3
        val samples = (-radius..radius).map { delta ->
            val day = date.plusDays(delta.toLong())
            Triple(radius + 1 - kotlin.math.abs(delta), day, if (delta == 0) center else solve(day))
        }
        if (samples.none { it.third.estimated }) return center.times
        return center.times.mapIndexed { index, time ->
            if (time == null) return@mapIndexed null
            var minutes = 0L
            var weights = 0
            for ((weight, day, sample) in samples) {
                val value = sample.times[index] ?: continue
                minutes += Duration.between(day.atStartOfDay(), value).toMinutes() * weight
                weights += weight
            }
            date.atStartOfDay().plusMinutes(kotlin.math.floor(minutes.toDouble() / weights + 0.5).toLong())
        }
    }

    private fun civilTimes(raw: PrayerTimes): List<LocalDateTime?> {
        val halfDay = Duration.ofHours(12)
        val sunrise = raw.sunrise?.toLocalDateTime()
        val maghrib = (raw.maghrib ?: raw.sunset)?.toLocalDateTime()
        val asr = raw.asr?.toLocalDateTime()
        val dhuhr = raw.dhuhr?.toLocalDateTime()
        val afternoon = asr ?: dhuhr
        val eveningDays = if (afternoon != null && maghrib != null &&
            Duration.between(maghrib, afternoon) > Duration.ofHours(6)) 1L else 0L
        // These wall clocks have wrapped to the input date in prayer-time-plus.
        val fajr = raw.fajr?.toLocalDateTime()?.let {
            if (sunrise != null && Duration.between(sunrise, it) > halfDay) it.minusDays(1) else it
        }
        val isha = raw.isha?.toLocalDateTime()?.let {
            val days = if (maghrib != null && Duration.between(it, maghrib) > halfDay) 1L else 0L
            it.plusDays(days + eveningDays)
        }
        return listOf(fajr, sunrise, dhuhr, asr,
            raw.maghrib?.toLocalDateTime()?.plusDays(eveningDays), isha)
    }
}
