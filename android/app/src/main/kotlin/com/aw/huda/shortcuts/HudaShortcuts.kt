package com.aw.huda.shortcuts

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import android.util.Log
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import com.aw.huda.HudaActivity
import com.aw.huda.R
import com.aw.huda.icon.HudaAppIcon
import com.aw.huda.widget.prayer.PrayerGarlandFormat
import com.aw.huda.widget.prayer.PrayerTimeFormatter
import com.aw.huda.widget.prayer.PrayerWidgetCalculator
import com.aw.huda.widget.prayer.PrayerWidgetLocalization
import com.aw.huda.widget.prayer.PrayerWidgetRepository
import com.aw.huda.widget.prayer.useArabicNumeralsForWidget
import java.util.Calendar
import java.util.Date

/**
 * Huda's app-icon shortcuts. The app sends its words ([ShortcutSpec]); the
 * labels that follow the clock are composed here from the prayer widget's
 * snapshot and refreshed at each prayer by a non-waking alarm, so they stay
 * true while Huda is closed.
 */
internal object HudaShortcuts {
    private const val TAG = "HudaShortcuts"
    private const val PREFS = "huda_shortcuts"
    private const val K_SPEC = "spec"
    private const val K_PUBLISHED = "published"
    private const val REQUEST_CODE = 0xA51
    internal const val ACTION_REFRESH = "com.aw.huda.shortcuts.REFRESH"

    /** The launch extra carrying a shortcut's id; checked against [ids] on arrival. */
    internal const val EXTRA_SHORTCUT = "com.aw.huda.shortcut"

    /** Shortcuts made by the old quick_actions plugin (pinned copies can outlive it). */
    internal const val LEGACY_EXTRA = "some unique action key"
    internal val legacy = mapOf(
        "action_quran" to "quran",
        "action_prayer_time" to "prayer",
        "action_athkar" to "athkar",
    )
    internal val ids = setOf(
        "quran", "kahf", "prayer", "athkar", "recitation", "radio", "audiobook",
        "tasbih", "ramadan",
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Stores the app's words and publishes; the app is in front, so no rate limit applies. */
    fun update(context: Context, json: String): Boolean {
        if (ShortcutSpec.decode(json) == null) return false
        prefs(context).edit().putString(K_SPEC, json).apply()
        return refresh(context, foreground = true)
    }

    fun clear(context: Context) {
        prefs(context).edit().clear().apply()
        cancelAlarm(context)
        runCatching { ShortcutManagerCompat.removeAllDynamicShortcuts(context) }
            .onFailure { Log.w(TAG, "Clearing shortcuts failed", it) }
    }

    /** Recomposes the labels for now and schedules the next change. */
    fun refresh(context: Context, now: Date = Date(), foreground: Boolean = false): Boolean {
        val spec = prefs(context).getString(K_SPEC, null)?.let(ShortcutSpec::decode)
            ?: return false
        return try {
            val result = compose(context, spec, now)
            val published = publish(context, result.lines, foreground)
            scheduleAlarm(context, result.nextChange)
            published
        } catch (e: Exception) {
            Log.w(TAG, "Shortcut refresh failed", e)
            false
        }
    }

    /**
     * The app icon changed its launcher entry. Shortcuts hang from an entry
     * and go with it, so they are published again on the new one, and pinned
     * copies older versions aimed at the old entry open Huda itself.
     */
    fun onIconChanged(context: Context) {
        prefs(context).edit().remove(K_PUBLISHED).apply()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) runCatching {
            val manager = context.getSystemService(ShortcutManager::class.java)
            val pinned = manager.pinnedShortcuts.mapNotNull { shortcut ->
                val id = shortcut.id.takeIf { it in ids } ?: legacy[shortcut.id] ?: return@mapNotNull null
                ShortcutInfo.Builder(context, shortcut.id).setIntent(open(context, id)).build()
            }
            if (pinned.isNotEmpty()) manager.updateShortcuts(pinned)
        }.onFailure { Log.w(TAG, "Updating pinned shortcuts failed", it) }
        refresh(context, foreground = true)
    }

    /** Notes a tap so launchers can rank Huda's shortcuts. */
    fun reportUsed(context: Context, id: String) {
        runCatching { ShortcutManagerCompat.reportShortcutUsed(context, id) }
    }

    private fun compose(context: Context, spec: ShortcutSpec, now: Date): ShortcutComposer.Result {
        val snapshot = runCatching { PrayerWidgetRepository.readSnapshot(context) }.getOrNull()
        val language = PrayerWidgetLocalization.canonical(spec.language)
        val events = snapshot?.let {
            runCatching { PrayerWidgetCalculator.eventTimeline(it, now) }.getOrNull()
        }.orEmpty().map { ShortcutComposer.Event(it.kind, it.time) }
        val zone = snapshot?.displayTimeZone ?: java.util.TimeZone.getDefault()
        // The app's words for times and names (Numerals, AM/PM, Jumuʿah)
        // when the widget payload is in the app's language.
        val format = snapshot?.let { s ->
            runCatching { PrayerGarlandFormat(context, s) }.getOrNull()
                ?.takeIf { it.language == language }
        }
        return ShortcutComposer.compose(
            spec = spec,
            now = now,
            events = events,
            zone = zone,
            name = { kind, date ->
                format?.prayerName(kind, date) ?: spec.fallbackName(
                    kind,
                    Calendar.getInstance(zone).apply { time = date }
                        .get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY,
                )
            },
            clock = { date ->
                format?.time(date) ?: PrayerTimeFormatter.formatForDevice(
                    context,
                    date,
                    useArabicNumerals = snapshot?.useArabicNumeralsForWidget() == true,
                    languageCode = language,
                    timeZone = zone,
                )
            },
        )
    }

    private fun publish(context: Context, lines: List<ShortcutLine>, foreground: Boolean): Boolean {
        val signature = lines.joinToString("\u001f", postfix = "\u001f${HudaAppIcon.shown(context)}") {
            "${it.id}\u001e${it.label}\u001e${it.short}\u001e${it.icon}"
        }
        val store = prefs(context)
        val unchanged = store.getString(K_PUBLISHED, null) == signature &&
            ShortcutManagerCompat.getDynamicShortcuts(context).isNotEmpty()
        if (unchanged) return true
        // Background updates are rate limited; the next prayer or app visit retries.
        if (!foreground && ShortcutManagerCompat.isRateLimitingActive(context)) {
            Log.i(TAG, "Rate limited; keeping the current shortcuts")
            return false
        }
        val max = ShortcutManagerCompat.getMaxShortcutCountPerActivity(context).coerceAtLeast(1)
        val infos = lines.take(max).mapIndexed { rank, line -> info(context, line, rank) }
        // Also rewrites pinned copies with the same id.
        val ok = ShortcutManagerCompat.setDynamicShortcuts(context, infos)
        if (ok) store.edit().putString(K_PUBLISHED, signature).apply()
        return ok
    }

    /** Opens the activity itself, not the launcher entry, which changes with the app icon. */
    private fun open(context: Context, id: String) = Intent(context, HudaActivity::class.java)
        .setAction(Intent.ACTION_RUN)
        .putExtra(EXTRA_SHORTCUT, id)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    private fun info(context: Context, line: ShortcutLine, rank: Int): ShortcutInfoCompat {
        val entry = context.packageManager.getLaunchIntentForPackage(context.packageName)?.component
        val ground = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) HudaAppIcon.ground(context) else null
        return ShortcutInfoCompat.Builder(context, line.id)
            .setShortLabel(line.short)
            .setLongLabel(line.label)
            .setIcon(
                if (ground == null) {
                    IconCompat.createWithResource(context, icon(line.icon))
                } else {
                    IconCompat.createWithAdaptiveBitmap(onGround(context, ground, glyph(line.icon)))
                },
            )
            .setIntent(open(context, line.id))
            .apply { entry?.let(::setActivity) }
            .setRank(rank)
            .build()
    }

    /** The shortcut's gold glyph on the app icon's palette. */
    private fun onGround(context: Context, ground: Drawable, glyph: Int): Bitmap {
        val size = (108 * context.resources.displayMetrics.density).toInt()
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        for (layer in listOf(ground, context.getDrawable(glyph))) {
            layer?.setBounds(0, 0, size, size)
            layer?.draw(canvas)
        }
        return bitmap
    }

    private fun glyph(name: String): Int = when (name) {
        "prayer" -> R.drawable.shortcut_glyph_prayer
        "athkar" -> R.drawable.shortcut_glyph_athkar
        "tasbih" -> R.drawable.shortcut_glyph_tasbih
        "ramadan" -> R.drawable.shortcut_glyph_ramadan
        "recitation" -> R.drawable.shortcut_glyph_recitation
        "radio" -> R.drawable.shortcut_glyph_radio
        "audiobook" -> R.drawable.shortcut_glyph_audiobook
        else -> R.drawable.shortcut_glyph_quran
    }

    private fun icon(name: String): Int = when (name) {
        "quran" -> R.drawable.shortcut_quran
        "prayer" -> R.drawable.shortcut_prayer
        "athkar" -> R.drawable.shortcut_athkar
        "tasbih" -> R.drawable.shortcut_tasbih
        "ramadan" -> R.drawable.shortcut_ramadan
        "recitation" -> R.drawable.shortcut_recitation
        "radio" -> R.drawable.shortcut_radio
        "audiobook" -> R.drawable.shortcut_audiobook
        else -> R.drawable.shortcut_quran
    }

    /**
     * A non-waking alarm at the next prayer: a sleeping phone gets it as it
     * wakes, before anyone can open the menu. Exact when Huda may (it does
     * for adhan), otherwise within a few minutes.
     */
    private fun scheduleAlarm(context: Context, at: Date?) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = alarmIntent(context)
        am.cancel(pi)
        val trigger = at?.time ?: return
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        try {
            if (exact) am.setExact(AlarmManager.RTC, trigger, pi)
            else am.setWindow(AlarmManager.RTC, trigger, WINDOW_MILLIS, pi)
        } catch (security: SecurityException) {
            am.setWindow(AlarmManager.RTC, trigger, WINDOW_MILLIS, pi)
        }
    }

    private fun cancelAlarm(context: Context) {
        runCatching {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(alarmIntent(context))
        }
    }

    private fun alarmIntent(context: Context): PendingIntent {
        val intent = Intent(ACTION_REFRESH).setComponent(
            ComponentName(context, HudaShortcutsReceiver::class.java),
        )
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    private const val WINDOW_MILLIS = 5 * 60_000L
}
