## What's new in 5.1.0

- Step-by-step first-run prayer setup: place → prayer alerts → reliable delivery, with "Not now" on each step.
- Location: permission is asked before location services; Prayer, onboarding, and Qibla continue automatically after returning from Settings.
- Crash reporting on every platform (Dart errors, native crashes, prayer-alert failures). On by default in store builds; opt-in in the Android FOSS build.
- Android: fixed "Huda couldn't start" on Huawei/EMUI phones caused by app preloading; Restart now fully restarts the app.
- Android: the prayer alarm settings show when the full-screen alarm permission is missing.
- iOS: fixed Adhan downloads failing with a misleading "Not enough storage" error.
- Notification taps and quick actions that arrive during startup are no longer lost.
- Quran: recovers from interrupted or failed ayah audio loads.
- Windows and Linux: prayer companion and connectivity failures are handled instead of failing silently.
- Stability fixes across onboarding, permissions, theme/widget refresh, and language switching.
