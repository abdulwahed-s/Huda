import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_cells.dart';

/// Settings › Color theme › App icon: Huda's own, or the chosen palette's.
class AppIconPicker extends StatelessWidget {
  const AppIconPicker({
    super.key,
    required this.theme,
    required this.followsColor,
    required this.onChanged,
  });

  final AppColorTheme theme;
  final bool followsColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    SettingsChoiceCell cell(bool follows, String label) => SettingsChoiceCell(
      key: ValueKey('settings-app-icon-${follows ? 'color' : 'huda'}'),
      picture: HudaAppIconImage(
        follows ? theme : null,
        size: SettingsChoiceCell.pictureSize,
      ),
      label: label,
      selected: follows == followsColor,
      onTap: () => onChanged(follows),
    );
    return SettingsChoiceCells([
      cell(false, l10n.huda),
      cell(true, l10n.appIconMyColor),
    ]);
  }
}

/// The app icon as the phone draws it: the gold wordmark on Huda's ink, or
/// on the palette's chrome.
class HudaAppIconImage extends StatelessWidget {
  const HudaAppIconImage(this.palette, {super.key, required this.size});

  /// Null for Huda's own.
  final AppColorTheme? palette;
  final double size;

  static const _ink = (Color(0xFF2C261E), Color(0xFF0E0C0A));

  /// The ground's light and deep ends: the iPhone has a picture for its light
  /// and its dark icons, Android one for both.
  static (Color, Color) groundOf(
    AppColorTheme palette, {
    required TargetPlatform platform,
    required Brightness brightness,
  }) {
    final colors = AppColors.getColorScheme(palette);
    final day = HudaTheme.chromeFor(colors, dark: false);
    final night = HudaTheme.chromeFor(colors, dark: true);
    if (platform != TargetPlatform.iOS) return (day.$2, night.$1);
    final chrome = brightness == Brightness.dark ? night : day;
    return (chrome.$2, chrome.$1);
  }

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context);
    final ios = page.platform == TargetPlatform.iOS;
    final (light, deep) = switch (palette) {
      null || AppColorTheme.ink => _ink,
      final palette => groundOf(
        palette,
        platform: page.platform,
        brightness: page.brightness,
      ),
    };
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.23),
          gradient: LinearGradient(
            begin: ios ? Alignment.topCenter : Alignment.topLeft,
            end: ios ? Alignment.bottomCenter : Alignment.bottomRight,
            colors: [light, deep],
          ),
        ),
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: const LinearGradient(
            begin: Alignment(-0.8, -0.45),
            end: Alignment(0.8, 0.45),
            colors: [Color(0xFFEAD799), Color(0xFFCC9933)],
          ).createShader,
          child: Image.asset(
            'assets/images/huda.png',
            width: size,
            height: size,
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}
