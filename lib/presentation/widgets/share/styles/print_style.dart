import 'package:flutter/material.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/hadith_details/hadith_text.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';

import '../share_image_frame.dart' show shareTextDirection;
import '../share_pagination.dart';
import '../share_style.dart';
import 'art.dart';
import 'card_print.dart';
import 'ebru.dart';
import 'kit.dart';
import 'palette.dart';
import 'quran_layout.dart';

/// Each print shares the paginator and text roles. Its composition, heading,
/// divider, number mark and inks come from the same design and mood.
class PrintStyle extends ShareStyle {
  const PrintStyle(
    this.design,
    this.mood, {
    this.loaded = const {},
    this.pattern = LatticePattern.honeycomb,
    this.cache,
    this.sender,
    this.recipient,
  });
  final Design design;
  final Palette mood;
  final LatticePattern pattern;
  final Set<ShareFont> loaded;
  final EbruCache? cache;
  final String? sender, recipient;

  @override
  bool get signed => sender != null;
  @override
  String get id => design == Design.mashrabiya
      ? '${design.name}/${mood.id}/${pattern.name}'
      : '${design.name}/${mood.id}';

  @override
  bool fits(ShareContent content) =>
      content is QuranShareContent ||
      content is AthkarShareContent ||
      content is HadithShareContent ||
      content is CardShareContent;

  @override
  Future<MemoryImage>? background(
    ShareFormat format,
    double height, {
    bool retry = false,
  }) => design == Design.ebru
      ? (cache ?? EbruCache.instance)
            .margin(mood.id, format, height, retry: retry)
            .then(MemoryImage.new)
      : null;

  @override
  Future<void> invalidateBackground(ShareFormat format, double height) =>
      (cache ?? EbruCache.instance).invalidate(mood.id, format, height);

  bool _short(ShareContent c) =>
      c is QuranShareContent &&
      !c.range &&
      c.texts.isNotEmpty &&
      c.texts.first.text.split(' ').length <= 12 &&
      !c.texts.any((t) => t.kind == ShareTextKind.tafsir);

  bool _glyph(ShareContent c, String lang) =>
      c is QuranShareContent &&
      lang == 'ar' &&
      (design == Design.tiles || design == Design.iznik || design == Design.dome);

  ShareFont? get _heading => switch (design) {
    Design.tiles || Design.sprigs => ShareFont.kufi,
    Design.garland || Design.plaster || Design.iznik => ShareFont.ruqaa,
    Design.mashrabiya => ShareFont.messiri,
    Design.ebru || Design.dome => null,
  };

  static final _arabic = RegExp(
    r'[\u0600-\u06ff\u0750-\u077f\u08a0-\u08ff\ufb50-\ufdff\ufe70-\ufeff]',
  );
  bool _messiri(ShareText t) =>
      (design == Design.garland || design == Design.iznik) &&
      t.kind == ShareTextKind.translation &&
      !_arabic.hasMatch(t.text) &&
      !(t.runs?.any((r) => r.marks.contains(ShareMark.quran)) ?? false);

  Set<ShareFont> requiredFonts(ShareContent c, String language) => c is CardShareContent
      ? {if (language == 'ar') ShareFont.ruqaa}
      : {
          ?_headingFor(c, language),
          if (c.texts.any(_messiri)) ShareFont.messiri,
        };

  String _family(ShareFont? f) =>
      f != null && loaded.contains(f) ? f.family : 'Amiri';

  // The three parallel phrases in 2:152 have editorial line breaks.
  // Keep the source intact for alternate readings and translations.
  String _phrases(ShareContent c, ShareText t) {
    if (c is! QuranShareContent ||
        c.surah != 2 ||
        c.ayah != 152 ||
        !_short(c)) {
      return t.text;
    }
    if (t.kind == ShareTextKind.ayah) {
      final words = t.text.split(' ');
      if (words.length == 6) {
        return [
          for (var i = 0; i < 6; i += 2) words.sublist(i, i + 2).join(' '),
        ].join('\n');
      }
    }
    if (t.kind == ShareTextKind.translation) {
      return t.text
          .replaceFirst(' And ', '\nAnd ')
          .replaceFirst(' and do ', '\nand do ');
    }
    return t.text;
  }

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    if (content is CardShareContent) {
      return cardBlock(content, index, mood, sender != null || recipient != null);
    }
    final t = content.texts[index];
    final range = content is QuranShareContent && content.range;
    final prefix = range && t.kind == ShareTextKind.translation
        ? t.text.indexOf('\u2002')
        : -1;
    final role = shareRoleOf(t);
    final sacred = role == ShareTextRole.sacred;
    final verse = t.kind == ShareTextKind.ayah;
    final latin = role == ShareTextRole.latinProse;
    final display = _messiri(t) && loaded.contains(ShareFont.messiri);
    final family = verse
        ? (content as QuranShareContent).fontFamily
        : display
        ? ShareFont.messiri.family
        : 'Amiri';
    final long = !_short(content);
    final max = switch (role) {
      ShareTextRole.sacred when verse => switch (format) {
        ShareFormat.story => 42.0,
        ShareFormat.square => 34.0,
        _ => 38.0,
      },
      ShareTextRole.sacred => t.kind == ShareTextKind.hadith ? 28.0 : 26.0,
      ShareTextRole.arabicProse => t.quiet ? 18.0 : 21.0,
      ShareTextRole.latinProse => display ? 16.0 : 18.0,
    };
    return ShareBlock(
      role: role,
      text: _phrases(content, t),
      locale: t.kind == ShareTextKind.hadith ? const Locale('ar') : null,
      direction: sacred ? TextDirection.rtl : t.direction,
      gapBefore: design == Design.dome && format == ShareFormat.square
          ? 16
          : long ? 20 : 24,
      endMark: verse ? (s) => range ? 26 : (s * 1.07).roundToDouble() : null,
      textAlign: range && !verse || long && !sacred &&
              (design == Design.ebru || design == Design.mashrabiya)
          ? TextAlign.start
          : TextAlign.center,
      range: SizeRange(ShareTypeScale.min(role), max),
      keepWithNext: t.keepWithNext,
      style: (s) => font(
        family,
        size: s,
        inherit: false,
        color: sacred || range ? mood.ink : mood.quiet,
        height: range
            ? (verse ? 1.72 : latin ? 1.32 : 1.68)
            : verse
            ? 1.84
            : sacred
            ? 1.85
            : latin
            ? (display ? 1.54 : 1.47)
            : 1.8,
      ),
      runs: prefix > 0
          ? [
              ShareRun(t.text.substring(0, prefix),
                  TextStyle(color: mood.brass, fontWeight: FontWeight.bold)),
              ShareRun(t.text.substring(prefix)),
            ]
          : t.runs == null
          ? null
          : [
              for (final r in t.runs!)
                ShareRun(
                  r.text,
                  TextStyle(
                    locale: r.marks.contains(ShareMark.quran) && _arabic.hasMatch(r.text)
                        ? const Locale('ar')
                        : null,
                    fontWeight: r.marks.contains(ShareMark.strong)
                        ? FontWeight.bold
                        : null,
                    fontStyle: r.marks.contains(ShareMark.emphasis)
                        ? FontStyle.italic
                        : null,
                    color:
                        r.marks.contains(ShareMark.narrator) ||
                            r.marks.contains(ShareMark.quran)
                        ? (design == Design.mashrabiya ? mood.ink : mood.brass)
                        : null,
                  ),
                ),
            ],
    );
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => height <= 6 ||
      content is CardShareContent && height < 18 ? SizedBox(height: height) : Center(
    child: CustomPaint(
      size: const Size(88, 13),
      painter: Detail(design, mood, divider: true),
    ),
  );

  Widget _mark(String value, double side, {bool repeat = false}) =>
      SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: Detail(design, mood),
          child: Center(
            child: Text(
              value,
              key: repeat ? const ValueKey('athkar_share_repeat') : null,
              textDirection: repeat ? TextDirection.ltr : TextDirection.rtl,
              style: font(
                'Amiri',
                size: side * (repeat ? .29 : .36),
                inherit: false,
                height: 1,
                color: mood.ink,
              ),
            ),
          ),
        ),
      );

  @override
  Widget endMark(
    BuildContext context,
    ShareContent content,
    int index,
    double side,
  ) => _mark(arDigits((content as QuranShareContent).ayah + index), side);

  static final _marksOrDigits = RegExp(
    r'[\u064b-\u065f\u0660-\u0669\u0670\u06d6-\u06ed\u06f0-\u06f9]',
  );

  String _headingText(ShareContent c, String language) {
    final glyph = _glyph(c, language);
    final name = switch (c) {
      QuranShareContent() =>
        glyph
            ? 'surah${c.surah.toString().padLeft(3, '0')}'
            : QuranSurahRef.number(c.surah, language).title,
      AthkarShareContent() => c.chapter,
      HadithShareContent() => c.rubric ?? c.collection,
      _ => throw ArgumentError(c),
    };
    return c is QuranShareContent && language == 'ar' && !glyph
        ? lookupAppLocalizations(const Locale('ar')).shareSurahTitle(name)
        : name;
  }

  ShareFont? _headingFor(ShareContent c, String language, {String? title}) {
    if (_glyph(c, language)) return null;
    if (_heading == ShareFont.messiri &&
        _marksOrDigits.hasMatch(title ?? _headingText(c, language))) {
      return null;
    }
    return _heading;
  }

  Widget _title(ShareContent c, String language, bool long) {
    final glyph = _glyph(c, language);
    final title = _headingText(c, language);
    final rtl = shareTextDirection(title) == TextDirection.rtl;
    final heading = _headingFor(c, language, title: title);
    final caps = !rtl && !glyph &&
        (_heading == ShareFont.kufi || design == Design.dome);
    final size = glyph
        ? 32.0
        : rtl
        ? switch (design) {
            Design.sprigs => 15.0,
            Design.garland => 23.0,
            Design.tiles => 16.0,
            Design.ebru => 21.0,
            _ => 19.0,
          }
        : caps
        ? 11.0
        : long
        ? 14.0
        : 19.0;
    final color = switch (design) {
      Design.plaster => mood.light,
      Design.iznik when !mood.dark => mood.deep,
      Design.iznik || Design.ebru => mood.glaze,
      _ => mood.brass,
    };
    return Text(
      caps ? title.toUpperCase() : title,
      // Urdu uses the Arabic surah title, unlike localized prose.
      locale: c is QuranShareContent && language == 'ur' ? const Locale('ar') : null,
      textAlign: TextAlign.center,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      style: font(
        glyph ? 'arsura' : _family(heading),
        size: size,
        color: color,
        height: 1.18,
        weight: !glyph && (design == Design.iznik || heading == null ||
                heading == ShareFont.messiri)
            ? 700
            : null,
        letterSpacing: caps ? (long ? 1.12 : 2.6) : 0,
        inherit: false,
      ),
    );
  }

  Widget _footer(BuildContext context, SharePageSpec spec, Widget column) {
    final l = AppLocalizations.of(context)!;
    final f = context.hudaFormat;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final leaf = column is ShareTextColumn ? column.page : null;
    final source = switch (spec.content) {
      QuranShareContent c when leaf is AyahPage =>
        '${QuranSurahRef.number(c.surah, l.localeName).title}  ·  '
        '\u2066${f.number(leaf.first)}${leaf.last == leaf.first ? '' : '–${f.number(leaf.last)}'}\u2069',
      QuranShareContent c => c.reference,
      AthkarShareContent() => l.athkarSource,
      HadithShareContent c => [
        ar ? c.collectionArabic ?? c.collection : c.collection,
        f.localize(c.number),
        if (c.grade case final grade?) hadithGradeLabel(l, grade),
        if (c.grade != null) ?hadithGraderName(c.gradedBy, arabic: ar),
      ].join(' · '),
      _ => throw ArgumentError(spec.content),
    };
    final spaced = design == Design.dome || design == Design.mashrabiya;
    final spread = design == Design.ebru || spaced;
    return Row(
      mainAxisAlignment: spaced
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.center,
      children: [
        Flexible(
          fit: design == Design.ebru ? FlexFit.tight : FlexFit.loose,
          child: Text(
            source,
            locale: leaf is AyahPage && l.localeName == 'ur' ? const Locale('ar') : null,
            textAlign: spread ? TextAlign.start : TextAlign.center,
            style: font(
              'Amiri',
              size: 12,
              height: 1.3,
              color: mood.quiet,
              inherit: false,
            ),
          ),
        ),
        if (!spaced) const SizedBox(width: 14),
        if (spec.content case AthkarShareContent c when c.showRepeat)
          _mark('×${f.number(c.repeatCount)}', 31, repeat: true),
        if (spec.count > 1) ...[
          if (!spaced) const SizedBox(width: 6),
          Text(
            pageLabel(context, spec.index, spec.count),
            key: const ValueKey('share_page_mark'),
            style: font(
              'Amiri',
              size: 12,
              height: 1.2,
              color: mood.brass,
              inherit: false,
            ),
          ),
        ],
        if (!spaced && (spec.count > 1 || spec.content is AthkarShareContent))
          const SizedBox(width: 14),
        BrandLine(color: mood.brass, size: 11),
      ],
    );
  }

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final c = spec.content;
    if (c is CardShareContent) {
      return cardPage(context, spec, c, text, design, mood, pattern,
          loaded.contains(ShareFont.ruqaa), sender, recipient);
    }
    final language = Localizations.localeOf(context).languageCode;
    final long = !_short(c);
    final square = spec.format == ShareFormat.square,
        story = spec.format == ShareFormat.story;
    final lattice = design == Design.mashrabiya;
    final (head, foot, side) = switch (design) {
      Design.sprigs => (long ? 39.0 : 49.0, long ? 30.0 : 42.0, 27.0),
      Design.garland => (
        long
            ? 48.0
            : square
            ? 49.0
            : 78.0,
        long
            ? 47.0
            : square
            ? 46.0
            : 69.0,
        29.0,
      ),
      Design.tiles => (long ? 49.0 : 63.0, long ? 44.0 : 56.0, 36.0),
      Design.plaster => (long ? 45.0 : 58.0, long ? 44.0 : 56.0, 34.0),
      Design.ebru => (long ? 52.0 : 66.0, long ? 47.0 : 58.0, 34.0),
      Design.iznik => (long ? 48.0 : 58.0, long ? 38.0 : 58.0, 35.0),
      Design.mashrabiya => (
        story ? 123.0 : long ? 58.0 : square ? 56.0 : 70.0,
        story ? 162.0 : 36.0,
        28.0,
      ),
      Design.dome => (
        long ? 77.0 : square || spec.format.autoHeight ? 85.0 : 129.0,
        32.0,
        24.0,
      ),
    };
    final tileStory = story && design == Design.tiles &&
        c is QuranShareContent && c.range;
    final center = story && !lattice
        ? (design == Design.dome && !long ? 170.0 : 128.0)
        : head;
    final inset = lattice && !long && !story ? (square ? 10.0 : 14.0) : 0.0;
    final relief = design == Design.plaster;
    final titleInset = relief ? (long ? 82.0 : 106.0) : 66.0;
    return CustomPaint(
      painter: Scene(
        design,
        mood,
        Directionality.of(context) == TextDirection.rtl,
        long: long,
        head: center,
        storyRange: tileStory,
        pattern: pattern,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          // Let the heading and reference frame the full safe area.
          // The paginator measures the remaining space between them.
          top: tileStory ? spec.format.safeTop + 3 : center - 20,
          bottom: tileStory ? spec.format.safeBottom + 3 : (story ? 162.0 : foot) - 16,
        ),
        child: Column(
          children: [
            SizedBox(
              height: 40,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: relief ? 6 : 0),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 360 - 2 * titleInset,
                      child: _title(c, language, long),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: relief
                  ? 9
                  : long
                  ? 1
                  : 2,
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: side, vertical: inset),
                child: Center(child: text),
              ),
            ),
            SizedBox(height: long ? 2 : 3),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: side + 4),
                child: _footer(context, spec, text),
              ),
            ),
            if (sender != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: side + 4),
                child: signature(design, mood, sender!),
              ),
          ],
        ),
      ),
    );
  }
}
