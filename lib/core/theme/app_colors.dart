import 'package:material_ui/material_ui.dart';
import 'package:huda/l10n/app_localizations.dart';

/// The palettes, in hue order (the picker shows them in this order).
/// Saved by name; `AppColors.fromStorage` moves retired names.
enum AppColorTheme {
  teal,
  green,
  blue,
  indigo,
  purple,
  pink,
  red,
  orange,
  gold,
  brown,
  maroon,
  olive,
  petrol,
  silver,
  ink,
}

class AppColors {
  static const AppColorTheme defaultTheme = AppColorTheme.teal;

  static const Map<AppColorTheme, AppColorScheme> _colorSchemes = {
    AppColorTheme.purple: AppColorScheme(
      own: Color(0xFFBDA9D1),
      ownInk: Color(0xFF683597),
      primary: Color(0xFF6B21A8),
      primaryVariant: Color(0xFF9333EA),
      primaryLight: Color(0xFF9D7FD6),
      primaryDark: Color(0xFF4C1D95),
      accent: Color(0xFF8B5CF6),
      accentDark: Color(0xFF6D28D9),
      primaryExtraLight: Color(0xFFE0D3E0),
      primarySurface: Color(0xFF9B7C9B),
      darkGradientStart: Color(0xFF1A0A1A),
      darkGradientMid: Color(0xFF2D1B2D),
      darkGradientEnd: Color(0xFF4A2C4A),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A1A2A),
    ),
    AppColorTheme.green: AppColorScheme(
      own: Color(0xFFA9D1B4),
      ownInk: Color(0xFF1D6332),
      primary: Color(0xFF166534),
      primaryVariant: Color(0xFF22C55E),
      primaryLight: Color(0xFF4ADE80),
      primaryDark: Color(0xFF14532D),
      accent: Color(0xFF10B981),
      accentDark: Color(0xFF059669),
      primaryExtraLight: Color(0xFFD1FAE5),
      primarySurface: Color(0xFF34D399),
      darkGradientStart: Color(0xFF0A1A0F),
      darkGradientMid: Color(0xFF1B2D20),
      darkGradientEnd: Color(0xFF2C4A35),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF1A2A1F),
    ),
    AppColorTheme.blue: AppColorScheme(
      own: Color(0xFFA8BCD2),
      ownInk: Color(0xFF275586),
      primary: Color(0xFF1D4E89),
      primaryVariant: Color(0xFF3B82F6),
      primaryLight: Color(0xFF60A5FA),
      primaryDark: Color(0xFF1E1B4B),
      accent: Color(0xFF2563EB),
      accentDark: Color(0xFF1D4ED8),
      primaryExtraLight: Color(0xFFDBEAFE),
      primarySurface: Color(0xFF6366F1),
      darkGradientStart: Color(0xFF0A0F1A),
      darkGradientMid: Color(0xFF1B202D),
      darkGradientEnd: Color(0xFF2C354A),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF1A1F2A),
    ),
    AppColorTheme.red: AppColorScheme(
      own: Color(0xFFD2ADA8),
      ownInk: Color(0xFF953223),
      primary: Color(0xFF991B1B),
      primaryVariant: Color(0xFFEF4444),
      primaryLight: Color(0xFFF87171),
      primaryDark: Color(0xFF7F1D1D),
      accent: Color(0xFFDC2626),
      accentDark: Color(0xFFB91C1C),
      primaryExtraLight: Color(0xFFFEE2E2),
      primarySurface: Color(0xFFF87171),
      darkGradientStart: Color(0xFF1A0A0A),
      darkGradientMid: Color(0xFF2D1B1B),
      darkGradientEnd: Color(0xFF4A2C2C),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A1A1A),
    ),
    AppColorTheme.orange: AppColorScheme(
      own: Color(0xFFD5B9A5),
      ownInk: Color(0xFF85400F),
      primary: Color(0xFFA4450E),
      primaryVariant: Color(0xFFF97316),
      primaryLight: Color(0xFFFB923C),
      primaryDark: Color(0xFF7C2D12),
      accent: Color(0xFFEA580C),
      accentDark: Color(0xFFD97706),
      primaryExtraLight: Color(0xFFFED7AA),
      primarySurface: Color(0xFFFB923C),
      darkGradientStart: Color(0xFF1A0F0A),
      darkGradientMid: Color(0xFF2D201B),
      darkGradientEnd: Color(0xFF4A352C),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A1F1A),
    ),
    AppColorTheme.teal: AppColorScheme(
      own: Color(0xFFADCCC3),
      ownInk: Color(0xFF17635C),
      primary: Color(0xFF134E4A),
      primaryVariant: Color(0xFF14B8A6),
      primaryLight: Color(0xFF5EEAD4),
      primaryDark: Color(0xFF042F2E),
      accent: Color(0xFF0D9488),
      accentDark: Color(0xFF0F766E),
      primaryExtraLight: Color(0xFFCCFDF7),
      primarySurface: Color(0xFF2DD4BF),
      darkGradientStart: Color(0xFF0A1A18),
      darkGradientMid: Color(0xFF1B2D2A),
      darkGradientEnd: Color(0xFF2C4A46),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF1A2A26),
    ),
    AppColorTheme.indigo: AppColorScheme(
      own: Color(0xFFA7A7D2),
      ownInk: Color(0xFF404096),
      primary: Color(0xFF312E81),
      primaryVariant: Color(0xFF6366F1),
      primaryLight: Color(0xFF818CF8),
      primaryDark: Color(0xFF1E1B4B),
      accent: Color(0xFF4F46E5),
      accentDark: Color(0xFF4338CA),
      primaryExtraLight: Color(0xFFE0E7FF),
      primarySurface: Color(0xFF8B5CF6),
      darkGradientStart: Color(0xFF0F0A1A),
      darkGradientMid: Color(0xFF201B2D),
      darkGradientEnd: Color(0xFF352C4A),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF1F1A2A),
    ),
    AppColorTheme.pink: AppColorScheme(
      own: Color(0xFFD1A9BE),
      ownInk: Color(0xFF91275F),
      primary: Color(0xFF9A1973),
      primaryVariant: Color(0xFFEC4899),
      primaryLight: Color(0xFFF472B6),
      primaryDark: Color(0xFF831843),
      accent: Color(0xFFDB2777),
      accentDark: Color(0xFFBE185D),
      primaryExtraLight: Color(0xFFFCE7F3),
      primarySurface: Color(0xFFF472B6),
      darkGradientStart: Color(0xFF1A0A14),
      darkGradientMid: Color(0xFF2D1B26),
      darkGradientEnd: Color(0xFF4A2C3E),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A1A26),
    ),
    AppColorTheme.brown: AppColorScheme(
      own: Color(0xFFC8BBB1),
      ownInk: Color(0xFF6C503D),
      primary: Color(0xFF5D463C),
      primaryVariant: Color(0xFF8D6E63),
      primaryLight: Color(0xFFA1887F),
      primaryDark: Color(0xFF3E2723),
      accent: Color(0xFF795548),
      accentDark: Color(0xFF4E342E),
      primaryExtraLight: Color(0xFFEFEBE9),
      primarySurface: Color(0xFFA1887F),
      darkGradientStart: Color(0xFF1A100C),
      darkGradientMid: Color(0xFF2D211B),
      darkGradientEnd: Color(0xFF4A372C),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A201A),
    ),
    // Yellow and cream merged (2026-11-13): they read as one color.
    AppColorTheme.gold: AppColorScheme(
      primary: Color(0xFF9A6B12),
      primaryVariant: Color(0xFFD4A537),
      primaryLight: Color(0xFFE8C872),
      primaryDark: Color(0xFF6B4A0C),
      accent: Color(0xFFC08A1E),
      accentDark: Color(0xFF8F6514),
      primaryExtraLight: Color(0xFFFDF3D7),
      primarySurface: Color(0xFFF0D58C),
      darkGradientStart: Color(0xFF1A160B),
      darkGradientMid: Color(0xFF2D281A),
      darkGradientEnd: Color(0xFF4A412B),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2A2518),
    ),
    AppColorTheme.maroon: AppColorScheme(
      own: Color(0xFFCDADB4),
      ownInk: Color(0xFF82263B),
      primary: Color(0xFF63172B),
      primaryVariant: Color(0xFFA33351),
      primaryLight: Color(0xFFC5778C),
      primaryDark: Color(0xFF45101E),
      accent: Color(0xFFAC3A58),
      accentDark: Color(0xFF862D45),
      primaryExtraLight: Color(0xFFF3E2E7),
      primarySurface: Color(0xFFC98295),
      darkGradientStart: Color(0xFF190B0F),
      darkGradientMid: Color(0xFF32151D),
      darkGradientEnd: Color(0xFF522330),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF2E141B),
    ),
    AppColorTheme.olive: AppColorScheme(
      own: Color(0xFFC7CAAF),
      ownInk: Color(0xFF525B1A),
      primary: Color(0xFF49541C),
      primaryVariant: Color(0xFF8B9B3B),
      primaryLight: Color(0xFFAFBD6B),
      primaryDark: Color(0xFF333B14),
      accent: Color(0xFF8EA145),
      accentDark: Color(0xFF6F7D36),
      primaryExtraLight: Color(0xFFEFF3E2),
      primarySurface: Color(0xFFBBC982),
      darkGradientStart: Color(0xFF16190B),
      darkGradientMid: Color(0xFF2C3215),
      darkGradientEnd: Color(0xFF495223),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF292E14),
    ),
    AppColorTheme.petrol: AppColorScheme(
      own: Color(0xFFABC9CE),
      ownInk: Color(0xFF1A5970),
      primary: Color(0xFF14495D),
      primaryVariant: Color(0xFF3089A6),
      primaryLight: Color(0xFF6EAEC4),
      primaryDark: Color(0xFF0E3341),
      accent: Color(0xFF378FAE),
      accentDark: Color(0xFF2B6F88),
      primaryExtraLight: Color(0xFFE2EEF3),
      primarySurface: Color(0xFF82B6C9),
      darkGradientStart: Color(0xFF0B1519),
      darkGradientMid: Color(0xFF152A32),
      darkGradientEnd: Color(0xFF234652),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF14272E),
    ),
    AppColorTheme.silver: AppColorScheme(
      own: Color(0xFFCCD3DB),
      ownInk: Color(0xFF57606B),
      primary: Color(0xFF454C54),
      primaryVariant: Color(0xFFBEC6D0),
      primaryLight: Color(0xFFA8B2BD),
      primaryDark: Color(0xFF30353B),
      accent: Color(0xFF6A727C),
      accentDark: Color(0xFF525960),
      primaryExtraLight: Color(0xFFE9EAED),
      primarySurface: Color(0xFF9DA5AF),
      darkGradientStart: Color(0xFF101214),
      darkGradientMid: Color(0xFF202327),
      darkGradientEnd: Color(0xFF353A41),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF1E2124),
      depth: PaletteDepth.silver,
    ),
    AppColorTheme.ink: AppColorScheme(
      own: Color(0xFFD8D1C0),
      ownInk: Color(0xFF5D5746),
      primary: Color(0xFF1C1B17),
      primaryVariant: Color(0xFF534E46),
      primaryLight: Color(0xFF958F83),
      primaryDark: Color(0xFF131310),
      accent: Color(0xFF7A796B),
      accentDark: Color(0xFF5F5E54),
      primaryExtraLight: Color(0xFFECECE9),
      primarySurface: Color(0xFFADAC9F),
      darkGradientStart: Color(0xFF131310),
      darkGradientMid: Color(0xFF272621),
      darkGradientEnd: Color(0xFF3F3F36),
      darkCardBackground: Color(0xFF1A1A1A),
      lightSurface: Color(0xFFFFFDF7),
      darkText: Color(0xFFF8FAFC),
      lightText: Color(0xFF2C2C2C),
      darkTabBackground: Color(0xFF24231E),
      depth: PaletteDepth.ink,
    ),
  };

  static AppColorScheme getColorScheme(AppColorTheme theme) {
    return _colorSchemes[theme] ?? _colorSchemes[defaultTheme]!;
  }

  static AppColorTheme fromStorage(
    String? storedTheme, {
    AppColorTheme fallback = defaultTheme,
  }) {
    // Retired palettes: gray became cream, then yellow and cream became
    // gold.
    const retired = {'gray', 'yellow', 'cream'};
    final name = storedTheme?.replaceFirst('AppColorTheme.', '');
    if (retired.contains(name)) return AppColorTheme.gold;

    return AppColorTheme.values.firstWhere(
      (theme) => theme.toString() == storedTheme || theme.name == storedTheme,
      orElse: () => fallback,
    );
  }

  static List<AppColorTheme> get availableThemes => AppColorTheme.values;

  static String getThemeName(AppColorTheme theme, BuildContext context) {
    switch (theme) {
      case AppColorTheme.purple:
        return AppLocalizations.of(context)!.purple;
      case AppColorTheme.green:
        return AppLocalizations.of(context)!.green;
      case AppColorTheme.blue:
        return AppLocalizations.of(context)!.blue;
      case AppColorTheme.red:
        return AppLocalizations.of(context)!.red;
      case AppColorTheme.orange:
        return AppLocalizations.of(context)!.orange;
      case AppColorTheme.teal:
        return AppLocalizations.of(context)!.teal;
      case AppColorTheme.indigo:
        return AppLocalizations.of(context)!.indigo;
      case AppColorTheme.pink:
        return AppLocalizations.of(context)!.pink;
      case AppColorTheme.gold:
        return AppLocalizations.of(context)!.goldTheme;
      case AppColorTheme.brown:
        return AppLocalizations.of(context)!.brown;
      case AppColorTheme.maroon:
        return AppLocalizations.of(context)!.maroonTheme;
      case AppColorTheme.olive:
        return AppLocalizations.of(context)!.oliveTheme;
      case AppColorTheme.petrol:
        return AppLocalizations.of(context)!.petrolTheme;
      case AppColorTheme.silver:
        return AppLocalizations.of(context)!.silverTheme;
      case AppColorTheme.ink:
        return AppLocalizations.of(context)!.inkTheme;
    }
  }
}

/// What the details are made of: the logo, small titles, icons and lines.
/// "Details" under the colors (Settings, Appearance); `HudaTheme.giltFor`
/// has the tones.
enum HudaDetails {
  /// "My color": the palette's own light shade.
  own,
  gold,
  silver,
  rose,
  copper;

  static const storageKey = 'color_details';

  /// The saved choice; null until someone makes one, when each palette
  /// starts on [startOf] it.
  static HudaDetails? fromStorage(String? name) =>
      values.where((details) => details.name == name).firstOrNull;

  /// Gold, as Huda always was; the silver palette starts on silver (owner,
  /// 2026-12-24).
  static HudaDetails startOf(AppColorTheme theme) =>
      theme == AppColorTheme.silver ? silver : gold;
}

/// How deep a palette's chrome sits, as HSL lightness: the band's top, its
/// bottom, and the lit controls.
///
/// Every palette shares [standard]: at night any deeper and neighbouring
/// hues (red, pink, orange) collapse into the same near-black (owner,
/// 2026-11-13). The two without a hue need their own, or both read as the
/// same dark gray: [silver] sits higher, [ink] lower.
enum PaletteDepth {
  standard(day: (0.14, 0.22, 0.22), night: (0.11, 0.17, 0.26)),
  silver(day: (0.20, 0.31, 0.31), night: (0.15, 0.24, 0.34)),
  ink(day: (0.06, 0.115, 0.115), night: (0.045, 0.085, 0.20));

  const PaletteDepth({required this.day, required this.night});

  final (double, double, double) day;
  final (double, double, double) night;
}

class AppColorScheme {
  /// "My color" details (see [HudaDetails.own]): the palette's own light
  /// shade, on the chrome and on night pages ([own]) and on light pages
  /// ([ownInk]). The gold palette has none: its own shade is gold.
  ///
  /// Calm on purpose, about half the hue's strength: a full light teal glows
  /// aqua and reads as blue (owner, 2026-12-25).
  final Color? own;
  final Color? ownInk;

  final PaletteDepth depth;

  final Color primary;
  final Color primaryVariant;
  final Color primaryLight;
  final Color primaryDark;
  final Color accent;
  final Color accentDark;

  final Color primaryExtraLight;
  final Color primarySurface;
  final Color darkGradientStart;
  final Color darkGradientMid;
  final Color darkGradientEnd;

  final Color darkCardBackground;
  final Color lightSurface;
  final Color darkText;
  final Color lightText;
  final Color darkTabBackground;

  const AppColorScheme({
    this.own,
    this.ownInk,
    this.depth = PaletteDepth.standard,
    required this.primary,
    required this.primaryVariant,
    required this.primaryLight,
    required this.primaryDark,
    required this.accent,
    required this.accentDark,
    required this.primaryExtraLight,
    required this.primarySurface,
    required this.darkGradientStart,
    required this.darkGradientMid,
    required this.darkGradientEnd,
    required this.darkCardBackground,
    required this.lightSurface,
    required this.darkText,
    required this.lightText,
    required this.darkTabBackground,
  });
}
