package com.aw.huda

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import com.aw.huda.prayer.HudaPrayerNotificationsPlugin
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import com.aw.huda.countdown.PrayerCountdownController
import com.aw.huda.countdown.PrayerCountdownSettingsIntents
import com.aw.huda.widget.QuranWidgetUpdater
import com.aw.huda.widget.prayer.PrayerWidgetUpdater
import com.aw.huda.widget.prayer.PrayerLocationTimeZoneResolver
import com.aw.huda.miqaat.MiqaatLockMethodHandler
import com.aw.huda.share.GalleryImageSaver
import com.aw.huda.video.VideoEncoderChannel
import com.aw.huda.video.VideoJobsChannel
import com.aw.huda.icon.HudaAppIcon
import com.aw.huda.shortcuts.HudaShortcuts
import com.aw.huda.location.LocationSource
import com.aw.huda.location.LocationSupport
import com.aw.huda.location.PrayerTravelReliabilityManager
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Huda's one app activity. Launchers open it through the entries (aliases) in
 * the manifest, one per app-icon colour; Huda's own is called `MainActivity`,
 * this class's name in older versions, so icons already on a home screen stay.
 */
class HudaActivity : AudioServiceActivity() {
    private val CHANNEL = "com.aw.huda/widget"
    private val LOCATION_CHANNEL = "com.aw.huda/location"
    private val LOCATION_UPDATES_CHANNEL = "com.aw.huda/location_updates"
    private val PRAYER_LOCATION_CHANNEL = "com.aw.huda/prayer_location"
    private val PRAYER_LOCATION_MONITOR_CHANNEL =
        "com.aw.huda/prayer_location_monitor"
    private val PRAYER_COUNTDOWN_CHANNEL = "com.aw.huda/prayer_countdown"
    private var galleryImageSaver: GalleryImageSaver? = null
    private var galleryChannel: MethodChannel? = null
    private var videoChannel: VideoEncoderChannel? = null
    private val shortcuts = PendingShortcuts()
    private var shortcutsChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        shortcuts.onCreate(intent, savedInstanceState)
        HudaPrayerNotificationsPlugin.discardRestoredNavigation(intent, savedInstanceState)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        val tapped = shortcuts.onNewIntent(intent)
        super.onNewIntent(intent)
        if (tapped) shortcutsChannel?.invokeMethod("pending", null)
    }

    /** Flutter reads its settings from the component that was launched; an alias has none of its own. */
    override fun getMetaData(): Bundle? = packageManager
        .getActivityInfo(ComponentName(this, HudaActivity::class.java), PackageManager.GET_META_DATA).metaData

    override fun onStart() {
        super.onStart()
        HudaAppIcon.onShown()
    }

    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) HudaAppIcon.onHidden(applicationContext)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        shortcuts.save(outState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        shortcutsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.aw.huda/shortcuts").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takePending" -> result.success(
                        shortcuts.takePending().onEach { HudaShortcuts.reportUsed(applicationContext, it) },
                    )
                    "update" -> {
                        val spec = call.arguments as? String
                        if (spec == null) {
                            result.error("BAD_ARGS", "Expected the shortcut words as JSON", null)
                        } else {
                            val context = applicationContext
                            CoroutineScope(Dispatchers.Default).launch {
                                val published = HudaShortcuts.update(context, spec)
                                withContext(Dispatchers.Main) { result.success(published) }
                            }
                        }
                    }
                    "clear" -> {
                        HudaShortcuts.clear(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
            // The cached audio engine may already be running Dart, so it won't ask on its own.
            if (shortcuts.hasPending) channel.invokeMethod("pending", null)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.aw.huda/app_icon")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") result.success(HudaAppIcon.choose(applicationContext, call.arguments as? String))
                else result.notImplemented()
            }

        val locationSource = LocationSource(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "isLocationServiceEnabled" ->
                            result.success(
                                LocationSupport.isLocationServiceEnabled(applicationContext)
                            )

                        "openLocationSettings" ->
                            result.success(LocationSupport.openLocationSettings(this))

                        "getLastKnownPosition" ->
                            locationSource.getLastKnownPosition { map ->
                                runOnUiThread { result.success(map) }
                            }

                        "getCurrentPosition" ->
                            locationSource.getCurrentPosition(
                                { map -> runOnUiThread { result.success(map) } },
                                { code, msg -> runOnUiThread { result.error(code, msg, null) } },
                            )

                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    android.util.Log.e("HudaLocation", "location channel error", e)
                    runOnUiThread { result.error("LOCATION_ERROR", e.message, null) }
                }
            }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LOCATION_UPDATES_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                val distanceFilter = ((arguments as? Map<*, *>)
                    ?.get("distanceFilter") as? Number)?.toFloat() ?: 0f
                locationSource.startPositionUpdates(
                    distanceFilterMeters = distanceFilter.coerceAtLeast(0f),
                    onResult = { map -> runOnUiThread { events.success(map) } },
                    onError = { code, message ->
                        runOnUiThread { events.error(code, message, null) }
                    },
                )
            }

            override fun onCancel(arguments: Any?) {
                locationSource.stopPositionUpdates()
            }
        })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRAYER_LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "resolveTimeZone") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val latitude = call.argument<Number>("latitude")?.toDouble()
                val longitude = call.argument<Number>("longitude")?.toDouble()
                val countryCode = call.argument<String>("countryCode")
                if (latitude == null || longitude == null) {
                    result.error("INVALID_COORDINATES", "Missing latitude/longitude", null)
                    return@setMethodCallHandler
                }
                CoroutineScope(Dispatchers.IO).launch {
                    val zone = PrayerLocationTimeZoneResolver.resolve(
                        latitude,
                        longitude,
                        countryCode = countryCode,
                    )
                    withContext(Dispatchers.Main) {
                        if (zone == null) {
                            result.error(
                                "TIME_ZONE_UNAVAILABLE",
                                "No IANA timezone boundary found for the coordinates",
                                null,
                            )
                        } else {
                            result.success(zone)
                        }
                    }
                }
            }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PRAYER_LOCATION_MONITOR_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> result.success(
                    PrayerTravelReliabilityManager.sync(
                        applicationContext,
                        requestedEnabled = call.argument<Boolean>("enabled"),
                        requestedMode = call.argument<String>("locationMode"),
                    ),
                )

                "consumeCandidate" -> result.success(
                    com.aw.huda.widget.prayer.PrayerWidgetRepository.consumeCandidate(applicationContext, call.arguments as? String),
                )
                "status" -> result.success(
                    PrayerTravelReliabilityManager.status(applicationContext),
                )

                "backgroundPermissionOptionLabel" -> result.success(
                    LocationSupport.backgroundPermissionOptionLabel(applicationContext),
                )

                else -> result.notImplemented()
            }
        }

        // Widget channel
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "refreshQuranWidget" -> {
                    CoroutineScope(Dispatchers.Main.immediate).launch {
                        try {
                            QuranWidgetUpdater.refreshAll(applicationContext)
                            result.success(true)
                        } catch (e: Exception) {
                            android.util.Log.e("HudaQuranWidget", "Failed to refresh widget", e)
                            result.error("UPDATE_ERROR", e.message, null)
                        }
                    }
                }

                "updatePrayerWidget" -> {
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            val appCtx = applicationContext
                            // Every committed prayer setting comes through here.
                            runCatching { PrayerCountdownController.refresh(appCtx) }
                                .onFailure { android.util.Log.w("PrayerCountdown", "refresh failed", it) }
                            val update = PrayerWidgetUpdater.updateAll(appCtx)
                            val response = update.toPlatformMap()
                            withContext(Dispatchers.Main) { result.success(response) }
                        } catch (e: Exception) {
                            println("❌ Failed to update prayer widget: ${e.message}")
                            e.printStackTrace()
                            withContext(Dispatchers.Main) {
                                result.error("PRAYER_UPDATE_ERROR", e.message, null)
                            }
                        }
                    }
                }

                "syncPrayerTravelMonitoring" -> {
                    PrayerTravelReliabilityManager.sync(applicationContext)
                    result.success(true)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PRAYER_COUNTDOWN_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "apply" -> CoroutineScope(Dispatchers.IO).launch {
                    try {
                        PrayerCountdownController.refresh(applicationContext)
                        val status = PrayerCountdownController.status(applicationContext)
                        withContext(Dispatchers.Main) { result.success(status) }
                    } catch (e: Exception) {
                        android.util.Log.e("PrayerCountdown", "apply failed", e)
                        withContext(Dispatchers.Main) {
                            result.error("COUNTDOWN_ERROR", e.message, null)
                        }
                    }
                }

                "status" -> CoroutineScope(Dispatchers.IO).launch {
                    val status = PrayerCountdownController.status(applicationContext)
                    withContext(Dispatchers.Main) { result.success(status) }
                }

                "openSettings" -> {
                    val intent = PrayerCountdownSettingsIntents.forTarget(
                        applicationContext,
                        call.argument<String>("target"),
                    )
                    result.success(
                        runCatching { startActivity(intent); true }.getOrDefault(false),
                    )
                }

                else -> result.notImplemented()
            }
        }

        // Miqaat Lock channel
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MiqaatLockMethodHandler.CHANNEL_NAME
        ).setMethodCallHandler(MiqaatLockMethodHandler(this))

        // Share sheets: "Save image" to Pictures/Huda.
        val gallery = GalleryImageSaver(this)
        galleryImageSaver = gallery
        galleryChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GalleryImageSaver.CHANNEL_NAME,
        ).also { it.setMethodCallHandler(gallery) }

        // Video sharing: native H.264 + AAC encoder (com.aw.huda/video) and the
        // render jobs' foreground service (com.aw.huda/video_jobs). Both live
        // with the engine, not this Activity, so a render survives it.
        videoChannel = VideoEncoderChannel.attach(flutterEngine)
        VideoJobsChannel.attach(flutterEngine, applicationContext)

        PrayerTravelReliabilityManager.sync(applicationContext)

        // Crash-report collection (com.aw.huda/diagnostics).
        com.aw.huda.diagnostics.DiagnosticsChannel.register(flutterEngine, applicationContext)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        galleryChannel?.setMethodCallHandler(null)
        galleryChannel = null
        galleryImageSaver?.detach()
        galleryImageSaver = null
        // The video channels are disposed with the engine (EngineScoped).
        videoChannel = null
        shortcutsChannel?.setMethodCallHandler(null)
        shortcutsChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (galleryImageSaver?.onPermissionResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}

/**
 * App-icon shortcut taps, recorded at the activity boundary so a tap that
 * restarts the activity (or arrives before Dart listens) isn't lost. Ids are
 * checked: the activity is exported, so other apps can send anything.
 */
internal class PendingShortcuts {
    private val actions = arrayListOf<String>()
    val hasPending get() = actions.isNotEmpty()

    fun onCreate(intent: Intent, state: Bundle?) {
        val action = shortcut(intent)
        if (state != null) {
            state.getStringArrayList(STATE_KEY)?.filterTo(actions) { it in HudaShortcuts.ids }
        } else if (action != null && (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0) {
            actions.add(action)
        }
    }

    /** Whether [intent] was a shortcut tap. */
    fun onNewIntent(intent: Intent): Boolean {
        val action = shortcut(intent) ?: return false
        actions.add(action)
        return true
    }

    private fun shortcut(intent: Intent): String? {
        val id = intent.getStringExtra(HudaShortcuts.EXTRA_SHORTCUT)
            ?: intent.getStringExtra(HudaShortcuts.LEGACY_EXTRA)?.let { HudaShortcuts.legacy[it] }
        intent.removeExtra(HudaShortcuts.EXTRA_SHORTCUT)
        intent.removeExtra(HudaShortcuts.LEGACY_EXTRA)
        if (intent.action == Intent.ACTION_RUN && id != null && id in HudaShortcuts.ids) return id
        return null
    }

    fun save(state: Bundle) = state.putStringArrayList(STATE_KEY, ArrayList(actions))

    fun takePending(): List<String> = actions.toList().also { actions.clear() }

    private companion object {
        const val STATE_KEY = "com.aw.huda.pendingShortcuts"
    }
}
