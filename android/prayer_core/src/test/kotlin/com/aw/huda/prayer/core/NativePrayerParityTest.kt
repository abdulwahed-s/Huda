package com.aw.huda.prayer.core

import com.google.gson.Gson
import com.google.gson.JsonObject
import org.junit.Assert.*
import org.junit.Test
import java.time.*
import java.io.File

class NativePrayerParityTest {
    @Test fun osloIshaFollowsMaghribAfterCivilMidnight() {
        val input = PrayerCalculationInput(
            latitude = 59.9139, longitude = 10.7522, countryCode = "NO",
            timeZoneId = "Europe/Oslo", method = "muslimWorldLeague", madhab = "shafi",
            highLatitude = "middleOfTheNight", offsets = mapOf("isha" to 2),
        )
        val times = NativePrayerCalculator.adjustedTimes(input, LocalDate.parse("2026-06-21"))
        assertEquals(Instant.parse("2026-06-21T23:21:00Z"), times["isha"])
        val chronological = times.values.filterNotNull()
        assertEquals(6, chronological.size)
        assertTrue(chronological.zipWithNext().all { (before, after) -> after.isAfter(before) })
    }

    @Test fun acceptedDartInstantsAndIdentitiesMatch() {
        val fixtures = javaClass.getResourceAsStream("/dart_prayer_fixtures_v1.json")!!
            .bufferedReader().use { Gson().fromJson(it, JsonObject::class.java) }
        assertTrue(checkFixtures(fixtures) > 3000)
    }

    @Test fun weeklyDartSampleMatches() {
        val path = System.getenv("HUDA_SWEEP_KOTLIN_FIXTURE")
        org.junit.Assume.assumeNotNull(path)
        val fixtures = File(path!!).bufferedReader().use { Gson().fromJson(it, JsonObject::class.java) }
        assertTrue(checkFixtures(fixtures) > 0)
    }

    private fun checkFixtures(fixtures: JsonObject): Int {
        var checked = 0
        var maxDeviation = 0L
        for (fixture in fixtures.getAsJsonArray("cases")) {
            val row = fixture.asJsonObject
            val input = Gson().fromJson(row.getAsJsonObject("input"), PrayerCalculationInput::class.java)
            val calculated = NativePrayerCalculator.adjustedTimes(input, LocalDate.parse(row["date"].asString))
            for (prayer in PrayerOccurrenceIdentity.prayers) {
                val expected = row.getAsJsonObject("expected")[prayer]
                val actual = calculated[prayer]
                val label = "${row["date"]} ${input.countryCode}/${input.timeZoneId} ${input.method} ${input.madhab} ${input.highLatitude} $prayer"
                if (expected.isJsonNull) assertNull(label, actual)
                else {
                    assertNotNull(label, actual)
                    maxDeviation = maxOf(maxDeviation, kotlin.math.abs(actual!!.toEpochMilli() - expected.asJsonObject["utcMillis"].asLong))
                    assertTrue("$label expected=${expected.asJsonObject["utcMillis"]} actual=${actual!!.toEpochMilli()}",
                        kotlin.math.abs(actual.toEpochMilli() - expected.asJsonObject["utcMillis"].asLong) <= 1000)
                    assertEquals(label, expected.asJsonObject["id"].asLong,
                        PrayerOccurrenceIdentity.idFor(actual.atZone(ZoneId.of(input.timeZoneId)).toLocalDate(), prayer))
                }
                checked++
            }
        }
        println("Verified $checked Dart/native prayer instants and IDs; maximum UTC difference: ${maxDeviation}ms")
        return checked
    }
}
