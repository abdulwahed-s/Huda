import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';

/// Lantern's colour tokens for one palette and brightness, taken from the
/// app's own theme so native surfaces (home-screen widgets, companions) paint
/// from the same source as the app instead of keeping their own hex tables.
///
/// Shared by every native surface that needs the palette: compute it here
/// and send it over as hex (see [toJson]), keeping a small fallback table on
/// the native side for before the first sync.
@immutable
class WidgetLanternTokens {
  const WidgetLanternTokens({
    required this.chrome,
    required this.chromeEnd,
    required this.lit,
    required this.gilt,
    required this.ornament,
    required this.onChrome,
    required this.surface,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.notice,
  });

  /// The deep palette tone (chrome bands, plates) and its gradient end.
  final Color chrome;
  final Color chromeEnd;

  /// The lit tone (selected, primary action).
  final Color lit;

  /// The details (gold, or the "Details" choice) on the chrome.
  final Color gilt;

  /// The details on the page (AA on the surface).
  final Color ornament;

  /// Warm off-white text on the chrome.
  final Color onChrome;

  final Color surface;
  final Color onSurface;
  final Color onSurfaceVariant;

  /// The one tone of Huda's notifications ("All colour", owner 2026-12-24):
  /// the palette's light shade on a dark phone, its lit tone on a light one.
  final Color notice;

  factory WidgetLanternTokens.of(
    AppColorTheme colorTheme,
    Brightness brightness, [
    HudaDetails? details,
  ]) {
    final theme = HudaTheme.build(
      colorTheme: colorTheme,
      brightness: brightness,
      details: details,
    );
    final tokens = theme.extension<HudaTokens>()!;
    final scheme = theme.colorScheme;
    return WidgetLanternTokens(
      chrome: tokens.chrome,
      chromeEnd: tokens.chromeEnd,
      lit: tokens.lit,
      gilt: tokens.gilt,
      ornament: tokens.ornament,
      onChrome: tokens.onChrome,
      surface: scheme.surface,
      onSurface: scheme.onSurface,
      onSurfaceVariant: scheme.onSurfaceVariant,
      notice: brightness == Brightness.dark ? scheme.primary : tokens.lit,
    );
  }

  Map<String, String> toJson() => {
    'chrome': hex(chrome),
    'chromeEnd': hex(chromeEnd),
    'lit': hex(lit),
    'gilt': hex(gilt),
    'ornament': hex(ornament),
    'onChrome': hex(onChrome),
    'surface': hex(surface),
    'onSurface': hex(onSurface),
    'onSurfaceVariant': hex(onSurfaceVariant),
    'notice': hex(notice),
  };

  /// The notification tones for a dark and a light phone, for the native
  /// looks (`NativeAlarmLook`, `NativeMiqaatLook`).
  static Map<String, String> notices(AppColorTheme palette) => {
    for (final brightness in Brightness.values)
      brightness.name: hex(WidgetLanternTokens.of(palette, brightness).notice),
  };

  /// `#AARRGGBB`, the form the native widgets parse.
  static String hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
}
