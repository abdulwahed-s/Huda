import 'package:material_ui/material_ui.dart';

@immutable
class HudaSpace {
  const HudaSpace();

  double get xxs => 4;
  double get xs => 8;
  double get sm => 12;
  double get md => 16;
  double get lg => 20;
  double get xl => 24;
  double get xxl => 32;
  double get xxxl => 40;
  double get huge => 48;
  double get giant => 64;

  double gutter(double width) => width >= 840 ? 32 : (width >= 600 ? 24 : 16);
}

@immutable
class HudaRadii {
  const HudaRadii();

  double get sm => 6;

  double get md => 12;

  double get lg => 16;

  double get xl => 24;

  BorderRadius get card => BorderRadius.circular(lg);
  BorderRadius get control => BorderRadius.circular(md);
}

@immutable
class HudaMotion {
  const HudaMotion();

  Duration get short => const Duration(milliseconds: 150);

  Duration get medium => const Duration(milliseconds: 250);

  Duration get long => const Duration(milliseconds: 400);

  Duration get ambient => const Duration(seconds: 6);

  Curve get standard => Curves.easeOutCubic;
  Curve get emphasized => Curves.easeInOutCubicEmphasized;

  Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

@immutable
class HudaStrokes {
  const HudaStrokes();

  double get hairline => 1;
  double get fine => 1.5;
  double get bold => 2.5;
}

@immutable
class HudaElevation {
  const HudaElevation();

  double get card => 0;
  double get raised => 3;
  double get overlay => 6;
}

enum OrnamentRender {
  line,

  filled,

  luminous,
}

@immutable
class HudaTokens extends ThemeExtension<HudaTokens> {
  const HudaTokens({
    required this.chrome,
    required this.chromeEnd,
    required this.onChrome,
    required this.onChromeMuted,
    required this.lit,
    required this.gilt,
    required this.ornament,
    required this.ornamentQuiet,
    required this.night,
    this.pureBlack = false,
  });

  HudaSpace get space => const HudaSpace();
  HudaRadii get radius => const HudaRadii();
  HudaMotion get motion => const HudaMotion();
  HudaStrokes get stroke => const HudaStrokes();
  HudaElevation get elevation => const HudaElevation();

  final Color chrome;
  final Color chromeEnd;
  final Color onChrome;
  final Color onChromeMuted;

  final Color lit;

  final Color gilt;

  Color get sunlight {
    final details = HSLColor.fromColor(gilt);
    return details.hue <= 50 && details.saturation > 0.45
        ? gilt
        : const Color(0xFFE0C388);
  }

  final Color ornament;
  final Color ornamentQuiet;

  final ThemeData Function() night;

  final bool pureBlack;

  LinearGradient get chromeGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [chrome, chromeEnd],
  );

  LinearGradient get bandGradient => pureBlack
      ? LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [chromeEnd, chrome, Colors.black],
          stops: const [0, 0.45, 1],
        )
      : chromeGradient;

  @override
  HudaTokens copyWith({
    Color? chrome,
    Color? chromeEnd,
    Color? onChrome,
    Color? onChromeMuted,
    Color? lit,
    Color? gilt,
    Color? ornament,
    Color? ornamentQuiet,
    bool? pureBlack,
  }) => HudaTokens(
    chrome: chrome ?? this.chrome,
    chromeEnd: chromeEnd ?? this.chromeEnd,
    onChrome: onChrome ?? this.onChrome,
    onChromeMuted: onChromeMuted ?? this.onChromeMuted,
    lit: lit ?? this.lit,
    gilt: gilt ?? this.gilt,
    ornament: ornament ?? this.ornament,
    ornamentQuiet: ornamentQuiet ?? this.ornamentQuiet,
    night: night,
    pureBlack: pureBlack ?? this.pureBlack,
  );

  @override
  HudaTokens lerp(HudaTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return HudaTokens(
      chrome: c(chrome, other.chrome),
      chromeEnd: c(chromeEnd, other.chromeEnd),
      onChrome: c(onChrome, other.onChrome),
      onChromeMuted: c(onChromeMuted, other.onChromeMuted),
      lit: c(lit, other.lit),
      gilt: c(gilt, other.gilt),
      ornament: c(ornament, other.ornament),
      ornamentQuiet: c(ornamentQuiet, other.ornamentQuiet),
      night: t < 0.5 ? night : other.night,
      pureBlack: t < 0.5 ? pureBlack : other.pureBlack,
    );
  }
}

@immutable
class HudaTypeRoles extends ThemeExtension<HudaTypeRoles> {
  const HudaTypeRoles({
    required this.ayah,
    required this.dhikr,
    required this.hadith,
    required this.surahTitle,
    required this.arabicTitle,
    required this.arabicLabel,
    required this.counter,
    required this.eyebrow,
  });

  final TextStyle ayah;

  final TextStyle dhikr;

  final TextStyle hadith;

  final TextStyle surahTitle;

  final TextStyle arabicTitle;

  final TextStyle arabicLabel;

  final TextStyle counter;

  final TextStyle eyebrow;

  @override
  HudaTypeRoles copyWith() => this;

  @override
  HudaTypeRoles lerp(HudaTypeRoles? other, double t) {
    if (other == null) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return HudaTypeRoles(
      ayah: l(ayah, other.ayah),
      dhikr: l(dhikr, other.dhikr),
      hadith: l(hadith, other.hadith),
      surahTitle: l(surahTitle, other.surahTitle),
      arabicTitle: l(arabicTitle, other.arabicTitle),
      arabicLabel: l(arabicLabel, other.arabicLabel),
      counter: l(counter, other.counter),
      eyebrow: l(eyebrow, other.eyebrow),
    );
  }
}

extension HudaThemeContext on BuildContext {
  HudaTokens get tokens => Theme.of(this).extension<HudaTokens>()!;
  HudaTypeRoles get type => Theme.of(this).extension<HudaTypeRoles>()!;
}
