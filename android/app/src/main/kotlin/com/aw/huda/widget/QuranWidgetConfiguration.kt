package com.aw.huda.widget

internal data class QuranWidgetConfiguration(
    val language: String = "auto",
    val visualTheme: String = "auto",
    val ayahTextSize: Int = 100,
    val translationTextSize: Int = 100,
    // Fitting is always on in the home-screen widget now; these remain for
    // the Samsung lock-screen verse, which reads them.
    val ayahAutoFit: Boolean = true,
    val translationAutoFit: Boolean = true,
    val ayahBold: Boolean = false,
    val translationBold: Boolean = false,
    val rotationOffset: Long = 0L,
    val locale: String = "en",
    val appThemeName: String = "teal",
    val appThemeMode: String = "light",
    /** `quranWidgetColors`: light and dark colours computed by the app. */
    val colors: String = "",
    /** `light`, `dark` or `system` (follow the device). */
    val appearance: String = "system",
)

internal data class QuranWidgetReactiveState(
    val configuration: QuranWidgetConfiguration,
    val refreshRevision: Long,
)
