import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';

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

  final Color chrome;
  final Color chromeEnd;

  final Color lit;

  final Color gilt;

  final Color ornament;

  final Color onChrome;

  final Color surface;
  final Color onSurface;
  final Color onSurfaceVariant;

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

  static Map<String, String> notices(AppColorTheme palette) => {
    for (final brightness in Brightness.values)
      brightness.name: hex(WidgetLanternTokens.of(palette, brightness).notice),
  };

  static String hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
}
