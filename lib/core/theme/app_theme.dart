import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';

class AppThemeHelper {
  static ThemeData getLightTheme(AppColorTheme colorTheme, String fontFamily) {
    final colorScheme = AppColors.getColorScheme(colorTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary: colorScheme.primary,
        primaryContainer: colorScheme.primaryLight,
        secondary: colorScheme.accent,
        secondaryContainer: colorScheme.primaryVariant,
        surface: Colors.white,
        error: Colors.red,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Colors.black87,
        onError: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.accent,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        thumbColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.primary.withValues(alpha: 0.3),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return Colors.transparent;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return Colors.grey;
        }),
      ),
      fontFamily: AppFonts.resolve(fontFamily),
    );
  }

  /// [pureBlack]: the "Pure black" setting (see `HudaTheme.build`).
  static ThemeData getDarkTheme(
    AppColorTheme colorTheme,
    String fontFamily, {
    bool pureBlack = false,
  }) {
    final colorScheme = AppColors.getColorScheme(colorTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: pureBlack ? Colors.black : null,
      canvasColor: pureBlack ? Colors.black : null,
      colorScheme: ColorScheme.dark(
        primary: colorScheme.accent,
        primaryContainer: colorScheme.primaryDark,
        secondary: colorScheme.primaryVariant,
        secondaryContainer: colorScheme.accentDark,
        surface: pureBlack ? Colors.black : const Color(0xFF1A1A1A),
        error: Colors.redAccent,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Colors.white,
        onError: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.accent,
          foregroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.accent,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.accent,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.accent,
        thumbColor: colorScheme.accent,
        inactiveTrackColor: colorScheme.accent.withValues(alpha: 0.3),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.accent;
          }
          return Colors.transparent;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.accent;
          }
          return Colors.grey;
        }),
      ),
      fontFamily: AppFonts.resolve(fontFamily),
    );
  }
}
