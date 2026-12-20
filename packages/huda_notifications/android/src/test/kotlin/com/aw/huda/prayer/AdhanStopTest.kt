package com.aw.huda.prayer

import android.content.Context
import android.content.Intent
import android.os.Looper
import android.os.UserManager
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import org.junit.*
import org.junit.Assert.*
import org.junit.runner.RunWith
import org.robolectric.*
import org.robolectric.annotation.Config
import java.util.concurrent.*

/** Stop always wins: from the notification, the alarm screen, and before the player exists. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class AdhanStopTest {
    private lateinit var runtime: PrayerNotificationRuntime
    private val io = Executors.newSingleThreadExecutor()
    private fun <T> offMain(action: () -> T): T = io.submit(Callable { action() }).get(120, TimeUnit.SECONDS)
    private val gate = CountDownLatch(1)

    @Before fun setup() {
        PrayerNotificationRuntime.clearForTesting()
        val context: Context = RuntimeEnvironment.getApplication()
        Shadows.shadowOf(context.getSystemService(UserManager::class.java)).setUserUnlocked(true)
        context.createDeviceProtectedStorageContext().deleteDatabase("huda_prayer_execution.db")
        runtime = PrayerNotificationRuntime.get(context)
        offMain { runtime.initialize() }
        // Busy delivery work: the preview's asset lookup queues behind it.
        runtime.delivery.execute { gate.await(30, TimeUnit.SECONDS) }
    }
    @After fun cleanup() { gate.countDown(); PrayerNotificationRuntime.clearForTesting(); io.shutdownNow() }

    private fun drain() {
        gate.countDown()
        runtime.delivery.submit {}.get(30, TimeUnit.SECONDS)
        Shadows.shadowOf(Looper.getMainLooper()).idle()
    }

    @Test fun notificationStopActsAtOnceEvenWhileDeliveryIsBusy() {
        val session = runtime.playback.preview("fajr")
        val stop = Shadows.shadowOf(runtime.notifications.action(session, "STOP")).savedIntent
        PrayerActionReceiver().onReceive(runtime.context, stop)
        assertNull("Stop must not wait for the delivery executor", runtime.liveSession)
        drain()
        // The asset lookup that was queued before Stop never starts a player.
        assertNull(runtime.liveSession)
    }

    @Test fun aStaleStopNeverStopsANewerSession() {
        val old = runtime.playback.preview("fajr")
        val stale = Shadows.shadowOf(runtime.notifications.action(old, "STOP")).savedIntent
        runtime.playback.stop(old.id, "previewStopped")
        val current = runtime.playback.preview("isha")
        PrayerActionReceiver().onReceive(runtime.context, stale)
        assertEquals(current.id, runtime.liveSession?.id)
        runtime.playback.stop(current.id)
        drain()
    }

    @Test fun alarmScreenStopEndsTheSessionAndCloses() {
        val session = runtime.playback.preview("maghrib")
        val activity = Robolectric.buildActivity(AdhanAlarmActivity::class.java,
            Intent(runtime.context, AdhanAlarmActivity::class.java).putExtra("session", session.id)).setup().get()
        val buttons = mutableListOf<Button>()
        fun visit(view: View) {
            if (view is Button) buttons.add(view)
            if (view is ViewGroup) for (index in 0 until view.childCount) visit(view.getChildAt(index))
        }
        visit(activity.findViewById(android.R.id.content))
        assertEquals(NativePrayerStrings.forLocale("en").stop, buttons.first().text.toString())
        buttons.first().performClick()
        assertNull(runtime.liveSession)
        Shadows.shadowOf(Looper.getMainLooper()).idle()
        assertTrue(activity.isFinishing)
        drain()
    }

    @Test fun alarmLookFollowsWhatHudaSent() {
        val sent = """{"version":1,"language":"ar","digits":"arabicIndic","use24h":false,
            "colors":{"top":"#FF000000","mid":"#FF000000","bottom":"#FF101010","glow":"#FFAABB77","glowHi":"#FFCCCC99",
              "lit":"#FF5B3A8C","litEnd":"#FF4A2F70","ink":"#FFF7F3EA","gilt":"#FFDECB7C"},
            "strings":{"am":"ص","pm":"م","timeWithPeriod":"{time}\u00A0{period}","jumuah":"الجمعة","timeLeft":"متبقٍ {time}"},
            "days":{"2026-12-11":{"weekday":"الجمعة","date":"١١ ديسمبر","hijri":"٢١ جمادى الآخرة ١٤٤٨"}}}"""
        offMain { runtime.storeAlarmLook(sent) }
        val look = AdhanAlarmLook.parse(runtime.alarmLook, "ar")
        assertEquals(0xFF5B3A8C.toInt(), look.colors.lit)
        assertEquals("الجمعة، ١١ ديسمبر، ٢١ جمادى الآخرة ١٤٤٨", look.eyebrow(java.time.LocalDate.parse("2026-12-11")))
        assertEquals("الجمعة", look.prayerName("dhuhr", "2026-12-11"))
        val evening = AdhanAlarmLook.Clock("٦:٤٢", "م", false)
        assertEquals(evening, look.clock(java.time.ZonedDateTime.parse("2026-12-11T18:42:00+04:00[Asia/Muscat]"), true))
        assertEquals("متبقٍ ٣:٠٥", look.left(look.digits("3:05")))
        assertNull(look.callMeaning("fajr"))
        // A look sent in another language keeps its colours and numerals but not its words.
        val english = AdhanAlarmLook.parse(runtime.alarmLook, "en")
        assertEquals(0xFF5B3A8C.toInt(), english.colors.lit)
        assertEquals("Prayer is better than sleep", english.callMeaning("fajr"))
        assertEquals(AdhanAlarmLook.Clock("٠٥:١٨", null, false),
            AdhanAlarmLook.parse("""{"version":1,"language":"en","digits":"arabicIndic","use24h":true,"colors":{}}""", "en")
                .clock(java.time.ZonedDateTime.parse("2026-12-11T05:18:00Z"), false))
        // Stored before the first unlock, read back by a new process.
        PrayerNotificationRuntime.clearForTesting()
        runtime = PrayerNotificationRuntime.get(RuntimeEnvironment.getApplication())
        offMain { runtime.initialize() }
        assertEquals(sent, runtime.alarmLook)
    }

    @Test fun alarmLookFallsBackToHudasDefaults() {
        val fresh = AdhanAlarmLook.parse(null, "bn")
        assertEquals(AdhanAlarmLook.fallbackColors, fresh.colors)
        assertEquals("bengali", fresh.digits)
        assertEquals(AdhanAlarmLook.Clock("৫:১৮", "পূর্বাহ্ণ", false), fresh.clock(java.time.ZonedDateTime.parse("2026-12-11T05:18:00Z"), false))
        assertEquals(AdhanAlarmLook.Clock("5:18", "ÖÖ", true),
            AdhanAlarmLook.parse(null, "tr").clock(java.time.ZonedDateTime.parse("2026-12-11T05:18:00Z"), false))
        assertTrue(fresh.eyebrow(java.time.LocalDate.parse("2026-12-11")).contains("১১"))
        // Unreadable or unknown payloads never reach the screen.
        assertThrows(IllegalArgumentException::class.java) { AdhanAlarmLook.validate("""{"version":2,"colors":{}}""") }
        assertThrows(IllegalStateException::class.java) { AdhanAlarmLook.validate("not json") }
        assertEquals(AdhanAlarmLook.fallbackColors, AdhanAlarmLook.parse("""{"version":1,"colors":{"top":"nope"}}""", "en").colors)
    }

    @Test fun prayerNamesAreLocalized() {
        assertEquals("Fajr", NativePrayerStrings.prayerName("en", "fajr"))
        assertEquals("العشاء", NativePrayerStrings.prayerName("ar", "isha"))
        assertEquals("Zohor", NativePrayerStrings.prayerName("ms-MY", "dhuhr"))
    }

    @Test fun fridayDhuhrIsJumuah() {
        // 2026-12-11 is a Friday; 2026-12-10 a Thursday.
        assertEquals("Jumu'ah", NativePrayerStrings.prayerName("en", "dhuhr", "2026-12-11"))
        assertEquals("الجمعة", NativePrayerStrings.prayerName("ar", "dhuhr", "2026-12-11"))
        assertEquals("Dhuhr", NativePrayerStrings.prayerName("en", "dhuhr", "2026-12-10"))
        assertEquals("Asr", NativePrayerStrings.prayerName("en", "asr", "2026-12-11"))
        assertEquals("Dhuhr", NativePrayerStrings.prayerName("en", "dhuhr", "not-a-date"))
        assertEquals("Cuma namazına 5 dakika kaldı",
            NativePrayerStrings.advance("tr", "dhuhr", 5, "2026-12-11").second)
    }
}
