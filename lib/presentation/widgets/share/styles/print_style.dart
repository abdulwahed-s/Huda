import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/hadith_details/hadith_text.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';

import '../share_image_frame.dart' show shareTextDirection;
import '../share_pagination.dart';
import '../share_style.dart';
import 'art.dart';
import 'card_print.dart';
import 'crafts/core.dart' show Art, CraftGround, Frame;
import 'fit.dart';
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
    this.sender,
    this.recipient,
    this.reach,
  });

  /// How much of the picture is shown; null lets the words decide.
  final Reach? reach;

  PrintStyle _as(Reach r) => PrintStyle(design, mood, loaded: loaded, pattern: pattern, sender: sender, recipient: recipient, reach: r);
  bool _small(ShareFormat f, ShareContent c) => Fit.of(design, f, c, signed: signed || recipient != null, reach: reach).tight;

  /// The same style with less picture, when these words would take fewer
  /// images that way.
  PrintStyle? closer(ShareFormat f, ShareContent c) => craft != null || reach != null || _small(f, c) ? null : _as(Reach.small);

  /// The same style with more picture, largest first, for a square with
  /// short words. [tried]: the full picture was measured and is too much.
  List<PrintStyle> openers(ShareFormat f, ShareContent c, {bool tried = false}) => craft != null || reach != null || f != ShareFormat.square || !tried && !_small(f, c)
      ? const []
      : [
          // The whole bough would put its moon behind the first line.
          if (!tried && design != Design.sprigs) _as(Reach.full),
          if (_middle.contains(design) && (c is CardShareContent || _short(c))) _as(Reach.middle),
        ];
  static const _middle = {Design.sprigs, Design.iznik, Design.dome, Design.mashrabiya};
  final Design design;
  final Palette mood;
  Art? get craft => design.craft;
  final LatticePattern pattern;
  final Set<ShareFont> loaded;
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
    Design.letter || Design.sadu || Design.paper || Design.asiri || Design.khayamiya => ShareFont.ruqaa,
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
    final b = _block(context, format, content, index);
    final art = craft;
    if (art == null || !art.start && art.reach == 1) return b;
    // Words that begin at the edge, beside the band or on the letter.
    return ShareBlock(
      role: b.role,
      locale: b.locale,
      text: b.text,
      direction: b.direction,
      style: b.style,
      range: b.role == ShareTextRole.sacred ? SizeRange(b.range.min, max(b.range.min, b.range.max * art.reach)) : b.range,
      runs: b.runs,
      textAlign: art.start ? TextAlign.start : b.textAlign,
      endMark: b.endMark,
      breakBeforeLastWord: b.breakBeforeLastWord,
      noCutAt: b.noCutAt,
      insetStart: art.start ? 0 : b.insetStart,
      insetEnd: b.insetEnd,
      gapBefore: art.start ? min(b.gapBefore, 24) : b.gapBefore,
      keepWithNext: b.keepWithNext,
    );
  }

  ShareBlock _block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    if (content is CardShareContent) {
      return cardBlock(content, index, mood, sender != null || recipient != null, slim: reach == Reach.middle);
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
      gapBefore: reach == Reach.middle || design == Design.dome && format == ShareFormat.square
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
      (content is CardShareContent || craft != null) && height < 18 ||
      craft != null && content.texts[index].kind == ShareTextKind.label ? SizedBox(height: height) : Align(
    alignment: craft?.start ?? false ? AlignmentDirectional.centerStart : Alignment.center,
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
    // A craft writes only Arabic titles in Ruqaa.
    if (craft != null && language != 'ar') return null;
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
      Design.iznik when !mood.dark => mood.deep,
      Design.iznik || Design.ebru => mood.clear(mood.glaze),
      _ => mood.brass,
    };
    return Text(
      caps ? capitals(title, language) : title,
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

  String _source(BuildContext context, SharePageSpec spec, Widget column) {
    final l = AppLocalizations.of(context)!;
    final f = context.hudaFormat;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final leaf = _leafOf(column);
    return switch (spec.content) {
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
  }

  static AyahPage? _leafOf(Widget column) => switch (column) {
    ShareTextColumn(:final AyahPage page) => page,
    _ => null,
  };

  Widget _footer(BuildContext context, SharePageSpec spec, Widget column) {
    final l = AppLocalizations.of(context)!;
    final f = context.hudaFormat;
    final leaf = _leafOf(column);
    final source = _source(context, spec, column);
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
    if (craft case final art?) return _craftPage(context, spec, text, art);
    if (c is CardShareContent) {
      return cardPage(context, spec, c, text, design, mood, pattern,
          loaded.contains(ShareFont.ruqaa), sender, recipient, reach);
    }
    final language = Localizations.localeOf(context).languageCode;
    final long = !_short(c);
    final fit = Fit.of(design, spec.format, c, signed: sender != null, reach: reach);
    return CustomPaint(
      painter: Scene(
        design,
        mood,
        Directionality.of(context) == TextDirection.rtl,
        pattern: pattern,
        fit: fit,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(fit.start, fit.top, fit.end, fit.bottom),
        child: Column(
          children: [
            SizedBox(
              height: 38,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: fit.title, child: _title(c, language, long)),
                ),
              ),
            ),
            // The words begin below the lowest lantern, as they do on a card.
            SizedBox(height: design == Design.garland ? max(1, fit.gap - 2) : 1),
            Expanded(child: Center(child: text)),
            const SizedBox(height: 2),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 30),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _footer(context, spec, text),
              ),
            ),
            if (sender != null) signature(design, mood, sender!),
          ],
        ),
      ),
    );
  }

  static final _loads = Expando<Map<(Design, ShareFormat, String, bool), int>>();

  /// How little of its picture a craft shows: 0 much, 1 some, 2 little. The
  /// most that still leaves the words all their room at a comfortable size.
  int _load(BuildContext context, ShareFormat f, ShareContent c, Art art) {
    final named = sender != null || recipient != null;
    final key = (design, f, Localizations.localeOf(context).languageCode, named);
    return (_loads[c] ??= {})[key] ??= () {
      // Words that could never fit beside a large picture need no measuring.
      if (c.texts.fold(0, (n, t) => n + t.text.length) > 1200) return 2;
      final blocks = [for (var i = 0; i < c.texts.length; i++) block(context, f, c, i)];
      double need(double width, double t) {
        var h = (sender != null ? 42.0 : 0.0) + (recipient != null ? 30.0 : 0.0);
        for (final (i, b) in blocks.indexed) {
          final size = b.range.at(t), mark = b.endMark?.call(size);
          final p = TextPainter(
            text: b.span(size, 0, b.text.length, withMark: mark != null),
            textAlign: b.textAlign,
            textDirection: b.direction,
            locale: b.locale,
          );
          if (mark != null) {
            p.setPlaceholderDimensions([
              PlaceholderDimensions(size: Size.square(mark), alignment: PlaceholderAlignment.middle),
            ]);
          }
          p.layout(maxWidth: width - b.insetStart - b.insetEnd);
          h += p.height + (i == 0 ? 0 : b.gapBefore);
          p.dispose();
        }
        return h;
      }

      final rtl = Directionality.of(context) == TextDirection.rtl;
      for (final (l, t, grown) in const [(0, .4, 200.0), (1, .2, 330.0)]) {
        final r = art.room(Frame(Size(ShareFormat.width, f.height), f, rtl, l)).text;
        if (need(r.width, t) <= (f.autoHeight ? grown : r.height)) return l;
      }
      return 2;
    }();
  }

  Widget _craftPage(BuildContext context, SharePageSpec spec, Widget text, Art art) {
    final c = spec.content;
    final language = Localizations.localeOf(context).languageCode;
    final fmt = context.hudaFormat;
    final f = Frame(
      Size(ShareFormat.width, spec.height),
      spec.format,
      Directionality.of(context) == TextDirection.rtl,
      _load(context, spec.format, c, art),
      cards: c is CardShareContent,
      index: spec.index,
    );
    final r = art.room(f);
    final title = c is CardShareContent ? c.title : _headingText(c, language);
    final rtl = c is CardShareContent ? f.rtl : shareTextDirection(title) == TextDirection.rtl;
    final heading = _family(_headingFor(c, language, title: title));
    final source = c is CardShareContent ? null : _source(context, spec, text);
    final side = art.start ? AlignmentDirectional.centerStart : Alignment.center;
    final accent = font('Amiri', size: 12, height: 1.2, color: art.footInk(mood), inherit: false);
    return CustomPaint(
      painter: CraftGround(art, f, mood),
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: r.title,
            child: Align(
              alignment: side,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  locale: c is QuranShareContent && language == 'ur' ? const Locale('ar') : null,
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  style: font(
                    heading,
                    size: rtl ? 20 : 18,
                    weight: 700,
                    height: 1.4,
                    inherit: false,
                    color: art.titleInk(mood),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fromRect(
            rect: r.text,
            // Who it is for, the words and who sends them stay together.
            child: Align(
              alignment: Alignment(0, r.sit),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (recipient case final who?)
                  SizedBox(
                    height: 30,
                    child: Align(
                      alignment: side,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(who, style: font(language == 'ar' ? _family(ShareFont.ruqaa) : 'Amiri', size: 17, color: art.titleInk(mood), inherit: false, height: 1.4)),
                      ),
                    ),
                  ),
                Flexible(child: text),
                if (sender case final who?)
                  signature(design, mood, who, family: language == 'ar' ? _family(ShareFont.ruqaa) : 'Amiri'),
              ],
            ),
            ),
          ),
          Positioned.fromRect(
            rect: r.foot,
            child: Row(
              mainAxisAlignment: r.footSpread || source != null
                  ? MainAxisAlignment.spaceBetween
                  : art.start
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (source != null)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        source,
                        locale: _leafOf(text) != null && language == 'ur' ? const Locale('ar') : null,
                        style: font('Amiri', size: 12, height: 1.3, color: art.footQuiet(mood), inherit: false),
                      ),
                    ),
                  ),
                if (source != null) const SizedBox(width: 8),
                if (c is AthkarShareContent && c.showRepeat)
                  Text(
                    '×${fmt.number(c.repeatCount)}',
                    key: const ValueKey('athkar_share_repeat'),
                    textDirection: TextDirection.ltr,
                    style: accent,
                  ),
                if (spec.count > 1) Text(pageLabel(context, spec.index, spec.count), key: const ValueKey('share_page_mark'), style: accent),
                if (spec.count > 1 && source == null && !r.footSpread) const SizedBox(width: 12),
                BrandLine(color: art.footInk(mood), size: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
