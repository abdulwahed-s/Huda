import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'styles/mushaf_crop.dart';

enum ShareContentKind { quran, athkar, hadith, hudaAi, prayerCalendar, cards }

enum ShareTextKind {
  ayah,

  dhikr,

  hadith,

  translation,

  tafsir,

  prose,

  heading,

  label,

  question,
}

enum ShareLead {
  divider,

  paragraph,

  line,
}

enum ShareMark { strong, emphasis, narrator, quran }

@immutable
class ShareTextRun {
  const ShareTextRun(this.text, [this.marks = const {}]);

  final String text;
  final Set<ShareMark> marks;
}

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

  final List<ShareTextRun>? runs;
  final ShareLead lead;

  final String? marker;

  final bool quiet;

  final bool keepWithNext;

  TextDirection get direction => shareTextDirection(text);

  String get _key =>
      '${kind.index}|${lead.index}|${marker ?? ''}|$quiet|$keepWithNext|'
      '${runs == null ? text : runs!.map((r) => '${r.marks.map((m) => m.index).join(',')}:${r.text}').join('\u0001')}';
}

sealed class ShareContent {
  const ShareContent({required this.texts});

  ShareContentKind get kind;

  final List<ShareText> texts;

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

  final bool counsel;

  @override
  ShareContentKind get kind => ShareContentKind.hudaAi;

  @override
  List<Object?> get _meta => [counsel];
}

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

  final double height;
  final ShareContent content;
  final int index;
  final int count;

  bool get first => index == 0;
  bool get last => index == count - 1;
}

abstract class ShareStyle {
  const ShareStyle();

  bool get signed => false;

  String get id;

  bool fits(ShareContent content);

  Future<VoidCallback> holdPage(ShareContent content, SharePage page) async =>
      () {};

  Future<void> prepare(BuildContext context, SharePageSpec spec) async {}

  Widget scope(BuildContext context, Widget child) => child;

  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  );

  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => SizedBox(height: height);

  Widget endMark(
    BuildContext context,
    ShareContent content,
    int index,
    double side,
  ) => SizedBox.square(dimension: side);

  Widget marker(
    BuildContext context,
    ShareBlock block,
    double size,
    String marker,
  ) => Text(marker, style: block.style(size), textScaler: TextScaler.noScaling);

  Widget page(BuildContext context, SharePageSpec spec, Widget text);
}

TextStyle shareResolve(BuildContext context, TextStyle? style) =>
    DefaultTextStyle.of(context).style.merge(style);

Set<int> shareLeadNoCut(ShareText text) {
  final runs = text.runs;
  if (runs == null || runs.length < 2) return const {};
  final lead = runs.first;
  if (!lead.marks.contains(ShareMark.strong)) return const {};
  final end = lead.text.trimRight().length;
  if (end == 0) return const {};
  final number = RegExp(r'^[0-9٠-٩۰-۹]+[.)](?=\s)').firstMatch(lead.text);
  return {end, ?number?.end};
}

ShareTextRole shareRoleOf(ShareText text) => switch (text.kind) {
  ShareTextKind.ayah || ShareTextKind.dhikr => ShareTextRole.sacred,
  ShareTextKind.hadith =>
    text.quiet ? ShareTextRole.arabicProse : ShareTextRole.sacred,
  _ =>
    text.direction == TextDirection.rtl
        ? ShareTextRole.arabicProse
        : ShareTextRole.latinProse,
};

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
