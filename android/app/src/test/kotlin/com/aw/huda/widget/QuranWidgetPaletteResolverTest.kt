package com.aw.huda.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QuranWidgetPaletteResolverTest {
    @Test
    fun `synced colours resolve per appearance`() {
        val payload = QuranWidgetColors.FALLBACK.replace("#FF0B2D2B", "#FF123456")
        val dark = QuranWidgetColors.resolve(payload, dark = true)
        val light = QuranWidgetColors.resolve(payload, dark = false)

        assertEquals(0xFF123456.toInt(), dark.field)
        assertEquals(0xFFDECB7C.toInt(), dark.rim)
        assertEquals(0x9EDECB7C.toInt(), dark.strapEdge)
        assertEquals(0xFFD1DCDB.toInt(), light.field)
        assertEquals(0xFF0E3936.toInt(), light.ayah)
    }

    @Test
    fun `missing or broken payloads fall back to teal`() {
        val teal = QuranWidgetColors.resolve(null, dark = true)

        assertEquals(0xFF0B2D2B.toInt(), teal.field)
        assertEquals(teal, QuranWidgetColors.resolve("not json", dark = true))
        assertEquals(teal, QuranWidgetColors.resolve("""{"dark":{"field":"#FF000000"}}""", dark = true))
        assertNull(QuranWidgetColors.parse("""{"light":{}}""", dark = false))
    }
}
