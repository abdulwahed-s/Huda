// The share-image style seam.
//
// A surface describes *what* it shares (a [ShareContent]: texts in reading
// order plus a little metadata). A [ShareStyle] decides *how* it looks: the
// type of each text, the page chrome around the text, and the dividers. The
// engine (share_pagination.dart) paginates in between, and the series
// controller (share_series.dart) renders the pages.
//
// The catalogue filters the available designs through [ShareStyle.fits].
import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'styles/mushaf_crop.dart';

/// What is being shared. Picks the remembered format and fitting styles.
enum ShareContentKind { quran, athkar, hadith, hudaAi, prayerCalendar, cards }

/// What a piece of text is. Styles map it to a type role and a look.
enum ShareTextKind {
  /// Quran text (the hero).
  ayah,

  /// A dhikr or du'a in Arabic (the hero).
  dhikr,

  /// A hadith's Arabic text.
  hadith,

  /// A translation of the text before it.
  translation,

  /// Tafsir of an ayah.
  tafsir,

  /// Running prose (a Huda AI answer paragraph).
  prose,

  /// A heading inside prose; kept with what follows it.
  heading,

  /// A small label (“You asked”, a reference); kept with what follows it
  /// when it leads a block.
  label,

  /// The question (or feeling) a Huda AI share answers.
  question,
}

/// The break before a text, which the style paints.
enum ShareLead {
  /// A section break: the style's ornament divider.
  divider,

  /// Space between paragraphs.
  paragraph,

  /// Tight space (a label above its text, a list item after another).
  line,
}

/// An inline mark inside a text.
enum ShareMark { strong, emphasis, narrator, quran }

@immutable
class ShareTextRun {
  const ShareTextRun(this.text, [this.marks = const {}]);

  final String text;
  final Set<ShareMark> marks;
}

/// One text of the content, before any style.
@immutable
class ShareText {
  ShareText(
    this.kind,
    String text, {
    this.runs,
    this.lead = ShareLead.divider,
    this.marker,
    this.quiet = false,
    this.keepWithNext = false,
  }) : text = runs == null ? text : runs.map((r) => r.text).join();

  final ShareTextKind kind;
  final String text;

  /// Optional inline marks; their texts join to [text].
  final List<ShareTextRun>? runs;
  final ShareLead lead;

  /// A list marker (“•”, “1.”) drawn in the text's leading inset.
  final String? marker;

  /// Shown quieter than its kind usually is (a hadith that opens with its
  /// chain of narrators).
  final bool quiet;

  /// Never end a page on this text alone.
  final bool keepWithNext;

  TextDirection get direction => shareTextDirection(text);

  String get _key =>
      '${kind.index}|${lead.index}|${marker ?? ''}|$quiet|$keepWithNext|'
      '${runs == null ? text : runs!.map((r) => '${r.marks.map((m) => m.index).join(',')}:${r.text}').join('\u0001')}';
}

/// What a surface shares: texts in reading order plus its metadata.
sealed class ShareContent {
  const ShareContent({required this.texts});

  ShareContentKind get kind;

  final List<ShareText> texts;

  /// Value equality for render caches: two contents with the same key
  /// render the same pages.
  String get cacheKey =>
      '${kind.name}\u0002${_meta.join('\u0003')}\u0002'
      '${texts.map((t) => t._key).join('\u0002')}';

  List<Object?> get _meta;
}

final class CardShareContent extends ShareContent {
  const CardShareContent({
    required this.wordingId,
    required this.title,
    required this.paired,
    required super.texts,
  });

  final String wordingId, title;
  String get cardId => wordingId.substring(0, 2);
  final bool paired;

  @override
  ShareContentKind get kind => ShareContentKind.cards;
  @override
  List<Object?> get _meta => [wordingId, title, paired];
}

final class QuranShareContent extends ShareContent {
  const QuranShareContent({
    required super.texts,
    required this.surah,
    required this.ayah,
    required this.reference,
    this.endAyah,
    this.translationName,
    this.crops,
    this.fontFamily = 'uthmanic',
  });

  final int surah;
  final int ayah;
  final int? endAyah;
  final String? translationName;
  int get last => endAyah ?? ayah;
  bool get range => last > ayah;
  int get length => last - ayah + 1;
  final MushafCrops? crops;

  /// “Al-Baqarah · Ayah 255”, in the UI language and Numerals.
  final String reference;
  final String fontFamily;

  @override
  ShareContentKind get kind => ShareContentKind.quran;

  @override
  List<Object?> get _meta => [surah, ayah, last, reference, fontFamily, crops?.pack, crops?.hashCode];
}

final class AthkarShareContent extends ShareContent {
  const AthkarShareContent({
    required super.texts,
    required this.chapter,
    required this.repeatCount,
    bool showRepeat = true,
  }) : showRepeat = repeatCount > 1 && showRepeat;

  /// The chapter title (“Words of remembrance for the morning”).
  final String chapter;
  final int repeatCount;
  final bool showRepeat;

  @override
  ShareContentKind get kind => ShareContentKind.athkar;

  @override
  List<Object?> get _meta => [chapter, repeatCount, showRepeat];
}

final class HadithShareContent extends ShareContent {
  const HadithShareContent({
    required super.texts,
    required this.collection,
    required this.number,
    this.collectionArabic,
    this.rubric,
    this.narrators = 0,
    this.grade,
    this.gradedBy,
  });

  final String collection;
  final String? collectionArabic;
  final String number;

  /// The chapter (bab) title.
  final String? rubric;
  final int narrators;
  final String? grade;
  final String? gradedBy;

  @override
  ShareContentKind get kind => ShareContentKind.hadith;

  @override
  List<Object?> get _meta => [
    collection,
    collectionArabic,
    number,
    rubric,
    narrators,
    grade,
    gradedBy,
  ];
}

final class HudaAiShareContent extends ShareContent {
  const HudaAiShareContent({required super.texts, this.counsel = false});

  /// A counselling response (guidance, ayah, du'a) rather than an answer.
  final bool counsel;

  @override
  ShareContentKind get kind => ShareContentKind.hudaAi;

  @override
  List<Object?> get _meta => [counsel];
}

/// A single calendar leaf. All strings are resolved in the same locale and
/// numeral system before either the picker or the export paints the day.
final class PrayerDayContent extends ShareContent {
  const PrayerDayContent({
    required this.title,
    required this.weekday,
    required this.date,
    required this.hijri,
    required this.city,
    required this.method,
    required this.rows,
    required this.friday,
    required this.periodFirst,
    required this.language,
  }) : super(texts: const []);

  final String title, weekday, date, hijri, city, method, language;
  final bool friday, periodFirst;
  final List<({
    String name,
    String digits,
    String? period,
    int dayOffset,
    String? dayLabel,
  })> rows;

  @override
  ShareContentKind get kind => ShareContentKind.prayerCalendar;

  @override
  List<Object?> get _meta => [
    title, weekday, date, hijri, city, method, language, friday, periodFirst,
    ...rows,
  ];
}

/// One page as a style builds it.
@immutable
class SharePageSpec {
  const SharePageSpec({
    required this.format,
    required this.height,
    required this.content,
    this.index = 0,
    this.count = 1,
  });

  final ShareFormat format;

  /// The logical page height (Card: the series' shared height).
  final double height;
  final ShareContent content;
  final int index;
  final int count;

  bool get first => index == 0;
  bool get last => index == count - 1;
}

/// A share-image style: the type of each text, the page chrome and the
/// dividers. Implementations must paint exactly the styles they declare in
/// [block]; the engine measures with them.
///
/// The text room is declared by the layout itself: [page] puts the given
/// `text` widget in its text slot, and the series measures the room by
/// laying the page out once with a probe in that slot. So chrome and
/// engine can't drift apart.
abstract class ShareStyle {
  const ShareStyle();

  bool get signed => false;

  /// Stable id (persisted when the user picks a style in phase 2).
  String get id;

  /// Whether this style can draw [content] (kind, length, script).
  bool fits(ShareContent content);

  /// Optional full-bleed art, prepared once at the final size after layout.
  Future<MemoryImage>? background(
    ShareFormat format,
    double height, {
    bool retry = false,
  }) => null;

  Future<void> invalidateBackground(ShareFormat format, double height) async {}

  /// Makes what [page] paints from ready (the Mushaf style's decoded print
  /// pages) and keeps it so until the returned release is called. A page is
  /// captured between the two. Most styles need nothing.
  Future<VoidCallback> holdPage(ShareContent content, SharePage page) async =>
      () {};

  /// Wraps both the measuring pass and every page (a forced light theme,
  /// for example). Text styles are resolved inside it.
  Widget scope(BuildContext context, Widget child) => child;

  /// The resolved block for `content.texts[index]` in [format]: its type
  /// role, size range, exact text style, alignment and the gap above it.
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  );

  /// Paints the break above `content.texts[index]` inside [height].
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => SizedBox(height: height);

  /// The inline mark after the hero's last word (the ayah rosette).
  Widget endMark(
    BuildContext context,
    ShareContent content,
    int index,
    double side,
  ) => SizedBox.square(dimension: side);

  /// A list marker in the block's leading inset.
  Widget marker(
    BuildContext context,
    ShareBlock block,
    double size,
    String marker,
  ) => Text(marker, style: block.style(size), textScaler: TextScaler.noScaling);

  /// One page: the chrome around [text] (the page's text column, or the
  /// room probe while measuring). The page is exactly
  /// `ShareFormat.width × spec.height`.
  Widget page(BuildContext context, SharePageSpec spec, Widget text);
}

/// [style] merged over the ambient default, exactly as `Text` paints it.
TextStyle shareResolve(BuildContext context, TextStyle? style) =>
    DefaultTextStyle.of(context).style.merge(style);

/// Where a bold lead ("**3. Understand what you say.** Reading…") ends:
/// a page may not end there, so the lead keeps with the sentence after it.
Set<int> shareLeadNoCut(ShareText text) {
  final runs = text.runs;
  if (runs == null || runs.length < 2) return const {};
  final lead = runs.first;
  if (!lead.marks.contains(ShareMark.strong)) return const {};
  final end = lead.text.trimRight().length;
  if (end == 0) return const {};
  // The period in a numbered lead is also a sentence boundary. Never
  // leave just “3.” on a page when the bold lead moves to the next.
  final number = RegExp(r'^[0-9٠-٩۰-۹]+[.)](?=\s)').firstMatch(lead.text);
  return {end, ?number?.end};
}

/// The type role for a text kind in a given direction.
ShareTextRole shareRoleOf(ShareText text) => switch (text.kind) {
  ShareTextKind.ayah || ShareTextKind.dhikr => ShareTextRole.sacred,
  ShareTextKind.hadith =>
    text.quiet ? ShareTextRole.arabicProse : ShareTextRole.sacred,
  _ =>
    text.direction == TextDirection.rtl
        ? ShareTextRole.arabicProse
        : ShareTextRole.latinProse,
};

/// The frame every share page renders in: no text scaling, a Material for
/// the default text style, an exact size, and the style's scope.
class SharePageFrame extends StatelessWidget {
  const SharePageFrame({
    super.key,
    required this.style,
    required this.height,
    required this.child,
  });

  final ShareStyle style;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Material(
      type: MaterialType.transparency,
      child: SizedBox(
        width: ShareFormat.width,
        height: height,
        child: Builder(builder: (context) => style.scope(context, child)),
      ),
    ),
  );
}

/// Reports the text room a page leaves (used while measuring).
class ShareRoomProbe extends StatelessWidget {
  const ShareRoomProbe({super.key, required this.onRoom});

  final ValueChanged<Size> onRoom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      onRoom(Size(c.maxWidth, c.maxHeight));
      return const SizedBox.expand();
    },
  );
}

/// The text column of one page: its chunks in reading order, with the
/// style's separators between blocks. Paints exactly the spans the engine
/// measured.
class ShareTextColumn extends StatelessWidget {
  const ShareTextColumn({
    super.key,
    required this.style,
    required this.content,
    required this.page,
    required this.blocks,
    required this.sizes,
  });

  final ShareStyle style;
  final ShareContent content;
  final SharePage page;
  final List<ShareBlock> blocks;
  final List<double> sizes;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final c in page.chunks) ...[
        if (c.gap > 0)
          SizedBox(
            height: c.gap,
            child: style.separator(context, content, c.block, c.gap),
          ),
        _chunk(context, c),
      ],
    ],
  );

  Widget _chunk(BuildContext context, ShareChunk c) {
    final b = blocks[c.block];
    final size = sizes[c.block];
    final side = !c.continues ? b.endMark?.call(size) : null;
    Widget text = Text.rich(
      b.span(
        size,
        c.start,
        c.end,
        withMark: side != null,
        mark: side == null
            ? null
            : SizedBox.square(
                dimension: side,
                child: style.endMark(context, content, c.block, side),
              ),
      ),
      locale: b.locale,
      textAlign: b.textAlign,
      textDirection: b.direction,
      textScaler: TextScaler.noScaling,
    );
    if (b.insetStart > 0 || b.insetEnd > 0) {
      final marker = content.texts[c.block].marker;
      text = Stack(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: b.insetStart,
              end: b.insetEnd,
            ),
            child: text,
          ),
          if (marker != null && !c.continued)
            PositionedDirectional(
              start: 0,
              top: 0,
              width: b.insetStart,
              child: Directionality(
                textDirection: b.direction,
                child: style.marker(context, b, size, marker),
              ),
            ),
        ],
      );
      text = Directionality(textDirection: b.direction, child: text);
    }
    return text;
  }
}

/// The page number of a series (“1 / 3”) in the app's Numerals, with a
/// chevron in the reading direction while more pages follow.
class SharePageMark extends StatelessWidget {
  const SharePageMark({
    super.key,
    required this.index,
    required this.count,
    required this.color,
    required this.line,
  });

  final int index;
  final int count;
  final Color color;
  final Color line;

  @override
  Widget build(BuildContext context) {
    final f = context.hudaFormat;
    final more = index < count - 1;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 10, 6),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: line)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${f.number(index + 1)} / ${f.number(count)}',
            key: const ValueKey('share_page_mark'),
            textScaler: TextScaler.noScaling,
            style: f.style(
              Theme.of(context).textTheme.labelMedium!.copyWith(
                color: color,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox.square(
            dimension: 8,
            child: CustomPaint(
              painter: _ChevronPainter(
                color: more ? line : line.withValues(alpha: 0),
                rtl: Directionality.of(context) == TextDirection.rtl,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({required this.color, required this.rtl});

  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = rtl
        ? (Path()
            ..moveTo(w * 0.7, 0)
            ..lineTo(w * 0.25, h / 2)
            ..lineTo(w * 0.7, h))
        : (Path()
            ..moveTo(w * 0.3, 0)
            ..lineTo(w * 0.75, h / 2)
            ..lineTo(w * 0.3, h));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.color != color || old.rtl != rtl;
}
