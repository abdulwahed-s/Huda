package com.aw.huda.video

import io.flutter.embedding.engine.FlutterEngine
import java.util.WeakHashMap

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
                dispose(value)
            }
        })
        return value
    }
}
