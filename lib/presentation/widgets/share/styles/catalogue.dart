import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/huda_ai/huda_ai_share_card.dart';

import '../share_series.dart';
import '../share_style.dart';
import 'art.dart' show Tint;
import 'classic/classic.dart';
import 'day_style.dart';
import 'mushaf_style.dart';
import 'palette.dart';
import 'print_style.dart';

/// D2 changes only the ground and inks. The house owns the noor, type,
/// question, disclaimer, logo and all pagination in both treatments.
class LanternAiStyle extends HudaAiShareStyle {
  const LanternAiStyle(this.mood);
  final Palette mood;
  @override
  String get id => 'ai-lantern/${mood.id}';

  @override
  Widget scope(BuildContext context, Widget child) {
    final theme = Theme.of(context);
    return CustomPaint(
      painter: ClassicScene(
        ClassicArt.sprigs,
        mood,
        Directionality.of(context) == TextDirection.rtl,
        ai: true,
      ),
      child: Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            brightness: mood.dark ? Brightness.dark : Brightness.light,
            surfaceContainerLow: mood.base.at(0),
            surfaceContainerLowest: mood.base.at(0),
            onSurface: mood.ink,
            onSurfaceVariant: mood.quiet,
            tertiary: mood.brass,
            primary: mood.brass,
          ),
        ),
        child: child,
      ),
    );
  }
}

class ShareDesign {
  const ShareDesign(this.variants);
  final List<ShareStyle> variants;
  String get key => variants.first.id.split('/').first;
  String label(AppLocalizations l) => switch (variants.first) {
    MushafStyle() => l.shareMushaf,
    PrintStyle s => s.design.label(l),
    PrayerDayStyle s => s.design.label(l),
    LanternAiStyle() => l.shareSprigs,
    _ => l.hudaAI,
  };
  static Palette? mood(ShareStyle style) => switch (style) {
    MushafStyle s => s.mood,
    PrintStyle s => s.mood,
    PrayerDayStyle s => s.mood,
    LanternAiStyle s => s.mood,
    _ => null,
  };
  bool contains(ShareStyle style) => variants.any((s) => s.id == style.id);
}

abstract final class ShareCatalogue {
  static final choices = [
    for (final design in Design.values)
      ShareDesign([
        for (final mood in design.moods)
          if (design == Design.mashrabiya)
            for (final pattern in LatticePattern.values)
              PrintStyle(design, mood, pattern: pattern)
          else
            PrintStyle(design, mood),
      ]),
    const ShareDesign([HudaAiShareStyle()]),
    ShareDesign([LanternAiStyle(lantern[1]), LanternAiStyle(lantern.first)]),
    for (final design in DayDesign.values)
      ShareDesign([
        for (final mood in design.moods) PrayerDayStyle(design, mood),
      ]),
  ];

  static List<ShareDesign> fitting(ShareContent content) {
    final entries = choices
        .where((d) => d.variants.first.fits(content))
        .toList();
    if (content is QuranShareContent && MushafStyle(lantern.first).fits(content)) {
      entries.insert(1, ShareDesign([
        for (final mood in lantern.take(2)) MushafStyle(mood),
      ]));
    }
    if (entries.isNotEmpty) {
      final primary = fallback(content.kind);
      final index = entries.indexWhere((d) => d.contains(primary));
      if (index > 0) entries.insert(0, entries.removeAt(index));
    }
    return entries;
  }

  static ShareStyle fallback(ShareContentKind kind) => switch (kind) {
    ShareContentKind.cards => PrintStyle(Design.sprigs, almond.first),
    ShareContentKind.quran => PrintStyle(Design.tiles, mosaic.first),
    ShareContentKind.athkar => PrintStyle(Design.sprigs, almond.first),
    ShareContentKind.hadith => PrintStyle(Design.ebru, water.first),
    ShareContentKind.hudaAi => const HudaAiShareStyle(),
    ShareContentKind.prayerCalendar => PrayerDayStyle.standard,
  };

  static ShareStyle read(ShareContent content, {ShareStyle? seed}) {
    final id = ShareStyleMemory.read(content.kind,
        cardId: content is CardShareContent ? content.cardId : null);
    for (final entry in fitting(content)) {
      for (final variant in entry.variants) {
        if (variant.id == id) return variant;
      }
      // Preserve a valid mood when the pattern is missing or retired.
      if (id != null && entry.key == Design.mashrabiya.name) {
        final pair = id.split('/').take(2).join('/');
        for (final variant in entry.variants) {
          if (variant.id == '$pair/${LatticePattern.honeycomb.name}') {
            return variant;
          }
        }
      }
    }
    return seed ?? fallback(content.kind);
  }

  static Set<ShareFont> fonts(
    ShareStyle style,
    ShareContent content,
    String language,
  ) => switch (style) {
    PrintStyle s => s.requiredFonts(content, language),
    PrayerDayStyle s => s.requiredFonts(language),
    _ => const {},
  };
}
