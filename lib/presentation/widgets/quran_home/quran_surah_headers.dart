import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/quran_home/quran_identity.dart';

/// The surah headpiece, one design per way of reading:
/// - [scribe]: the Madinah Mushaf's frame, a gilt band with corner rosettes,
///   the name in a lobed cartouche, the surah number and ayah count in ayah
///   rosettes.
/// - [finials]: "سورة" and the name set large and free, a gilt double rule
///   and a line-drawn half rose at each end.
/// - [kashida]: the name resting on one tapered gilt stroke with a rosette
///   at its centre.
/// - [indopak]: the South Asian Mushaf's box, a solid gilt band with paisleys
///   cut out of it; the ayah count, the name with مكية/مدنية and the ruku
///   count, in the IndoPak script with Urdu numerals.
///
/// Every design is written in right to left as it draws in ([draw] 0 → 1).
enum QuranHeadpieceStyle { scribe, finials, kashida, indopak }

/// Rukus per surah as printed in IndoPak Mushafs (558 in all).
const List<int> quranRukuCounts = [
  1, 40, 20, 24, 16, 20, 24, 10, 16, 11, 10, 12, 6, 7, 6, 16, 12, 12, 6, 8, //
  7, 10, 6, 9, 6, 11, 7, 9, 7, 6, 4, 3, 9, 6, 5, 5, 5, 5, 8, 9, //
  6, 5, 7, 3, 4, 4, 4, 4, 2, 3, 3, 2, 3, 3, 3, 3, 4, 3, 3, 2, //
  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, //
  1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, //
  1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, //
];

class QuranHeadpieceColors {
  const QuranHeadpieceColors({
    required this.accent,
    required this.page,
    required this.ink,
    required this.muted,
  });

  final Color accent;
  final Color page;
  final Color ink;
  final Color muted;

  @override
  bool operator ==(Object other) =>
      other is QuranHeadpieceColors &&
      other.accent == accent &&
      other.page == page &&
      other.ink == ink &&
      other.muted == muted;

  @override
  int get hashCode => Object.hash(accent, page, ink, muted);
}

/// A surah headpiece filling its box. Give it a height; the designs reflow
/// to any width.
class QuranHeadpiece extends StatelessWidget {
  const QuranHeadpiece({
    super.key,
    required this.surah,
    required this.style,
    required this.colors,
    this.draw,
  });

  final int surah;
  final QuranHeadpieceStyle style;
  final QuranHeadpieceColors colors;
  final ValueListenable<double>? draw;

  /// The height each design wants in the reader, before scaling.
  static double heightOf(QuranHeadpieceStyle style, {bool compact = false}) =>
      switch (style) {
        QuranHeadpieceStyle.finials ||
        QuranHeadpieceStyle.kashida => compact ? 60 : 104,
        QuranHeadpieceStyle.indopak => compact ? 58 : 92,
        QuranHeadpieceStyle.scribe => compact ? 52 : 80,
      };

  @override
  Widget build(BuildContext context) {
    final nameStyle = context.type.surahTitle.copyWith(
      color: colors.ink,
      height: 1.1,
    );
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _HeadpiecePainter(
            surah: surah,
            style: style,
            colors: colors,
            nameStyle: nameStyle,
            drawOf: draw,
          ),
        ),
      ),
    );
  }
}

String _surahGlyph(int n, {bool word = false}) =>
    'surah${n.toString().padLeft(3, '0')}${word ? ' surah-icon' : ''}';

String _urdu(int n) =>
    String.fromCharCodes('$n'.codeUnits.map((c) => c - 0x30 + 0x06F0));

String _arabic(int n) =>
    String.fromCharCodes('$n'.codeUnits.map((c) => c - 0x30 + 0x0660));

double _ph(double t, double a, double b) => QuranGeometry.phase(t, a, b);

class _HeadpiecePainter extends CustomPainter {
  _HeadpiecePainter({
    required this.surah,
    required this.style,
    required this.colors,
    required this.nameStyle,
    this.drawOf,
  }) : super(repaint: drawOf);

  final int surah;
  final QuranHeadpieceStyle style;
  final QuranHeadpieceColors colors;
  final TextStyle nameStyle;
  final ValueListenable<double>? drawOf;

  Color get accent => colors.accent;
  Color get page => colors.page;

  Paint _stroke(double w, [double a = 1]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = accent.withValues(alpha: accent.a * a);

  Paint _fill(Color c, [double a = 1]) =>
      Paint()..color = c.withValues(alpha: c.a * a);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 60 || size.height < 16) return;
    final t = (drawOf?.value ?? 1).clamp(0.0, 1.0);
    if (t <= 0) return;
    switch (style) {
      case QuranHeadpieceStyle.scribe:
        _scribe(canvas, size, t);
      case QuranHeadpieceStyle.finials:
        _finials(canvas, size, t);
      case QuranHeadpieceStyle.kashida:
        _kashida(canvas, size, t);
      case QuranHeadpieceStyle.indopak:
        _indopak(canvas, size, t);
    }
  }

  // ------------------------------------------------------------- shared

  /// Lays out the surah-name calligraphy at [height], shrunk to [maxWidth].
  TextPainter _name(double height, double maxWidth, {bool word = false}) {
    var fs = height;
    late TextPainter tp;
    for (var i = 0; i < 4; i++) {
      tp = TextPainter(
        text: TextSpan(
          text: _surahGlyph(surah, word: word),
          style: nameStyle.copyWith(fontSize: fs),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();
      if (tp.width <= maxWidth) break;
      fs *= maxWidth / tp.width * 0.98;
    }
    return tp;
  }

  /// Paints [tp] centred on [center], revealed right to left by [reveal].
  void _writeIn(Canvas canvas, TextPainter tp, Offset center, double reveal) {
    if (reveal <= 0) return;
    final box = Rect.fromCenter(
      center: center,
      width: tp.width,
      height: tp.height,
    );
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        box.right - (box.width + 8) * reveal,
        box.top - 20,
        box.right + 4,
        box.bottom + 20,
      ),
    );
    tp.paint(canvas, box.topLeft);
    canvas.restore();
  }

  /// Clips to the part of the canvas already laid, sweeping right to left.
  void _rtlClip(Canvas canvas, Size size, double t) => canvas.clipRect(
    Rect.fromLTRB(size.width * (1 - t), -50, size.width, size.height + 50),
  );

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    Color color, {
    String family = 'Amiri',
    FontWeight weight = FontWeight.w700,
    double? maxWidth,
    double opacity = 1,
  }) {
    if (opacity <= 0) return;
    var fs = size;
    late TextPainter tp;
    for (var i = 0; i < 6; i++) {
      tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: family,
            fontSize: fs,
            fontWeight: weight,
            height: family == 'IndoPak' ? 1.25 : 1,
            color: color.withValues(alpha: color.a * opacity),
          ),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();
      if (maxWidth == null || tp.width <= maxWidth) break;
      fs *= maxWidth / tp.width * 0.97;
    }
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  static Path _petal(Offset o, double a, double len, double hw) {
    final d = Offset(math.cos(a), math.sin(a));
    final n = Offset(-d.dy, d.dx);
    final tip = o + d * len;
    final mid = o + d * len * 0.5;
    final l = mid + n * hw * 2;
    final r = mid - n * hw * 2;
    return Path()
      ..moveTo(o.dx, o.dy)
      ..quadraticBezierTo(l.dx, l.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(r.dx, r.dy, o.dx, o.dy)
      ..close();
  }

  static Path _blossom(Offset c, double r, int petals, double rot) {
    var p = Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.5));
    for (var i = 0; i < petals; i++) {
      final a = rot + i * 2 * math.pi / petals;
      p = Path.combine(
        PathOperation.union,
        p,
        Path()..addOval(
          Rect.fromCircle(
            center: c + Offset(math.cos(a), math.sin(a)) * r * 0.55,
            radius: r * 0.45,
          ),
        ),
      );
    }
    return p;
  }

  // ------------------------------------------------- A · the scribe's frame

  void _scribe(Canvas canvas, Size size, double t) {
    final w = math.max(1.0, size.height / 60);
    final p = Rect.fromLTWH(
      w / 2,
      size.height * 0.06,
      size.width - w,
      size.height * 0.88,
    );
    final band = p.height * 0.16;
    final inner = p.deflate(band);

    final frameT = _ph(t, 0, 0.45);
    if (frameT > 0) {
      canvas.save();
      _rtlClip(canvas, size, frameT);
      canvas.drawRect(inner, _fill(page));
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(p.deflate(w * 1.6))
        ..addRect(inner.inflate(w * 0.2));
      canvas.drawPath(ring, _fill(accent, 0.78));
      final mid = p.deflate(band / 2 + w * 0.4);
      canvas.drawRect(
        mid,
        _fill(page)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.6,
      );
      canvas.drawRect(p, _stroke(w));
      canvas.drawRect(inner, _stroke(w * 0.6, 0.8));
      for (final k in [
        mid.topLeft,
        mid.topRight,
        mid.bottomLeft,
        mid.bottomRight,
      ]) {
        final ros = QuranGeometry.lobedCircle(k, band * 0.62, depth: 0.18);
        canvas.drawPath(ros, _fill(page));
        canvas.drawPath(ros, _stroke(w * 0.8));
        canvas.drawCircle(k, band * 0.2, _fill(accent));
      }
      canvas.restore();
    }

    final h = inner.height * 0.8;
    final cart = Rect.fromCenter(
      center: inner.center,
      width: math.min(
        inner.width * 0.52,
        math.max(h * 4.4, inner.width * 0.42),
      ),
      height: h,
    );
    final cartT = _ph(t, 0.35, 0.7);
    if (cartT > 0) {
      final shape = CartouchePainter.shape(cart);
      canvas.drawPath(shape, _fill(accent, 0.1 * cartT));
      canvas.drawPath(QuranGeometry.partial(shape, cartT), _stroke(w));
    }

    final name = _name(cart.height * 1.05, cart.width * 0.78);
    _writeIn(canvas, name, cart.center, _ph(t, 0.45, 0.9));

    final medT = _ph(t, 0.6, 0.95);
    if (medT > 0) {
      final r = math.min(inner.height * 0.42, (cart.left - inner.left) * 0.3);
      if (r > 4) {
        for (final (x, n) in [
          ((cart.right + inner.right) / 2, surah),
          ((inner.left + cart.left) / 2, quran.getVerseCount(surah)),
        ]) {
          final o = Offset(x, inner.center.dy);
          final ros = QuranGeometry.lobedCircle(o, r * medT, depth: 0.14);
          canvas.drawPath(ros, _fill(page));
          canvas.drawPath(ros, _stroke(w * 0.9));
          if (medT > 0.6) {
            _text(
              canvas,
              _arabic(n),
              o + Offset(0, r * 0.06),
              r * 0.85,
              accent,
              maxWidth: r * 1.4,
              opacity: (medT - 0.6) / 0.4,
            );
          }
        }
      }
    }
  }

  // ------------------------------------- E · open calligraphy, half-roses

  void _finials(Canvas canvas, Size size, double t) {
    final w = math.max(1.0, size.height / 70);
    final y = size.height / 2;
    final name = _name(size.height * 0.86, size.width * 0.66, word: true);
    final nameRect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: name.width,
      height: name.height,
    );
    final ruleT = Curves.easeOutCubic.transform(_ph(t, 0, 0.4));
    final half = size.height * 0.34 * ruleT;
    final r = math.min(size.height * 0.3, nameRect.left * 0.42);
    for (final s in [-1.0, 1.0]) {
      final x = s < 0 ? nameRect.left - w * 2 : nameRect.right + w * 2;
      if (ruleT > 0) {
        canvas.drawLine(Offset(x, y - half), Offset(x, y + half), _stroke(w));
        canvas.drawLine(
          Offset(x + s * w * 2.4, y - half * 0.8),
          Offset(x + s * w * 2.4, y + half * 0.8),
          _stroke(w * 0.5, 0.7),
        );
        for (final yy in [y - half, y + half]) {
          canvas.drawCircle(Offset(x, yy), w * 1.6 * ruleT, _fill(accent));
        }
      }
      if (r > 3) {
        final o = Offset(x + s * w * 3.4, y);
        _halfRose(canvas, o, r, s, _ph(t, 0.3, 0.8), w);
        final dotT = _ph(t, 0.7, 0.95);
        if (dotT > 0) {
          canvas.drawCircle(
            Offset(o.dx + s * r * 1.5, y),
            r * 0.1 * dotT,
            _fill(accent),
          );
        }
      }
    }
    final k = _ph(t, 0.2, 0.8);
    _writeIn(canvas, name, nameRect.center, k);
  }

  void _halfRose(
    Canvas canvas,
    Offset o,
    double r,
    double side,
    double t,
    double w,
  ) {
    if (t <= 0) return;
    final base = side > 0 ? 0.0 : math.pi;
    const outer = 7;
    for (var i = 0; i < outer; i++) {
      final k = _ph(t, i / outer * 0.5, 0.5 + i / outer * 0.5);
      if (k <= 0) continue;
      final a = base + (-math.pi / 2 + math.pi * (i + 0.5) / outer) * side;
      final pt = _petal(o, a, r * Curves.easeOutBack.transform(k), r * 0.2);
      canvas.drawPath(pt, _fill(page));
      canvas.drawPath(pt, _fill(accent, 0.12));
      canvas.drawPath(pt, _stroke(w * 0.85));
    }
    final ki = _ph(t, 0.4, 1);
    if (ki <= 0) return;
    const inner = 4;
    for (var i = 0; i < inner; i++) {
      final a = base + (-math.pi / 2 + math.pi * (i + 0.5) / inner) * side;
      canvas.drawPath(
        _petal(o, a, r * 0.55 * ki, r * 0.17),
        _fill(accent, 0.5),
      );
    }
    canvas.drawCircle(o, r * 0.16 * ki, _fill(accent));
  }

  // --------------------------------------------- F · the kashida stroke

  void _kashida(Canvas canvas, Size size, double t) {
    final w = math.max(1.0, size.height / 70);
    final cx = size.width / 2;
    final y = size.height * 0.88;
    final k = Curves.easeOutCubic.transform(_ph(t, 0, 0.5));
    if (k > 0) {
      final reach = size.width * 0.42 * k;
      final thick = size.height * 0.035;
      final blade = Path()
        ..moveTo(cx - reach, y)
        ..quadraticBezierTo(cx - reach * 0.4, y - thick, cx, y - thick)
        ..quadraticBezierTo(cx + reach * 0.4, y - thick, cx + reach, y)
        ..quadraticBezierTo(cx + reach * 0.4, y + thick, cx, y + thick)
        ..quadraticBezierTo(cx - reach * 0.4, y + thick, cx - reach, y)
        ..close();
      canvas.drawPath(blade, _fill(accent, 0.85));
      final rosT = _ph(t, 0.35, 0.75);
      if (rosT > 0) {
        final r = size.height * 0.11 * Curves.easeOutBack.transform(rosT);
        final o = Offset(cx, y);
        final ros = QuranGeometry.lobedCircle(o, r, depth: 0.16);
        canvas.drawPath(ros, _fill(page));
        canvas.drawPath(ros, _stroke(w));
        canvas.drawCircle(o, r * 0.3, _fill(accent));
        for (final s in [-1.0, 1.0]) {
          canvas.drawCircle(
            Offset(cx + s * (reach + w * 4), y),
            w * 1.8 * rosT,
            _fill(accent),
          );
        }
      }
    }
    final name = _name(size.height * 0.62, size.width * 0.7, word: true);
    _writeIn(canvas, name, Offset(cx, size.height * 0.4), _ph(t, 0.2, 0.8));
  }

  // ------------------------------------------- K3 · IndoPak paisley band

  static Path _paisley(double r) {
    final b = Offset(0, r * 0.18);
    return Path()
      ..moveTo(b.dx - r * 0.55, b.dy)
      ..cubicTo(
        b.dx - r * 0.55,
        b.dy + r * 0.62,
        b.dx + r * 0.55,
        b.dy + r * 0.62,
        b.dx + r * 0.55,
        b.dy,
      )
      ..cubicTo(
        b.dx + r * 0.55,
        b.dy - r * 0.55,
        b.dx + r * 0.1,
        b.dy - r * 0.75,
        b.dx + r * 0.42,
        b.dy - r * 1.05,
      )
      ..cubicTo(
        b.dx - r * 0.35,
        b.dy - r * 0.95,
        b.dx - r * 0.55,
        b.dy - r * 0.45,
        b.dx - r * 0.55,
        b.dy,
      )
      ..close();
  }

  void _paisleyStrip(Canvas canvas, Rect strip, bool vertical, double w) {
    final b = vertical ? strip.width : strip.height;
    final len = vertical ? strip.height : strip.width;
    final n = math.max(1, (len / (b * 1.6)).floor());
    final outline = _stroke(w * 1.2);
    for (var i = 0; i < n; i++) {
      final u = (i + 0.5) * len / n;
      final o = vertical
          ? Offset(strip.center.dx, strip.top + u)
          : Offset(strip.left + u, strip.center.dy);
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.rotate(
        (vertical ? math.pi / 2 : 0) + (i.isOdd ? math.pi / 2 : -math.pi / 2),
      );
      canvas.drawPath(_paisley(b * 0.5), _fill(page));
      canvas.translate(0, b * 0.06);
      canvas.scale(0.55);
      canvas.drawPath(_paisley(b * 0.5), outline..strokeWidth = w * 1.2 / 0.55);
      canvas.restore();
    }
  }

  void _indopak(Canvas canvas, Size size, double t) {
    final w = math.max(1.0, size.height / 64);
    final box = Offset.zero & size;
    final band = size.height * 0.19;
    final inner = box.deflate(band);
    final sideW = math.min(inner.width * 0.2, inner.height * 1.6);
    final right = Rect.fromLTRB(
      inner.right - sideW,
      inner.top,
      inner.right,
      inner.bottom,
    );
    final left = Rect.fromLTRB(
      inner.left,
      inner.top,
      inner.left + sideW,
      inner.bottom,
    );
    final mid = Rect.fromLTRB(
      left.right + band * 0.5,
      inner.top,
      right.left - band * 0.5,
      inner.bottom,
    );

    final lay = Curves.easeInOutCubic.transform(_ph(t, 0, 0.55));
    if (lay > 0) {
      canvas.save();
      _rtlClip(canvas, size, lay);
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box)
        ..addRect(inner);
      canvas.drawPath(ring, _fill(accent, 0.9));
      for (final x in [left.right, right.left - band * 0.5]) {
        canvas.drawRect(
          Rect.fromLTWH(x, inner.top, band * 0.5, inner.height),
          _fill(accent, 0.9),
        );
      }
      final across = size.width - band * 2;
      _paisleyStrip(canvas, Rect.fromLTWH(band, 0, across, band), false, w);
      _paisleyStrip(
        canvas,
        Rect.fromLTWH(band, size.height - band, across, band),
        false,
        w,
      );
      final down = size.height - band * 2;
      _paisleyStrip(canvas, Rect.fromLTWH(0, band, band, down), true, w);
      _paisleyStrip(
        canvas,
        Rect.fromLTWH(size.width - band, band, band, down),
        true,
        w,
      );
      for (final k in [
        Offset(band / 2, band / 2),
        Offset(size.width - band / 2, band / 2),
        Offset(band / 2, size.height - band / 2),
        Offset(size.width - band / 2, size.height - band / 2),
      ]) {
        canvas.drawPath(_blossom(k, band * 0.34, 4, math.pi / 4), _fill(page));
        canvas.drawCircle(k, band * 0.1, _fill(accent));
      }
      canvas.drawRect(
        inner.inflate(w * 0.2),
        _fill(page)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.6,
      );
      canvas.restore();
    }

    final nameT = _ph(t, 0.45, 0.8);
    final sideT = _ph(t, 0.65, 1);
    final h = mid.height;
    _text(
      canvas,
      'سُوْرَةُ ${quran.getSurahNameArabic(surah)}',
      mid.center - Offset(0, h * 0.12),
      h * 0.42,
      colors.ink,
      family: 'IndoPak',
      weight: FontWeight.w400,
      maxWidth: mid.width * 0.9,
      opacity: nameT,
    );
    final meccan = quran.getPlaceOfRevelation(surah) == 'Makkah';
    _text(
      canvas,
      meccan ? 'مَكِّيَّةٌ' : 'مَدَنِيَّةٌ',
      mid.center + Offset(0, h * 0.3),
      h * 0.2,
      accent,
      family: 'IndoPak',
      weight: FontWeight.w400,
      opacity: nameT,
    );
    for (final (r, label, n) in [
      (right, 'اٰيَاتُهَا', quran.getVerseCount(surah)),
      (left, 'رُكُوْعَاتُهَا', quranRukuCounts[surah - 1]),
    ]) {
      _text(
        canvas,
        label,
        r.center - Offset(0, r.height * 0.17),
        r.height * 0.22,
        colors.muted,
        family: 'IndoPak',
        weight: FontWeight.w400,
        maxWidth: r.width * 0.86,
        opacity: sideT,
      );
      _text(
        canvas,
        _urdu(n),
        r.center + Offset(0, r.height * 0.2),
        r.height * 0.3,
        accent,
        family: 'IndoPak',
        weight: FontWeight.w400,
        opacity: sideT,
      );
    }
  }

  @override
  bool shouldRepaint(_HeadpiecePainter old) =>
      old.surah != surah ||
      old.style != style ||
      old.colors != colors ||
      old.nameStyle != nameStyle ||
      old.drawOf != drawOf;
}
