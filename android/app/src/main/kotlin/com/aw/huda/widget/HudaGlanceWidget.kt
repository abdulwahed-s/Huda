package com.aw.huda.widget

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.unit.dp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.LocalAppWidgetOptions
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.layout.ContentScale
import androidx.glance.layout.fillMaxSize
import com.aw.huda.MainActivity
import es.antonborri.home_widget.HomeWidgetLaunchIntent

class HudaGlanceWidget : GlanceAppWidget() {
    override val sizeMode: SizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val initialState = QuranWidgetStateStore.currentOrInitialize(context) {
            WidgetDataRepository.readConfiguration(context)
        }
        val widgetStates = QuranWidgetStateStore.states(context)

        provideContent {
            val widgetState by widgetStates.collectAsState(initialState)
            GlanceTheme {
                WidgetContent(widgetState)
            }
        }
    }

    @Composable
    private fun WidgetContent(widgetState: QuranWidgetReactiveState) {
        val context = LocalContext.current
        val size = LocalSize.current
        val snapshot = remember(widgetState, size) {
            WidgetDataRepository.snapshot(
                context = context,
                size = QuranWidgetSize.fromDimensions(
                    widthDp = size.width.value,
                    heightDp = size.height.value,
                ),
                configuration = widgetState.configuration,
            )
        }
        val options = LocalAppWidgetOptions.current
        val maxRasterScale = remember(options) { QuranWidgetRenderer.rasterScaleFor(context, options) }
        val bitmap = remember(widgetState.refreshRevision, size, snapshot, maxRasterScale) {
            QuranWidgetRenderer.render(
                context = context,
                widthDp = size.width.value,
                heightDp = size.height.value,
                snapshot = snapshot,
                maxRasterScale = maxRasterScale,
            )
        }
        val accessibilityText = listOfNotNull(
            snapshot.verse.arabic,
            snapshot.translation,
            snapshot.surahName,
        ).joinToString(". ")
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            // home_widget only reports taps carrying its launch action; a plain
            // VIEW opened the app without reaching the Quran.
            action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
            data = Uri.parse("huda://quran")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }

        Image(
            provider = ImageProvider(bitmap),
            contentDescription = accessibilityText,
            modifier = GlanceModifier
                .fillMaxSize()
                .cornerRadius(QuranWidgetRenderer.cornerRadiusDp(context).dp)
                .clickable(actionStartActivity(launchIntent)),
            // Before Android 12 launchers don't report the widget's real size
            // (EMUI shows 328×187 dp for a drawing made at 304×184): scale
            // evenly and trim a few dp of pattern rather than stretch the
            // Arabic. From Android 12 the drawing matches its size exactly.
            contentScale = ContentScale.Crop,
        )
    }
}
