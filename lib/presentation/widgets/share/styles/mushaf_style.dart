import 'dart:math';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';
import '../share_pagination.dart';
import '../share_style.dart';
import 'art.dart' show Tint, haze;
import 'classic/classic.dart';
import 'card_print.dart' show signature;
import 'kit.dart';
import 'palette.dart';
import 'mushaf_crop.dart';
import 'quran_layout.dart';

class MushafStyle extends ShareStyle {
  const MushafStyle(this.mood, {this.kufi = false, this.sender});
  final String? sender;

  double get signatureHeight => signed ? 42 : 0;
  double headingCenter(bool short) => short ? 49 : 32;
  double footerInset(bool short) => (short ? 62 : 29) + signatureHeight;
  // Half of each label plus a gap on both sides of the printed content.
  double chrome(bool short) =>
      headingCenter(short) + 17 + 8 + 8 + 12 + footerInset(short);
  final Palette mood;
  final bool kufi;
  @override
  bool get signed => sender != null;
  @override
  String get id => 'mushaf/${mood.id}';
  @override
  bool fits(ShareContent content) =>
      content is QuranShareContent && content.crops != null;

  @override
  Future<VoidCallback> holdPage(ShareContent content, SharePage page) async {
    final lines = page is AyahPage ? page.lines : null;
    final crops = content is QuranShareContent ? content.crops : null;
    if (lines == null || crops == null) return () {};
    final hold = crops.hold({
      for (final row in lines.rows)
        for (final r in row) r.page,
    }, mood);
    try {
      await hold.ready;
    } catch (_) {
      hold.release();
      rethrow;
    }
    return hold.release;
  }

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    final text = content.texts[index];
    final role = shareRoleOf(text);
    return ShareBlock(
      role: role,
      text: text.text,
      direction: text.direction,
      range: ShareTypeScale.of(format, role),
      textAlign:
          content is QuranShareContent &&
              !content.range &&
              text.text.length < 120
          ? TextAlign.center
          : TextAlign.start,
      style: (s) => font(
        'Amiri',
        size: s,
        color: mood.ink,
        height: role == ShareTextRole.latinProse
            ? (s >= 18 ? 1.44 : 1.32)
            : 1.68,
        inherit: false,
      ),
    );
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => height < 7
      ? SizedBox(height: height)
      : Center(
          child: CustomPaint(
            size: const Size.square(11),
            painter: ClassicDetail(mood, divider: true),
          ),
        );

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final story = spec.format == ShareFormat.story;
    final reserved = signatureHeight;
    if (text is! ShareTextColumn) {
      return Center(
        child: SizedBox(
          width: 302,
          height: story ? 324 - reserved : spec.height - chrome(false),
          child: text,
        ),
      );
    }
    final c = spec.content as QuranShareContent;
    final crops = c.crops!;
    final leaf = text.page as AyahPage;
    final lines = leaf.lines;
    final short = !c.range && lines != null && lines.rows.length <= 2;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final language = Localizations.localeOf(context).languageCode;
    final name = QuranSurahRef.number(c.surah, language).title;
    final nameLocale = language == 'ur' ? const Locale('ar') : null;
    final f = context.hudaFormat;
    final l = AppLocalizations.of(context)!;
    String interval(int a, int b) =>
        a == b ? f.number(a) : '\u2066${f.number(a)}–${f.number(b)}\u2069';
    final book = interval(
      crops.pageOf(c.surah, leaf.first),
      crops.pageOf(c.surah, leaf.last),
    );
    final square = spec.format == ShareFormat.square;
    final spacious = short && !square;
    final centered =
        sender == null && story && short && leaf.textHeight - lines.height / 2 <= 174;
    final head = story
        ? (centered ? 295 - lines.height / 2 - 68 : 111.0)
        : headingCenter(spacious);
    final foot = story
        ? (centered
              ? min(491.0, 295 - lines.height / 2 + leaf.textHeight + 68)
              : 479.0) - reserved
        : spec.height - footerInset(spacious);
    final top = centered
        ? 295 - lines.height / 2
        : (head + foot + (story ? 0 : 17 - 12) - leaf.textHeight) / 2;
    final explanation = lines == null
        ? c.texts[leaf.chunks.first.block].kind
        : null;
    final title = [
      name,
      if (explanation == ShareTextKind.translation) l.translation,
      if (explanation == ShareTextKind.tafsir) l.tafsirLabel,
    ].join('  ·  ');
    final small = font(
      'Amiri',
      size: 12,
      color: mood.quiet,
      inherit: false,
      height: 1.35,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: ClassicScene(
              ClassicArt.sprigs,
              mood,
              rtl,
              long: !short || square && leaf.chunks.isNotEmpty,
              crop: true,
            ),
          ),
        ),
        if (story)
          Positioned.fill(
            child: CustomPaint(painter: _StoryLight(mood, rtl, short)),
          ),
        Positioned(
          left: 46,
          right: 46,
          top: head - 17,
          height: 34,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                rtl ? title : capitals(title, language),
                locale: title == name ? nameLocale : null,
                style: font(
                  kufi ? ShareFont.kufi.family : 'Amiri',
                  size: rtl || short ? 15 : 12,
                  color: mood.brass,
                  height: 1.4,
                  letterSpacing: rtl ? 0 : 1.9,
                  inherit: false,
                ),
              ),
            ),
          ),
        ),
        if (lines != null)
          Positioned(
            left: 27,
            top: top,
            width: 306,
            height: lines.height,
            child: _PrintedLeaf(lines, crops, mood, top, spec.height),
          ),
        if (leaf.chunks.isNotEmpty)
          Positioned(
            left: 29,
            width: 302,
            top: top + (lines?.height ?? 0),
            child: text,
          ),
        if (sender != null)
          Positioned(
            left: 32,
            right: 32,
            top: foot + 12,
            child: signature(Design.sprigs, mood, sender!, knot: ClassicDetail(mood, divider: true)),
          ),
        Positioned(
          left: 20,
          right: 20,
          top: foot - 12,
          height: 24,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$name  ·  ${interval(leaf.first, leaf.last)}',
                    locale: nameLocale,
                    style: small,
                  ),
                  Text(
                    '    /    ',
                    style: small.copyWith(color: mood.brass, fontSize: 10),
                  ),
                  Text(
                    '${l.sharePageShort} $book',
                    style: small.copyWith(fontSize: 11.5),
                  ),
                  if (spec.count > 1) ...[
                    const SizedBox(width: 13),
                    Text(
                      language == 'ar'
                          ? '${f.number(spec.index + 1)} ${l.pageOf} ${f.number(spec.count)}'
                          : pageLabel(context, spec.index, spec.count),
                      key: const ValueKey('share_page_mark'),
                      textDirection: rtl
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: small.copyWith(
                        color: mood.brass,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(width: 13),
                  BrandLine(color: mood.brass, size: 10.5),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The printed ink of one share page. It holds the print pages it paints
/// while it is on screen (or being captured), so the decoded pages stay
/// bounded for any range: a page that isn't decoded yet paints once it is.
class _PrintedLeaf extends StatefulWidget {
  const _PrintedLeaf(this.lines, this.crops, this.m, this.top, this.height);
  final MushafLines lines;
  final MushafCrops crops;
  final Palette m;
  final double top, height;

  @override
  State<_PrintedLeaf> createState() => _PrintedLeafState();
}

class _PrintedLeafState extends State<_PrintedLeaf> {
  MushafHold? _hold;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _take();
  }

  @override
  void didUpdateWidget(_PrintedLeaf old) {
    super.didUpdateWidget(old);
    if (old.lines != widget.lines ||
        old.crops != widget.crops ||
        old.m != widget.m) {
      _hold?.release();
      _take();
    }
  }

  void _take() {
    _failed = false;
    final hold = _hold = widget.crops.hold(
      {for (final row in widget.lines.rows) for (final r in row) r.page},
      widget.m,
    );
    if (hold.isReady) return;
    hold.ready.then<void>(
      (_) {
        if (mounted && _hold == hold) setState(() {});
      },
      onError: (Object _) {
        if (mounted && _hold == hold) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _hold?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || _hold?.isReady != true) return const SizedBox.expand();
    return CustomPaint(
      painter: _PrintedInk(
        widget.lines,
        widget.crops,
        widget.m,
        widget.top,
        widget.height,
      ),
    );
  }
}

class _PrintedInk extends CustomPainter {
  _PrintedInk(this.lines, this.crops, this.m, this.top, this.height);
  final double top, height;
  final MushafLines lines;
  final MushafCrops crops;
  final Palette m;
  @override
  void paint(Canvas c, Size size) {
    final k = lines.scale / 3;
    final mask = crops.pack.tinted;
    final ink = Paint()..filterQuality = FilterQuality.high;
    if (mask) ink.colorFilter = ColorFilter.mode(m.ink, BlendMode.srcIn);
    final shadow = Paint()
      ..imageFilter = ui.ImageFilter.compose(
        outer: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        inner: ui.ImageFilter.dilate(radiusX: 5, radiusY: 5),
      );
    for (final (index, row) in lines.rows.indexed) {
      final y = (index * lines.spacing - lines.start) * k;
      final width = (row.first.ink.right - row.last.ink.left) * k;
      final pitch = crops.pitch(row.first.page) * k;
      final center = Offset(size.width - width * .5, y + pitch * .525);
      if (mask) {
        haze(c, center, width * .63, pitch * .61, m.gold, m.dark ? .25 : .14);
        if (m.dark) {
          haze(c, center, width * .52, pitch * .475, m.amberWash, .28);
        }
      }
      for (final r in row) {
        final image = crops.image(r.page, m);
        if (image == null) throw StateError('Mushaf plate unavailable');
        final dest = Rect.fromLTWH(
          size.width - (row.first.ink.right - r.ink.left) * k,
          y + r.offset * k,
          r.ink.width * k,
          r.ink.height * k,
        );
        if (!mask && m.dark) {
          // Fade the shadow away from the bright upper lantern.
          final alpha = (.84 - 1.7 * (top + dest.top) / height).clamp(.2, .68);
          shadow.colorFilter = ColorFilter.mode(m.edge.at(alpha), BlendMode.srcIn);
          c.drawImageRect(image, r.source, dest, shadow);
        }
        c.drawImageRect(image, r.source, dest, ink);
      }
    }
  }

  @override
  bool shouldRepaint(_PrintedInk old) =>
      lines != old.lines || m != old.m || top != old.top || height != old.height;
}

class _StoryLight extends CustomPainter {
  _StoryLight(this.m, this.rtl, this.short);
  final Palette m;
  final bool rtl, short;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    if (!rtl) {
      c.translate(360, 0);
      c.scale(-1, 1);
    }
    for (int i = 0; i < 2; i++) {
      c.save();
      if (i == 1) {
        c.translate(360, size.height);
        c.rotate(pi);
      }
      haze(
        c,
        const Offset(78, 32),
        230,
        short ? 260 : 155,
        m.gold,
        m.dark ? .14 : .15,
      );
      haze(c, const Offset(25, 90), 110, 170, m.blush, .15);
      spray(
        c,
        m,
        Path()
          ..moveTo(-5, short ? 211 : 153)
          ..cubicTo(26, 148, -12, 40, 82, 16)
          ..quadraticBezierTo(115, 3, 190, -6),
        13,
        11,
        24 + i,
      );
      spray(
        c,
        m,
        Path()
          ..moveTo(-6, 95)
          ..quadraticBezierTo(15, 44, 67, 24),
        6,
        7,
        82 + i,
      );
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_StoryLight old) =>
      m != old.m || rtl != old.rtl || short != old.short;
}
