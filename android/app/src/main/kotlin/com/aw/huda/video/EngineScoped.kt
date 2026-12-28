package com.aw.huda.video

import io.flutter.embedding.engine.FlutterEngine
import java.util.WeakHashMap

/**
 * Channels that belong to the engine, not the Activity. Huda's engine is
 * cached by audio_service and can outlive the Activity (the user leaves with
 * Back, or Android recreates the Activity), so a render keeps its encoder
 * sessions and its job channel until the engine itself is destroyed.
 *
 * [once] creates the value the first time an engine asks and disposes it in
 * `onEngineWillDestroy`; a hot restart only calls [restart].
 */
internal object EngineScoped {
    private val values = WeakHashMap<FlutterEngine, MutableMap<String, Any>>()

    @Suppress("UNCHECKED_CAST")
    @Synchronized
    fun <T : Any> once(
        engine: FlutterEngine,
        key: String,
        create: () -> T,
        restart: (T) -> Unit = {},
        dispose: (T) -> Unit,
    ): T {
        val map = values.getOrPut(engine) { mutableMapOf() }
        map[key]?.let { return it as T }
        val value = create()
        map[key] = value
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() = restart(value)

            override fun onEngineWillDestroy() {
                synchronized(this@EngineScoped) { values[engine]?.remove(key) }
                // FlutterEngine.destroy iterates the live listener set here.
                dispose(value)
            }
        })
        return value
    }
}
