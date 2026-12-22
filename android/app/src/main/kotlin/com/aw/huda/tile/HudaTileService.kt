package com.aw.huda.tile

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi
import com.aw.huda.MainActivity
import com.aw.huda.R
import com.aw.huda.countdown.PrayerCountdownStrings
import com.aw.huda.widget.prayer.PrayerGarlandFormat
import com.aw.huda.widget.prayer.PrayerWidgetCalculator
import com.aw.huda.widget.prayer.PrayerWidgetRepository
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import java.util.Date

/**
 * The Quick Settings tile: the next prayer and its time, and how long until
 * it, worked out each time the shade opens (so never stale), lit in the
 * system's accent. Tapping opens Prayer Times. Without a saved place it just
 * says "Prayer times".
 */
@RequiresApi(Build.VERSION_CODES.N)
class HudaTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        updateTile()
    }

    override fun onClick() {
        super.onClick()

        // The prayer widget's launch, so Huda opens Prayer Times the same way.
        val intent = Intent(this, MainActivity::class.java).apply {
            action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
            data = Uri.parse(DEEP_LINK)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pendingIntent = PendingIntent.getActivity(
                this,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            startActivityAndCollapse(pendingIntent)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    private fun updateTile() {
        val tile = qsTile ?: return
        val face = runCatching { face(Date()) }.getOrNull()
        tile.icon = Icon.createWithResource(this, R.drawable.ic_pray_notification)
        if (face == null) {
            tile.state = Tile.STATE_INACTIVE
            tile.label = runCatching {
                val snapshot = PrayerWidgetRepository.readSnapshot(this)
                PrayerCountdownStrings.string("prayer_times", PrayerGarlandFormat(this, snapshot).language)
            }.getOrDefault(getString(R.string.app_name))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = null
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) tile.stateDescription = null
        } else {
            tile.state = Tile.STATE_ACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.label = face.title
                tile.subtitle = face.left
            } else {
                tile.label = "${face.title}, ${face.left}"
            }
            // The tile's switch state means nothing here; say what it shows.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) tile.stateDescription = face.left
        }
        tile.updateTile()
    }

    /** "Asr · 3:06 PM" and "in 1:12", in the app's words; null without a saved place. */
    private fun face(now: Date): Face? {
        val snapshot = PrayerWidgetRepository.readSnapshot(this)
        val next = PrayerWidgetCalculator.nextAfter(snapshot, now) ?: return null
        val f = PrayerGarlandFormat(this, snapshot)
        val title = "${f.prayerName(next.kind, next.time)}${f.separator}${f.time(next.time)}"
        val left = f.string("inTime", time = f.duration(next.time.time - now.time))
        return Face(title, left)
    }

    private data class Face(val title: String, val left: String)

    private companion object {
        const val DEEP_LINK = "huda://prayer_times"
    }
}
