import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'garden_flowers.dart';
import 'garden_mesh.dart';
import 'garden_scene.dart';
import 'light_item.dart';

enum GardenButton { open, ready, retry, stop, reallyStop, keep }

/// A button of one job, and where it stands in the open garden.
@immutable
class GardenButtonSpot {
  const GardenButtonSpot(
    this.item,
    this.button,
    this.label,
    this.rect,
    this.style,
  );
  final LightItem item;
  final GardenButton button;
  final String label;
  final Rect rect;
  final TextStyle style;

  /// The one that matters most is filled.
  bool get strong => switch (button) {
    GardenButton.open ||
    GardenButton.ready ||
    GardenButton.retry ||
    GardenButton.reallyStop => true,
    GardenButton.stop || GardenButton.keep => false,
  };
}

/// One line or number, already measured.
class _Text {
  _Text(this.painter, this.at, [this.paint]);
  final TextPainter painter;
  final Offset at;

  /// The very large type is shaded from the ink to its flower's colour.
  final Paint? paint;
}

class GardenCellSpot {
  GardenCellSpot(this.item, this.rect, this._texts);
  final LightItem item;
  final Rect rect;
  final List<_Text> _texts;
}

/// The words of the open garden, measured and placed. All of it is relative
/// to the page's edge, which is where the garden begins.
class GardenWords {
  GardenWords._(
    this.key,
    this.cells,
    this.buttons,
    this.openTo,
    this.block,
    this._halo,
  );

  /// Differs when the words change, and not when only a number moves on.
  final Object key;
  final List<GardenCellSpot> cells;
  final List<GardenButtonSpot> buttons;
  final double openTo;
  final GardenBlock block;
  final Color _halo;

  /// Lays out [items] for a window of [size]. [asking] is the job whose
  /// Stop waits for a yes.
  static GardenWords lay({
    required List<LightItem> items,
    required LightKind? asking,
    required Size size,
    required EdgeInsets safe,
    required double tallest,
    required double textScale,
    required TextDirection direction,
    required GardenPalette colors,
    required TextStyle font,
    required String Function(double progress) percent,
    required String Function(double progress) number,
    required ({String open, String retry, String stop}) say,
  }) {
    // Big type gives way first where the window is low or text is large.
    late GardenWords words;
    for (var fit = 1.0; fit > .42; fit -= .08) {
      words = _lay(
        items,
        asking,
        size,
        safe,
        tallest,
        textScale,
        direction,
        colors,
        font,
        percent,
        number,
        say,
        fit,
      );
      // Several flowers stand under their words, and need room for it.
      final spare = items.length == 1 ? 24 : 148;
      if (words.block.height + spare <= words.openTo) break;
    }
    return words;
  }

  static GardenWords _lay(
    List<LightItem> items,
    LightKind? asking,
    Size size,
    EdgeInsets safe,
    double tallest,
    double textScale,
    TextDirection direction,
    GardenPalette colors,
    TextStyle font,
    String Function(double) percent,
    String Function(double) number,
    ({String open, String retry, String stop}) say,
    double fit,
  ) {
    final w = size.width, n = items.length, one = n == 1, wide = w >= 700;
    final rtl = direction == TextDirection.rtl;
    final most = one
        ? 9.0
        : tallest < 440
        ? 1.2
        : n == 3 && !wide
        ? 1.25
        : 9.0;
    final ts = math.min(textScale, most) * math.max(fit, .7);
    final span = math.min(w, 780.0), edge = (w - span) / 2;
    final col = one ? 0.0 : math.min(w / n, 300.0);
    final side = math.max(0.0, (rtl ? safe.right : safe.left) - edge);
    final x0 = one
        ? edge + math.max(wide ? 40.0 : 26.0, side + 8)
        : (w - col * n) / 2;
    final room = one
        ? math.max(120.0, span * (wide ? .44 : .52) - (wide ? 40 : 18))
        : col - 14;
    final double big =
        fit *
        (one
            ? (wide ? 190 : 150) * math.min(1.0, w / 402)
            : wide
            ? 92.0
            : math.min(74.0, col * .56));
    final ink = inkOf(colors), align = one ? TextAlign.start : TextAlign.center;

    TextPainter text(
      String s,
      double fs, {
      FontWeight weight = FontWeight.w700,
      double height = 1.22,
      int? lines,
      double alpha = 1,
      Paint? paint,
      double? width,
    }) {
      TextPainter make(double fs) => TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: font.fontFamily,
            fontFamilyFallback: font.fontFamilyFallback,
            locale: font.locale,
            fontSize: fs,
            height: height,
            fontWeight: weight,
            leadingDistribution: TextLeadingDistribution.even,
            color: paint == null ? rgbColor(ink, alpha) : null,
            foreground: paint,
          ),
        ),
        textDirection: direction,
        textAlign: align,
        maxLines: lines,
        ellipsis: lines == null ? null : '…',
      )..layout(minWidth: width ?? 0, maxWidth: width ?? double.infinity);
      var p = make(fs);
      // A long word never breaks in two.
      while (width != null && p.minIntrinsicWidth > width && fs > 11) {
        p.dispose();
        p = make(fs -= .5);
      }
      return p;
    }

    Paint shade(LightKind kind, double h) {
      final tone =
          colors.tones[switch (kind) {
            LightKind.video => FlowerColor.main,
            LightKind.download => FlowerColor.far,
            LightKind.recitation => FlowerColor.gold,
          }]!;
      return Paint()
        ..shader = ui.Gradient.linear(Offset(0, h * .28), Offset(0, h * .82), [
          rgbColor(ink),
          rgbColor(
            mix3(
              ink,
              colors.dark ? tone.tip : tone.foot,
              colors.dark ? .72 : .62,
            ),
          ),
        ]);
    }

    final top = (one ? 36.0 : 28.0) * math.max(fit, .6);
    final heads = <List<_Text>>[];
    var headH = 0.0;
    for (final item in items) {
      final parts = <_Text>[], word = item.headline;
      double h;
      if (word != null) {
        var fs = big * (one ? .60 : .58);
        final free = text(word, fs);
        if (free.width > room) fs *= room / free.width;
        free.dispose();
        // A book's long title goes on several lines instead of getting tiny.
        final least = (one ? 34.0 : 22.0) * math.min(ts, 1.3);
        final long = fs < least;
        final height = long ? 1.15 : 1.3;
        if (long) fs = least;
        final paint = shade(item.kind, fs * height);
        final p = text(
          word,
          fs,
          height: height,
          paint: paint,
          width: room,
          lines: long ? 3 : 1,
        );
        h = p.height;
        parts.add(_Text(p, Offset.zero, paint));
      } else {
        final full = percent(item.progress), digits = number(item.progress);
        final sign = full.replaceFirst(digits, '').trim();
        final before = full.indexOf(digits) > 0;
        h = big * .92;
        final paint = shade(item.kind, big);
        var fs = big;
        var p = text(digits, fs, height: 1, paint: paint);
        var q = text(sign, fs * .30, height: 1);
        final total = p.width + q.width + fs * .05;
        if (total > room) {
          fs *= room / total;
          p = text(digits, fs, height: 1, paint: paint);
          q = text(sign, fs * .30, height: 1);
        }
        final gap = fs * .05, width = p.width + q.width + gap;
        final x = !one
            ? (room - width) / 2
            : rtl
            ? room - width
            : 0.0;
        final signLeft = rtl != before, y = (h - p.height) / 2;
        parts
          ..add(_Text(p, Offset(signLeft ? x + q.width + gap : x, y), paint))
          ..add(
            _Text(q, Offset(signLeft ? x : x + p.width + gap, y + fs * .17)),
          );
      }
      heads.add(parts);
      headH = math.max(headH, h);
    }

    final cells = <GardenCellSpot>[], buttons = <GardenButtonSpot>[];
    final bodies = <double>[];
    for (var i = 0; i < n; i++) {
      final item = items[i], ask = item.kind == asking;
      var y = headH;
      void add(
        String s,
        double fs, {
        FontWeight weight = FontWeight.w700,
        double gap = 0,
        double alpha = 1,
        required int lines,
      }) {
        if (s.isEmpty) return;
        y += gap;
        final p = text(
          s,
          fs * ts,
          weight: weight,
          width: room,
          alpha: alpha,
          lines: lines,
          height: rtl ? 1.4 : 1.2,
        );
        heads[i].add(_Text(p, Offset(0, y)));
        y += p.height;
      }

      add(
        ask ? item.stopTitle : item.line,
        one ? 23.0 : (wide ? 19.0 : 16.5),
        lines: 4,
      );
      add(
        ask ? item.stopBody : item.under,
        one ? 17.0 : (wide ? 16.0 : 14.0),
        weight: FontWeight.w400,
        gap: 3,
        alpha: .92,
        lines: 4,
      );
      bodies.add(y);
    }
    final body = bodies.reduce(math.max);
    final rowTop = top + body + 14;
    var rowH = 0.0;
    for (var i = 0; i < n; i++) {
      final item = items[i], ask = item.kind == asking;
      final start = one ? x0 : x0 + col * i + 7;
      final x = rtl ? w - start - room : start;
      cells.add(
        GardenCellSpot(item, Rect.fromLTWH(x, top, room, bodies[i]), heads[i]),
      );
      final want = ask
          ? [
              (GardenButton.reallyStop, say.stop),
              (GardenButton.keep, item.keep),
            ]
          : [
              for (final a in item.actions)
                switch (a) {
                  LightAction.open => (GardenButton.open, say.open),
                  LightAction.ready => (GardenButton.ready, item.readyLabel),
                  LightAction.retry => (GardenButton.retry, say.retry),
                  LightAction.stop => (GardenButton.stop, say.stop),
                },
            ];
      final wideRoom = room + (one ? 20 : 8), pad = one ? 42.0 : 30.0;
      final double fs = (one ? 18.0 : 16.0) * math.min(1.5, ts);
      final sized = <(GardenButton, String, double, double)>[];
      for (final (b, label) in want) {
        final free = text(label, fs);
        final bw = math.min(free.width.ceilToDouble() + pad, wideRoom);
        free.dispose();
        final p = text(label, fs, width: bw - pad + 8);
        sized.add((b, label, bw, math.max(44, p.height + 12)));
        p.dispose();
      }
      // Rows, as they fit.
      final rows = <List<(GardenButton, String, double, double)>>[];
      var used = 0.0;
      for (final b in sized) {
        if (rows.isEmpty || used + 10 + b.$3 > wideRoom) {
          rows.add([b]);
          used = b.$3;
        } else {
          rows.last.add(b);
          used += 10 + b.$3;
        }
      }
      var y = rowTop;
      for (final row in rows) {
        final width = row.fold(-10.0, (s, b) => s + b.$3 + 10);
        final high = row.map((b) => b.$4).reduce(math.max);
        var at = one ? start : start + (room - width) / 2;
        for (final (b, label, bw, _) in row) {
          buttons.add(
            GardenButtonSpot(
              item,
              b,
              label,
              Rect.fromLTWH(rtl ? w - at - bw : at, y, bw, high),
              TextStyle(
                fontFamily: font.fontFamily,
                fontFamilyFallback: font.fontFamilyFallback,
                locale: font.locale,
                fontSize: fs,
                height: 1.2,
                fontWeight: FontWeight.w700,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          );
          at += bw + 10;
        }
        y += high + 8;
      }
      if (rows.isNotEmpty) rowH = math.max(rowH, y - 8 - rowTop);
    }
    final high = rowTop + rowH;
    final need = math.max(436.0, high + (one ? 150 : 232));
    return GardenWords._(
      Object.hashAll([
        size,
        asking,
        textScale,
        direction,
        colors.dark,
        colors.hue,
        for (final i in items) ...[
          i.kind,
          i.id,
          i.state,
          i.headline,
          i.line,
          i.under,
          i.trying,
          if (i.headline == null) number(i.progress).length,
        ],
      ]),
      cells,
      buttons,
      math.min(need, tallest).roundToDouble(),
      GardenBlock(high, x0, one ? x0 + room + 24 : x0 + col * n),
      rgbColor(colors.page, colors.dark ? .72 : .66),
    );
  }

  static Rgb inkOf(GardenPalette p) =>
      p.dark ? const (.984, .961, .902) : hsl(p.hue, .5, .13);

  void paint(Canvas canvas) {
    for (final c in cells) {
      final r = c.rect;
      final around = Rect.fromLTRB(
        r.left - 46,
        r.top - 34,
        r.right + 46,
        r.bottom + 78,
      );
      canvas
        ..save()
        ..translate(around.center.dx, around.center.dy)
        ..scale(around.width / 2, around.height / 2)
        ..drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              1,
              [_halo, _halo, _halo.withValues(alpha: 0)],
              const [0, .4, 1],
            ),
        )
        ..restore();
      for (final t in c._texts) {
        canvas
          ..save()
          ..translate(r.left + t.at.dx, r.top + t.at.dy);
        t.painter.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
  }

  void dispose() {
    for (final c in cells) {
      for (final t in c._texts) {
        t.painter.dispose();
      }
    }
  }
}
