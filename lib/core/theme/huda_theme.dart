import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/core/theme/huda_engraving.dart';
import 'package:huda/core/theme/huda_lantern_border.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_cover.dart';

abstract final class HudaTheme {
  static final _made = <Object, ThemeData>{};
  static const _most = 16;
  @visibleForTesting
  static int get debugKept => _made.length;

  static ThemeData build({
    required AppColorTheme colorTheme,
    required Brightness brightness,
    HudaDetails? details,
    String fontFamily = AppFonts.amiri,
    bool onChrome = false,
    bool pureBlack = false,
  }) {
    final key = (
      colorTheme,
      brightness,
      details ?? HudaDetails.startOf(colorTheme),
      fontFamily,
      onChrome,
      pureBlack,
      defaultTargetPlatform,
    );
    final theme =
        _made.remove(key) ??
        _make(
          colorTheme: colorTheme,
          brightness: brightness,
          details: details,
          fontFamily: fontFamily,
          onChrome: onChrome,
          pureBlack: pureBlack,
        );
    if (_made.length >= _most) _made.remove(_made.keys.first);
    return _made[key] = theme;
  }

  static ThemeData _make({
    required AppColorTheme colorTheme,
    required Brightness brightness,
    required HudaDetails? details,
    required String fontFamily,
    required bool onChrome,
    required bool pureBlack,
  }) {
    final black = pureBlack && brightness == Brightness.dark;
    final palette = AppColors.getColorScheme(colorTheme);
    final metal = details ?? HudaDetails.startOf(colorTheme);
    var scheme = colorScheme(
      palette,
      brightness,
      details: metal,
      pureBlack: black,
    );
    final family = AppFonts.resolve(fontFamily);
    final tokens = _tokens(
      palette,
      scheme,
      details: metal,
      pureBlack: black,
      night: () => _night(colorTheme, metal, fontFamily, pureBlack: black),
    );
    if (onChrome) {
      scheme = scheme.copyWith(
        outline: tokens.onChrome.withValues(alpha: 0.42),
        outlineVariant: tokens.onChrome.withValues(alpha: 0.14),
      );
    }
    final text = _textTheme(scheme, family);
    final roles = _roles(scheme, family);
    final radius = tokens.radius;
    final stroke = tokens.stroke;
    final controlShape = RoundedRectangleBorder(borderRadius: radius.control);
    final litShape = HudaLanternBorder(
      radius: radius.md,
      engraving: tokens.onChrome.withValues(alpha: 0.24),
    );
    final quietShape = HudaLanternBorder(radius: radius.md);
    final surfaceEngraving = tokens.ornament.withValues(
      alpha: brightness == Brightness.light ? 0.32 : 0.27,
    );
    final lit = tokens.lit;
    final mark = brightness == Brightness.dark ? scheme.primary : lit;
    final onChromeOverlay = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.pressed)
          ? Colors.black.withValues(alpha: 0.16)
          : states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)
          ? tokens.onChrome.withValues(alpha: 0.08)
          : null,
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    final buttonText = text.labelLarge;
    OutlineInputBorder field(Color color, [double? width]) =>
        OutlineInputBorder(
          borderRadius: radius.control,
          borderSide: BorderSide(color: color, width: width ?? stroke.hairline),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      splashFactory: InkRipple.splashFactory,
      splashColor: scheme.primary.withValues(alpha: 0.10),
      highlightColor: scheme.primary.withValues(alpha: 0.06),
      hoverColor: scheme.primary.withValues(alpha: 0.05),
      focusColor: scheme.primary.withValues(alpha: 0.10),
      extensions: [tokens, roles],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 2,
        shadowColor: scheme.shadow.withValues(alpha: 0.3),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: HudaSystemUi.over(
          top: brightness,
          bottom: brightness,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: HudaPageTransitions(
            PredictiveBackPageTransitionsBuilder(),
          ),
          TargetPlatform.fuchsia: HudaPageTransitions(
            FadeForwardsPageTransitionsBuilder(),
          ),
          TargetPlatform.iOS: HudaPageTransitions(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.macOS: HudaPageTransitions(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.windows: HudaPageTransitions(
            FadeForwardsPageTransitionsBuilder(),
          ),
          TargetPlatform.linux: HudaPageTransitions(
            FadeForwardsPageTransitionsBuilder(),
          ),
        },
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: scheme.shadow.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(
          borderRadius: radius.card,
          side: BorderSide(
            color: scheme.outlineVariant,
            width: stroke.hairline,
          ),
        ),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: stroke.hairline,
        space: stroke.hairline,
      ),
      listTileTheme: ListTileThemeData(
        shape: controlShape,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 12,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        iconColor: scheme.onSurfaceVariant,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: litShape,
          backgroundColor: lit,
          foregroundColor: tokens.onChrome,
          padding: buttonPadding,
          minimumSize: const Size(48, 48),
          textStyle: buttonText,
        ).copyWith(overlayColor: onChromeOverlay),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: lit,
        foregroundColor: tokens.onChrome,
        splashColor: tokens.onChrome.withValues(alpha: 0.12),
        shape: litShape,
        extendedTextStyle: buttonText,
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 4,
        highlightElevation: 2,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: quietShape,
          padding: buttonPadding,
          minimumSize: const Size(48, 48),
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: quietShape,
          minimumSize: const Size(48, 48),
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: quietShape,
          selectedBackgroundColor: lit,
          selectedForegroundColor: tokens.onChrome,
          side: BorderSide(color: scheme.outline),
          textStyle: text.labelLarge,
          minimumSize: const Size(48, 48),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
        ),
        labelStyle: text.labelLarge!.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? tokens.onChrome
                : scheme.onSurface,
          ),
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide(color: lit)
              : BorderSide(
                  color: onChrome ? scheme.outline : scheme.outlineVariant,
                ),
        ),
        showCheckmark: false,
        backgroundColor: Colors.transparent,
        color: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? lit : Colors.transparent,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        barrierColor: Colors.black54,
        surfaceTintColor: Colors.transparent,
        shape: HudaSurfaceBorder(
          borderRadius: BorderRadius.circular(radius.xl),
          engraving: surfaceEngraving,
        ),
        titleTextStyle: text.titleLarge,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: HudaSurfaceBorder(
          borderRadius: BorderRadius.circular(radius.md),
          side: BorderSide(color: scheme.outlineVariant),
          engraving: surfaceEngraving,
          reach: 58,
          atBottom: true,
        ),
        textStyle: text.bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        modalBarrierColor: Colors.black54,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        shape: HudaSurfaceBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius.xl)),
          engraving: surfaceEngraving,
          reach: 80,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? tokens.onChrome
              : scheme.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? lit
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? lit
              : scheme.onSurfaceVariant,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? lit : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(tokens.onChrome),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide(color: lit, width: stroke.fine)
              : BorderSide(color: scheme.onSurfaceVariant, width: stroke.fine),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? mark
              : scheme.onSurfaceVariant,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.4),
        selectionHandleColor: scheme.primary,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        labelStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: text.labelLarge?.copyWith(color: scheme.primary),
        helperStyle: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        errorStyle: text.bodySmall?.copyWith(color: scheme.error),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: field(scheme.outline),
        enabledBorder: field(scheme.outline),
        disabledBorder: field(scheme.outlineVariant),
        focusedBorder: field(scheme.primary, stroke.fine),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, stroke.fine),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        overlayShape: SliderComponentShape.noOverlay,
        activeTrackColor: mark,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: mark,
        thumbShape: const RoundSliderThumbShape(
          elevation: 0,
          pressedElevation: 0,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: mark,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: Colors.transparent,
        borderRadius: BorderRadius.circular(radius.sm),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: controlShape,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(radius.sm),
        ),
      ),
    );
  }

  static ThemeData insideSurface(ThemeData theme) {
    final tokens = theme.extension<HudaTokens>();
    final filled = theme.filledButtonTheme.style;
    final shape = filled?.shape?.resolve(const {});
    if (tokens == null || shape is! HudaLanternBorder) return theme;
    final alone = HudaLanternBorder(
      radius: shape.radius,
      engraving: tokens.onChrome.withValues(alpha: 0.38),
      rings: false,
    );
    return theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: filled!.copyWith(shape: WidgetStatePropertyAll(alone)),
      ),
      floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
        shape: alone,
      ),
    );
  }

  static ShapeBorder momentShape(ThemeData theme) {
    final shape = theme.dialogTheme.shape;
    return shape is HudaSurfaceBorder
        ? shape.copyWith(reach: 150)
        : shape ?? const RoundedRectangleBorder();
  }

  static AnimationStyle changeAnimation(BuildContext context) {
    const motion = HudaMotion();
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? AnimationStyle.noAnimation
        : AnimationStyle(duration: motion.medium, curve: motion.standard);
  }

  static ThemeData _night(
    AppColorTheme colorTheme,
    HudaDetails details,
    String fontFamily, {
    bool pureBlack = false,
  }) {
    final night = build(
      colorTheme: colorTheme,
      details: details,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      onChrome: true,
      pureBlack: pureBlack,
    );
    return night.copyWith(
      canvasColor: Colors.transparent,
      scaffoldBackgroundColor: pureBlack
          ? Colors.black
          : night.extension<HudaTokens>()!.chrome,
    );
  }

  static ColorScheme colorScheme(
    AppColorScheme palette,
    Brightness brightness, {
    HudaDetails details = HudaDetails.gold,
    bool pureBlack = false,
  }) {
    final dark = brightness == Brightness.dark;
    final gilt = giltFor(palette, details, dark: dark);
    final onGilt = !dark
        ? Colors.white
        : details == HudaDetails.gold
        ? const Color(0xFF241A00)
        : Color.lerp(gilt, Colors.black, 0.86);
    final base = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final neutral = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.neutral,
    );
    if (dark && pureBlack) {
      const page = Colors.black;
      return base.copyWith(
        surface: page,
        surfaceDim: page,
        surfaceBright: const Color(0xFF2A2A2A),
        surfaceContainerLowest: const Color(0xFF0A0A0A),
        surfaceContainerLow: const Color(0xFF121212),
        surfaceContainer: const Color(0xFF181818),
        surfaceContainerHigh: const Color(0xFF202020),
        surfaceContainerHighest: const Color(0xFF282828),
        onSurface: neutral.onSurface,
        onSurfaceVariant: neutral.onSurfaceVariant,
        outline: Color.alphaBlend(base.primary.withValues(alpha: 0.32), page),
        outlineVariant: Color.alphaBlend(
          base.primary.withValues(alpha: 0.16),
          page,
        ),
        tertiary: gilt,
        onTertiary: onGilt,
      );
    }
    return base.copyWith(
      surface: neutral.surface,
      surfaceDim: neutral.surfaceDim,
      surfaceBright: neutral.surfaceBright,
      surfaceContainerLowest: neutral.surfaceContainerLowest,
      surfaceContainerLow: neutral.surfaceContainerLow,
      surfaceContainer: neutral.surfaceContainer,
      surfaceContainerHigh: neutral.surfaceContainerHigh,
      surfaceContainerHighest: neutral.surfaceContainerHighest,
      onSurface: neutral.onSurface,
      onSurfaceVariant: neutral.onSurfaceVariant,
      outline: Color.alphaBlend(
        base.primary.withValues(alpha: dark ? 0.32 : 0.24),
        neutral.surface,
      ),
      outlineVariant: Color.alphaBlend(
        base.primary.withValues(alpha: dark ? 0.16 : 0.10),
        neutral.surface,
      ),
      tertiary: gilt,
      onTertiary: onGilt,
    );
  }

  static Color giltFor(
    AppColorScheme palette,
    HudaDetails details, {
    required bool dark,
  }) => switch (details) {
    HudaDetails.own =>
      (dark ? palette.own : palette.ownInk) ?? _gold(palette, dark: dark),
    HudaDetails.gold => _gold(palette, dark: dark),
    HudaDetails.silver => Color(dark ? 0xFFCDD4DC : 0xFF57606B),
    HudaDetails.rose => Color(dark ? 0xFFEBB9AC : 0xFF8C4A3F),
    HudaDetails.copper => Color(dark ? 0xFFE29A6E : 0xFF8A4A20),
  };

  static Color _gold(AppColorScheme palette, {required bool dark}) {
    const lamp = 44.0;
    final hue = HSLColor.fromColor(palette.primary).hue;
    var delta = (hue - lamp) % 360;
    if (delta > 180) delta -= 360;
    return HSLColor.fromAHSL(
      1,
      palette.depth == PaletteDepth.standard
          ? lamp + (delta * 0.12).clamp(-8.0, 4.0)
          : 42,
      dark ? 0.6 : 0.62,
      dark ? 0.68 : 0.31,
    ).toColor();
  }

  static Color _readable(Color tone, Color ground, double ratio) {
    final on = ground.computeLuminance() + 0.05;
    var hsl = HSLColor.fromColor(tone);
    while ((hsl.toColor().computeLuminance() + 0.05) / on < ratio &&
        hsl.lightness < 0.95) {
      hsl = hsl.withLightness(hsl.lightness + 0.01);
    }
    return hsl.lightness == HSLColor.fromColor(tone).lightness
        ? tone
        : hsl.toColor();
  }

  static Color _chrome(AppColorScheme palette, double lightness) {
    final hsl = HSLColor.fromColor(palette.primary);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.0, 0.72))
        .withLightness(lightness)
        .toColor();
  }

  static (Color, Color) chromeFor(AppColorScheme palette, {required bool dark}) {
    final (top, bottom, _) = dark ? palette.depth.night : palette.depth.day;
    return (_chrome(palette, top), _chrome(palette, bottom));
  }

  static HudaTokens _tokens(
    AppColorScheme palette,
    ColorScheme scheme, {
    required HudaDetails details,
    required ThemeData Function() night,
    bool pureBlack = false,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final (chrome, chromeEnd) = chromeFor(palette, dark: dark);
    final lit = _chrome(
      palette,
      (dark ? palette.depth.night : palette.depth.day).$3,
    );
    const onChrome = Color(0xFFF7F3EA);
    return HudaTokens(
      chrome: chrome,
      chromeEnd: chromeEnd,
      onChrome: onChrome,
      onChromeMuted: onChrome.withValues(alpha: 0.72),
      lit: lit,
      gilt: _readable(
        _readable(giltFor(palette, details, dark: true), chromeEnd, 4.55),
        lit,
        3.05,
      ),
      ornament: scheme.tertiary,
      ornamentQuiet: scheme.tertiary.withValues(alpha: 0.2),
      night: night,
      pureBlack: pureBlack,
    );
  }

  static const _arabicFallback = ['Amiri', 'HudaBengaliDigits'];

  static TextTheme _textTheme(ColorScheme scheme, String? family) {
    const bold = FontWeight.w700;
    const regular = FontWeight.w400;
    TextStyle s(
      double size,
      double height,
      FontWeight weight, {
      double spacing = 0,
    }) => TextStyle(
      fontFamily: family,
      fontFamilyFallback: _arabicFallback,
      fontSize: size,
      height: height,
      fontWeight: weight,
      letterSpacing: spacing,
      color: scheme.onSurface,
      textBaseline: TextBaseline.alphabetic,
      leadingDistribution: TextLeadingDistribution.even,
    );
    return TextTheme(
      displayLarge: s(56, 1.12, regular),
      displayMedium: s(44, 1.15, regular),
      displaySmall: s(36, 1.2, regular),
      headlineLarge: s(32, 1.25, regular, spacing: 0.4),
      headlineMedium: s(28, 1.25, regular),
      headlineSmall: s(24, 1.3, regular),
      titleLarge: s(21, 1.3, bold),
      titleMedium: s(17, 1.35, bold),
      titleSmall: s(15, 1.4, bold),
      bodyLarge: s(17, 1.55, regular),
      bodyMedium: s(15, 1.5, regular),
      bodySmall: s(13, 1.45, regular),
      labelLarge: s(15, 1.3, bold),
      labelMedium: s(13, 1.3, bold),
      labelSmall: s(12, 1.3, regular, spacing: 1.6),
    );
  }

  static HudaTypeRoles _roles(ColorScheme scheme, String? family) {
    final ink = scheme.onSurface;
    return HudaTypeRoles(
      ayah: TextStyle(
        fontFamily: 'uthmanic',
        fontSize: 28,
        height: 2.0,
        color: ink,
      ),
      dhikr: TextStyle(
        fontFamily: 'Amiri',
        fontSize: 28,
        height: 1.9,
        color: ink,
      ),
      hadith: TextStyle(
        fontFamily: 'Amiri',
        fontSize: 22,
        height: 1.95,
        color: ink,
      ),
      surahTitle: TextStyle(fontFamily: 'arsura', fontSize: 34, color: ink),
      arabicTitle: TextStyle(
        fontFamily: 'Amiri',
        fontSize: 22,
        height: 1.75,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      arabicLabel: TextStyle(
        fontFamily: 'Amiri',
        fontSize: 16,
        height: 1.5,
        color: scheme.onSurfaceVariant,
      ),
      counter: TextStyle(
        fontFamily: family,
        fontFamilyFallback: _arabicFallback,
        fontSize: 72,
        height: 1.05,
        color: ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      eyebrow: TextStyle(
        fontFamily: family,
        fontFamilyFallback: _arabicFallback,
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: 2.2,
        color: scheme.tertiary,
      ),
    );
  }
}
