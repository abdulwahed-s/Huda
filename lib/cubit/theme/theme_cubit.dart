import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/app_icon_service.dart';
import 'package:huda/core/services/native_alarm_look.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:huda/core/services/quran_widget_service.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/core/theme/huda_haptics_setting.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_text_scale.dart';
import 'package:huda/core/theme/huda_time_format.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:huda/core/mixins/safe_emit.dart';

class ThemeState {
  final ThemeMode themeMode;
  final double textScaleFactor;
  final AppColorTheme colorTheme;

  /// "Details" (Settings, Appearance): null until someone chooses, when each
  /// palette keeps the details it starts on.
  final HudaDetails? savedDetails;

  HudaDetails get details => savedDetails ?? HudaDetails.startOf(colorTheme);

  final String fontFamily;

  /// The app's "Haptic feedback" switch (Settings).
  final bool hapticsEnabled;

  /// "Pure black" (Settings, Appearance): a black page in dark mode, for
  /// OLED screens. Light mode ignores it.
  final bool pureBlack;

  /// "Numerals" (Settings, Appearance): the digits used across the app.
  final HudaNumerals numerals;

  /// "Time format" (Settings, Appearance): 12- or 24-hour times app-wide.
  final HudaTimeFormat timeFormat;

  /// "App icon" (Settings, Appearance): true for "My color", the palette's
  /// icon; false for Huda's own.
  final bool iconFollowsColor;

  ThemeState({
    required this.themeMode,
    required this.textScaleFactor,
    required this.colorTheme,
    this.savedDetails,
    required this.fontFamily,
    this.hapticsEnabled = true,
    this.pureBlack = false,
    this.numerals = HudaNumerals.automatic,
    this.timeFormat = HudaTimeFormat.automatic,
    this.iconFollowsColor = false,
  });

  ThemeState copyWith({
    ThemeMode? themeMode,
    double? textScaleFactor,
    AppColorTheme? colorTheme,
    HudaDetails? savedDetails,
    String? fontFamily,
    bool? hapticsEnabled,
    bool? pureBlack,
    HudaNumerals? numerals,
    HudaTimeFormat? timeFormat,
    bool? iconFollowsColor,
  }) {
    return ThemeState(
      themeMode: themeMode ?? this.themeMode,
      textScaleFactor: textScaleFactor ?? this.textScaleFactor,
      colorTheme: colorTheme ?? this.colorTheme,
      savedDetails: savedDetails ?? this.savedDetails,
      fontFamily: fontFamily ?? this.fontFamily,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      pureBlack: pureBlack ?? this.pureBlack,
      numerals: numerals ?? this.numerals,
      timeFormat: timeFormat ?? this.timeFormat,
      iconFollowsColor: iconFollowsColor ?? this.iconFollowsColor,
    );
  }
}

class ThemeCubit extends Cubit<ThemeState>
    with SafeEmit<ThemeState> {
  static const _themeKey = 'theme_mode';
  static const _scaleKey = 'text_scale_factor';
  static const _colorThemeKey = 'color_theme';
  static const _fontKey = 'font_family';
  static const _pureBlackKey = 'pure_black';
  static const _iconFollowsColorKey = 'app_icon_follows_color';

  /// Set once the saved text size has been migrated from "replaces the
  /// device's text size" to "relative to it" (see `CombinedTextScaler`).
  static const _scaleRelativeKey = 'text_scale_relative_v1';

  bool isDark = false;

  ThemeCubit()
      : super(ThemeState(
          themeMode: ThemeMode.system,
          textScaleFactor: 1.0,
          colorTheme: AppColors.defaultTheme,
          fontFamily: 'Amiri',
        )) {
    _loadSettings();
  }

  static const double _minScale = 0.5;
  static const double _maxScale = 2.0;

  static double _sanitizeScale(Object? raw) {
    final value = (raw is num) ? raw.toDouble() : 1.0;
    if (value.isNaN || value.isInfinite) return 1.0;
    return value.clamp(_minScale, _maxScale);
  }

  Future<void> _loadSettings() async {
    final prefs = getIt<CacheHelper>();
    final savedMode = prefs.getDataString(key: _themeKey);
    var savedScale = _sanitizeScale(prefs.getData(key: _scaleKey));
    if (prefs.getData(key: _scaleRelativeKey) != true) {
      // One time: keep the effective size the person chose. Fresh installs
      // have nothing saved and start at 1.0 (the device's size).
      if (prefs.getData(key: _scaleKey) != null) {
        savedScale = migrateTextScaleToRelative(
          savedScale,
          deviceScale: WidgetsBinding.instance.platformDispatcher.textScaleFactor,
          min: _minScale,
          max: _maxScale,
        );
        await prefs.saveData(key: _scaleKey, value: savedScale);
      }
      await prefs.saveData(key: _scaleRelativeKey, value: true);
    }
    final savedColorTheme = prefs.getDataString(key: _colorThemeKey);
    final savedFont =
        AppFonts.sanitize(prefs.getDataString(key: _fontKey) ?? AppFonts.amiri);
    final savedHaptics =
        prefs.getData(key: HudaHapticsSetting.storageKey) != false;
    final savedPureBlack = prefs.getData(key: _pureBlackKey) == true;
    final savedNumerals = HudaNumerals.fromStorage(
      prefs.getDataString(key: HudaNumerals.storageKey),
      legacyWidget: prefs.getDataString(key: HudaNumerals.legacyWidgetKey),
    );
    final savedTimeFormat = HudaTimeFormat.fromStorage(
      prefs.getDataString(key: HudaTimeFormat.storageKey),
      legacyWidget: prefs.getDataString(key: HudaTimeFormat.legacyWidgetKey),
    );
    final savedIconFollowsColor =
        prefs.getData(key: _iconFollowsColorKey) == true;
    HudaHapticsSetting.enabled = savedHaptics;

    ThemeMode themeMode;
    if (savedMode == 'light') {
      themeMode = ThemeMode.light;
    } else if (savedMode == 'dark') {
      themeMode = ThemeMode.dark;
    } else {
      themeMode = ThemeMode.system;
    }

    AppColorTheme colorTheme = AppColors.defaultTheme;
    if (savedColorTheme != null) {
      colorTheme = AppColors.fromStorage(savedColorTheme);
    }

    isDark = themeMode == ThemeMode.dark;
    emit(ThemeState(
      themeMode: themeMode,
      textScaleFactor: savedScale,
      colorTheme: colorTheme,
      savedDetails: HudaDetails.fromStorage(
        prefs.getDataString(key: HudaDetails.storageKey),
      ),
      fontFamily: savedFont,
      hapticsEnabled: savedHaptics,
      pureBlack: savedPureBlack,
      numerals: savedNumerals,
      timeFormat: savedTimeFormat,
      iconFollowsColor: savedIconFollowsColor,
    ));
    AppIconService.syncAtLaunch(_icon);
  }

  Future<void> toggleTheme(bool useDark) async {
    final mode = useDark ? ThemeMode.dark : ThemeMode.light;
    isDark = useDark;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, useDark ? 'dark' : 'light');
    emit(state.copyWith(themeMode: mode));

    await _updateWidgetTheme();
  }

  Future<void> useSystemTheme() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_themeKey);
    emit(state.copyWith(themeMode: ThemeMode.system));

    await _updateWidgetTheme();
  }

  Future<void> setTextScaleFactor(double scale) async {
    final safeScale = _sanitizeScale(scale);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_scaleKey, safeScale);

    emit(state.copyWith(textScaleFactor: safeScale));
  }

  Future<void> setColorTheme(AppColorTheme colorTheme) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_colorThemeKey, colorTheme.toString());

    emit(state.copyWith(colorTheme: colorTheme));
    if (state.iconFollowsColor) AppIconService.apply(_icon, settle: true);

    await _updateWidgetTheme();
  }

  /// The "Details" choice: what the logo, small titles, icons and lines are
  /// made of, on every palette.
  Future<void> setDetails(HudaDetails details) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(HudaDetails.storageKey, details.name);
    emit(state.copyWith(savedDetails: details));

    await _updateWidgetTheme();
  }

  AppColorTheme? get _icon => state.iconFollowsColor ? state.colorTheme : null;

  /// The "App icon" choice: Huda's own, or the palette's.
  Future<void> setIconFollowsColor(bool follows) async {
    emit(state.copyWith(iconFollowsColor: follows));
    AppIconService.apply(_icon);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_iconFollowsColorKey, follows);
  }

  Future<void> _updateWidgetTheme() async {
    try {
      await QuranWidgetService.onThemeChanged();
      await PrayerWidgetService.onAppThemeChanged();
      await NativeAlarmLook.publish();
    } catch (error) {
      debugPrint('Could not refresh widget theme: $error');
    }
  }

  Future<void> setFontFamily(String fontFamily) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fontKey, fontFamily);
    emit(state.copyWith(fontFamily: fontFamily));

    await QuranWidgetService.onThemeChanged();
  }

  /// The "Numerals" choice. The native widgets and companions still read
  /// the old widget key, so it carries their closest equivalent.
  Future<void> setNumerals(HudaNumerals numerals) async {
    emit(state.copyWith(numerals: numerals));
    final prefs = getIt<CacheHelper>();
    await prefs.saveData(key: HudaNumerals.storageKey, value: numerals.name);
    await prefs.saveData(
      key: HudaNumerals.legacyWidgetKey,
      value: numerals.legacyWidgetValue,
    );
    await _updateWidgetTheme();
  }

  /// The "Time format" choice. The native widgets and companions still read
  /// the old widget key, so it carries the same value.
  Future<void> setTimeFormat(HudaTimeFormat timeFormat) async {
    emit(state.copyWith(timeFormat: timeFormat));
    final prefs = getIt<CacheHelper>();
    await prefs.saveData(
      key: HudaTimeFormat.storageKey,
      value: timeFormat.name,
    );
    await prefs.saveData(
      key: HudaTimeFormat.legacyWidgetKey,
      value: timeFormat.legacyWidgetValue,
    );
    await _updateWidgetTheme();
  }

  /// The "Pure black" switch. Home-screen widgets don't follow it; the
  /// Adhan alarm screen does.
  Future<void> setPureBlack(bool enabled) async {
    emit(state.copyWith(pureBlack: enabled));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pureBlackKey, enabled);
    await NativeAlarmLook.publish();
  }

  /// The app's "Haptic feedback" switch: `HudaHaptics` follows it at once.
  Future<void> setHapticsEnabled(bool enabled) async {
    HudaHapticsSetting.enabled = enabled;
    emit(state.copyWith(hapticsEnabled: enabled));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(HudaHapticsSetting.storageKey, enabled);
  }
}
