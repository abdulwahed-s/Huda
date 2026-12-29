// Original vector plates. Coordinates are internal to the drawings.
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_tokens.dart';

import 'special_event/event_visual_identity.dart';
import 'special_event/home_occasion.dart';

const tau = m.pi * 2;
Color mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;
Color dim(Color a, double opacity) => a.withValues(alpha: opacity.clamp(0, 1));
double part(double t, double start, double end) =>
    Curves.easeInOut.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

class HomeEventScenePainter extends CustomPainter {
  HomeEventScenePainter(
    BuildContext context,
    this.day,
    this.t, {
    this.header = false,
    this.flat = false,
    this.artY,
  }) : token = context.tokens,
       paper = Theme.of(context).colorScheme.surface,
       rtl = Directionality.of(context) == TextDirection.rtl;
  final HudaTokens token;
  final Color paper;
  final bool rtl, header, flat;
  final double? artY;
  final double t;
  final HomeOccasion day;
  IslamicEventKind? get id => day.kind;
  Color get teal => token.chromeEnd;
  Color get pine => token.chrome;
  Color get night => mix(pine, Colors.black, .63);
  Color get gold => token.gilt;
  Color get bright => mix(token.onChrome, gold, .18);
  Color get honey => hue(-15, .62, .55);
  Color get bronze => mix(honey, night, .58);
  Color get green => hue(95, .36, .36);
  Color hue(double by, double s, double l) => HSLColor.fromColor(gold)
      .withHue((HSLColor.fromColor(gold).hue + by + 360) % 360)
      .withSaturation(s)
      .withLightness(l)
      .toColor();
  Color get accent => switch (id) {
    IslamicEventKind.friday =>
      day.night ? hue(189, .49, .38) : mix(teal, hue(119, .6, .57), .66),
    IslamicEventKind.ramadan => hue(198, .49, .43),
    IslamicEventKind.eidAlFitr => hue(-38, .65, .56),
    IslamicEventKind.eidAlAdha => hue(-77, .49, .43),
    IslamicEventKind.dayOfArafah => hue(-22, .46, .58),
    IslamicEventKind.lastTenRamadan => hue(219, .40, .48),
    IslamicEventKind.ashura => hue(147, .53, .42),
    IslamicEventKind.whiteDaysFasting ||
    IslamicEventKind.whiteDaysMondayThursdayFasting => hue(157, .34, .66),
    IslamicEventKind.mondayThursdayFasting =>
      day.thursday ? hue(147, .45, .5) : hue(109, .37, .48),
    IslamicEventKind.daysOfTashreeq => hue(-47, .53, .45),
    IslamicEventKind.sacredMonth => hue(39, .4, .43),
    _ => honey,
  };
  late Canvas c;
  late double w, h;
  double get u => part(t, .03, .82);
  double get drift => 1 - u;
  double get pulse => m.sin(t * m.pi);
  double get light => day.night
      ? 0.68
      : day.afterAsr
      ? 0.78
      : 1;
  Paint pen(Color color, double stroke) => Paint()
    ..color = color
    ..strokeWidth = stroke
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint fill(Color color) => Paint()..color = color;
  void path(Path p, Color col, [double? width]) =>
      c.drawPath(p, width == null ? fill(col) : pen(col, width));
  Path poly(List<double> p, {bool close = true}) {
    final result = Path()..moveTo(p[0], p[1]);
    for (int i = 2; i < p.length; i += 2) {
      result.lineTo(p[i], p[i + 1]);
    }
    return close ? (result..close()) : result;
  }

  void mark(List<double> xy, Color col, [double stroke = 1]) =>
      path(poly(xy, close: false), col, stroke);
  void grad(
    Path p,
    List<Color> colors, {
    Alignment a = Alignment.topLeft,
    Alignment b = Alignment.bottomRight,
  }) {
    c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: a,
          end: b,
          colors: colors,
        ).createShader(p.getBounds()),
    );
  }

  void metal(Path p) => grad(
    p,
    [bronze, bright, honey, gold, bright, bronze],
    a: Alignment.centerLeft,
    b: Alignment.centerRight,
  );
  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Color col, [
    double? width,
  ]) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
    width == null ? fill(col) : pen(col, width),
  );
  void dot(double x, double y, double r, Color col) =>
      c.drawCircle(Offset(x, y), r, fill(col));
  void halo(double x, double y, double r, Color col, double alpha) {
    final center = Offset(x, y);
    c.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [dim(col, alpha), dim(col, alpha * .4), dim(col, 0)],
          stops: const [0, .4, 1],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  void at(double x, double y, double scale, double angle, VoidCallback draw) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.scale(scale);
    draw();
    c.restore();
  }

  void star(double x, double y, double r, Color col) {
    at(
      x,
      y,
      r,
      0,
      () => path(
        Path()
          ..moveTo(0, -1.4)
          ..quadraticBezierTo(.1, -.12, 1, 0)
          ..quadraticBezierTo(.1, .12, 0, 1.4)
          ..quadraticBezierTo(-.1, .12, -1, 0)
          ..quadraticBezierTo(-.1, -.12, 0, -1.4),
        col,
      ),
    );
  }

  void pearl(double x, double y, double r, {Color? shade}) {
    final base = shade ?? mix(bright, teal, .36);
    halo(x, y, r * 2.4, bright, .28 * light);
    c.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.38, -.45),
          radius: .82,
          colors: [
            bright,
            mix(bright, base, .2),
            base,
            mix(base, night, .3),
            bright,
          ],
          stops: const [0, .32, .76, .88, 1],
        ).createShader(Rect.fromCircle(center: Offset(x, y), radius: r)),
    );
    oval(x - r * .34, y - r * .46, r * .18, r * .1, Colors.white);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    c = canvas;
    w = size.width;
    h = size.height;
    c.save();
    if (rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    tide();
    c.restore();
  }

  @override
  bool shouldRepaint(HomeEventScenePainter old) =>
      t != old.t ||
      day != old.day ||
      token != old.token ||
      paper != old.paper ||
      rtl != old.rtl ||
      header != old.header ||
      flat != old.flat ||
      artY != old.artY;

  void perfume() {
    // Cut crystal, an amber reservoir, a metal collar and a glass finial.
    final flask = poly([
      -12,
      -16,
      12,
      -16,
      32,
      -4,
      35,
      27,
      26,
      40,
      -26,
      40,
      -35,
      27,
      -32,
      -4,
    ]);
    grad(flask, [bright, teal, night, mix(teal, bright, .28), night, bright]);
    path(flask, dim(bright, .89), 1);
    final amber = poly([-26, 7, 26, 7, 27, 25, 21, 34, -21, 34, -27, 25]);
    grad(
      amber,
      [gold, honey, bronze, honey, gold],
      a: Alignment.centerLeft,
      b: Alignment.centerRight,
    );
    oval(0, 7, 26, 2, dim(bright, .47));
    for (final d in [-1.0, 1.0]) {
      grad(
        poly([
          d * 12,
          -15,
          d * 32,
          -4,
          d * 35,
          27,
          d * 26,
          40,
          d * 17,
          34,
          d * 20,
          -1,
        ]),
        [dim(bright, .78), dim(teal, .3), dim(bright, .38), dim(gold, .12)],
      );
      mark(
        [d * 11, -16, d * 20, -1, d * 17, 34, d * 26, 40],
        dim(bright, .84),
        .7,
      );
      mark([d * 32, -4, d * 20, -1, d * 8, -1], dim(bright, .76), .65);
    }
    metal(poly([-12, -26, 12, -26, 12, -14, -12, -14]));
    for (final y in [-26.0, -22.0, -14.0]) {
      mark([-13, y, 13, y], bright, 1.15);
    }
    final top = poly([-7, -26, -15, -41, -9, -50, 9, -50, 15, -41, 7, -26]);
    grad(top, [bright, accent, teal, bright]);
    path(top, gold, 1);
    mark(
      [-15, -41, 15, -41, 0, -26, -6, -41, 0, -50, 6, -41, 0, -26],
      bright,
      .9,
    );
    oval(0, 18, 11, 12, pine);
    oval(0, 18, 11, 12, gold, 1.1);
    star(0, 18, 6, gold);
    halo(-13, -23, 24, bright, .33 + .27 * pulse);
    star(-12, -24, 2 + 6 * pulse, bright);
    leaf(-39, 34, 37, -.58, mix(green, gold, .33));
    leaf(-37, 35, 34, 1.7, green);
    flower(-35, 33, 17, bright, -.3);
    flower(31, 40, 9, mix(bright, gold, .32), .6);
  }

  void lamp() {
    at(0, -5, 1, .1 * drift, () {
      halo(0, 4, 73, gold, .26 + .34 * u);
      oval(0, -46, 6, 7, gold, 1.8);
      metal(
        Path()
          ..moveTo(-25, -21)
          ..cubicTo(-21, -36, -4, -29, 0, -43)
          ..cubicTo(4, -29, 21, -36, 25, -21)
          ..close(),
      );
      final body = poly([-25, -19, 25, -19, 31, -7, 20, 33, -20, 33, -31, -7]);
      grad(
        body,
        [honey, gold, bright, gold, honey],
        a: Alignment.centerLeft,
        b: Alignment.centerRight,
      );
      path(body, bright, 1.2);
      halo(0, 8, 38, bright, .25 + .75 * u);
      for (final d in [-1.0, 1.0]) {
        path(
          poly([
            25 * d,
            -19,
            31 * d,
            -7,
            20 * d,
            33,
            10 * d,
            33,
            16 * d,
            -7,
            13 * d,
            -19,
          ]),
          dim(bronze, .46),
        );
        mark([d * 13, -20, d * 16, -7, d * 10, 33], bronze, 1.8);
        mark([d * 14, -20, d * 17, -7, d * 11, 33], bright, 1);
      }
      metal(poly([-22, 32, 22, 32, 26, 41, -26, 41]));
      for (final y in [-20.0, -7.0, 32.0, 41.0]) {
        mark([-26, y, 26, y], gold, 2);
      }
      star(0, 6, 9, Colors.white);
    });
    date(-27, 40, .1);
    date(-38, 31, -.52);
  }

  void glass() {
    final p = poly([-24, -43, 32, -43, 26, 34, -18, 34]);
    grad(p, [dim(bright, .7), dim(bright, .06), dim(bright, .38)]);
    path(p, bright, 1.2);
    oval(4, -43, 28, 5, bright, 1.5);
    grad(poly([-20, -15, 28, -15, 23, 29, -15, 29]), [
      mix(teal, bright, .55),
      dim(teal, .72),
      mix(teal, gold, .69),
    ]);
    oval(4, -15, 24, 5, dim(bright, .68));
    oval(4, 31, 21, 4, dim(bright, .52));
    mark([-17, -32, -13, 17], dim(bright, .86), 2.3);
    mark([25, -37, 23, -22], bright, 1.3);
    for (final (a, b) in [(11, 10), (8, 18), (-6, 1)]) {
      oval(a.toDouble(), b.toDouble(), 1.9, 2, bright, .7);
    }
  }

  void date(double x, double y, double a) => at(x, y, 1, a, () {
    grad(Path()..addOval(const Rect.fromLTWH(-17, -10, 34, 20)), [
      gold,
      honey,
      mix(honey, night, .7),
      night,
    ]);
    path(
      Path()
        ..moveTo(-12, -3)
        ..quadraticBezierTo(-5, -7, 7, -4),
      dim(bright, .64),
      1.2,
    );
    mark([-8, 0, 2, 1, 12, -1], bronze, 1);
    star(14, -1, 3, gold);
  });
  void dish() {
    for (int i = 0; i < 7; i++) {
      date((i % 3 - 1) * 27.0, (i ~/ 3) * 14.0 - 13, (i % 2 - .5) * .6);
    }
    leaf(24, 1, 43, .52, green);
    final bowl = Path()
      ..moveTo(-55, 15)
      ..lineTo(55, 15)
      ..quadraticBezierTo(43, 38, 13, 39)
      ..lineTo(18, 44)
      ..lineTo(-18, 44)
      ..lineTo(-13, 39)
      ..quadraticBezierTo(-43, 38, -55, 15)
      ..close();
    grad(bowl, [bright, mix(teal, bright, .74), teal, pine]);
    path(bowl, gold, 1.2);
    mark([-54, 17, 54, 17], gold, 2.4);
    path(
      Path()
        ..moveTo(-45, 24)
        ..quadraticBezierTo(0, 37, 45, 24),
      dim(bright, .82),
      1.3,
    );
    star(0, 24, 4, honey);
  }

  void ram() {
    final wool = Path()..addOval(const Rect.fromLTWH(-35, -34, 70, 73));
    grad(wool, [bright, bright, mix(gold, teal, .32)]);
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      final horn = Path()
        ..moveTo(13, -28)
        ..cubicTo(30, -53, 58, -35, 54, -9)
        ..cubicTo(52, 17, 22, 16, 26, -3)
        ..cubicTo(28, -12, 40, -12, 38, -3)
        ..cubicTo(47, -18, 35, -28, 24, -14)
        ..close();
      grad(horn, [bronze, gold, bright, honey, bronze]);
      path(horn, gold, 1.35);
      for (int i = 0; i < 5; i++) {
        at(
          35,
          -17,
          1,
          -.37 + i * .43,
          () => mark([0, -10, 0, -21], dim(bronze, .46), 1.25),
        );
      }
      path(
        Path()
          ..moveTo(19, 1)
          ..quadraticBezierTo(37, 24, 46, 10)
          ..quadraticBezierTo(29, 8, 20, -4),
        mix(bright, gold, .34),
      );
      c.restore();
    }
    final head = Path()
      ..moveTo(-21, -13)
      ..quadraticBezierTo(0, -30, 21, -13)
      ..cubicTo(26, 5, 15, 36, 8, 41)
      ..quadraticBezierTo(0, 48, -8, 41)
      ..cubicTo(-15, 36, -26, 5, -21, -13);
    grad(head, [bright, mix(bright, gold, .42), bright]);
    for (final d in [-1.0, 1.0]) {
      path(
        Path()
          ..moveTo(10 * d, 8)
          ..quadraticBezierTo(14 * d, 10, 17 * d, 6),
        pine,
        1.65,
      );
      mark([6 * d, 31, 0, 35, 0, 38], bronze, 1.3);
    }
    for (int i = 0; i < 4; i++) {
      dot(-17 + i * 11.5, -17 - (i % 2) * 3.0, 9, bright);
    }
    leaf(-31, 47, 35, -1.06, green);
    leaf(-19, 49, 33, -.67, mix(gold, green, .6));
  }

  void wheat() {
    mark([0, 0, 0, -94], gold, 1.3);
    for (int i = 0; i < 5; i++) {
      for (final d in [-1, 1]) {
        leaf(0, -27 - i * 12.0, 22, d * .68, mix(honey, bright, .28 + i * .13));
      }
    }
  }

  void mat() {
    at(0, -4, .92, -.24, () {
      for (int i = -4; i <= 4; i++) {
        mark([i * 7.0, -60, i * 7.0, 60], gold, 1.65);
      }
      final cloth = poly([-34, -53, 34, -53, 34, 53, -34, 53]);
      grad(cloth, [accent, pine, night]);
      path(cloth, gold, 1.7);
      path(poly([-27, -46, 27, -46, 27, 46, -27, 46]), gold, .9);
      for (int i = 0; i < 2; i++) {
        at(
          0,
          0,
          1,
          i * m.pi / 4,
          () => path(poly([-13, -13, 13, -13, 13, 13, -13, 13]), bright, 1),
        );
      }
      star(0, 0, 9, gold);
    });
  }

  void mountain() {
    halo(0, -16, 62, gold, .77);
    for (int i = 0; i < 3; i++) {
      final rise = [-6.0, -22.0, 10.0][i];
      final x = [-26.0, 9.0, 34.0][i];
      final p = Path()
        ..moveTo(-74, 42)
        ..quadraticBezierTo(x - 29, 24, x, rise)
        ..quadraticBezierTo(x + 9, rise - 3, 68, 39)
        ..quadraticBezierTo(16, 53, -74, 42);
      grad(p, [mix(gold, pine, .33 + i * .28), night]);
      path(p, dim(gold, .64), .9);
    }
    mark([6, -22, 7, -39, 11, -39, 12, -22], bright, 2);
    path(
      Path()
        ..moveTo(0, 41)
        ..cubicTo(38, 13, -33, 19, 8, -22),
      gold,
      1.1,
    );
    for (int i = 0; i < 20; i++) {
      dot(i * 5.0 - 45, 33 - (i * 7 % 13).toDouble(), .96, bright);
    }
  }

  void sea() {
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      for (int i = 0; i < 3; i++) {
        at(i * 7 + 4.0, 34 - i * 9.0, 1 - i * .11, 0, () {
          final p = Path()
            ..moveTo(-4, 5)
            ..cubicTo(60, -20, 6, -72, 55, -77)
            ..cubicTo(19, -49, 82, -38, 62, 5)
            ..close();
          grad(p, [bright, accent, night]);
          path(p, gold, 1.35);
        });
      }
      c.restore();
    }
  }

  void leaf(double x, double y, double len, double angle, Color color) {
    at(x, y, len / 40, angle, () {
      final blade = Path()
        ..moveTo(0, 0)
        ..cubicTo(-11, -7, -10, -26, 3, -40)
        ..cubicTo(2, -28, 14, -15, 0, 0);
      grad(blade, [mix(color, gold, .44), color, mix(color, pine, .32)]);
      path(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-3, -21, 3, -40)
          ..quadraticBezierTo(-13, -16, 0, 0),
        dim(bright, .26),
      );
      path(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-2, -18, 2, -34),
        dim(gold, .76),
        .88,
      );
    });
  }

  void flower(
    double x,
    double y,
    double radius,
    Color color,
    double a,
  ) {
    at(x, y, radius / 22, a, () {
      final edge = mix(honey, color, .41);
      for (int i = 0; i < 5; i++) {
        at(0, 0, 1, i * tau / 5 + .04 * m.sin(i), () {
          final q = Path()
            ..moveTo(-1, 0)
            ..cubicTo(-5, -2, -14, -14, -6, -20)
            ..quadraticBezierTo(-3, -23, 0, -20)
            ..cubicTo(6, -26, 16, -14, 1, 0)
            ..close();
          grad(
            q,
            [mix(bright, color, .75), color, edge],
            a: Alignment.topCenter,
            b: Alignment.bottomCenter,
          );
          path(q, dim(edge, .8), .6);
          path(
            Path()
              ..moveTo(0, -2)
              ..quadraticBezierTo(-3, -10, -1, -17),
            dim(bright, .56),
            .9,
          );
          path(
            Path()
              ..moveTo(0, -2)
              ..quadraticBezierTo(4, -8, 5, -14),
            dim(brush(color), .3),
            .55,
          );
        });
      }
      dot(0, 0, 4.8, bronze);
      for (int i = 0; i < 7; i++) {
        at(0, 0, 1, i * tau / 7, () {
          mark([0, 0, 0, -6], honey, .68);
          dot(0, -5.3, 1.28, gold);
        });
      }
      dot(0, 0, 2.7, gold);
    });
  }

  Color brush(Color a) => mix(a, night, .53);
  void spray(double len, Color color) {
    path(
      Path()
        ..moveTo(-19, 23)
        ..quadraticBezierTo(-12, 6, 5, 23 - len),
      dim(gold, .8),
      1.45,
    );
    for (int i = 0; i < 3; i++) {
      final x = -14 + i * 6.0, y = 16 - i * len / 4;
      leaf(x, y, len * .49, -.67, color);
      leaf(x, y, len * .53, 1.06, color);
      oval(x + 3, y - 2, 5, 8, i == 0 ? pine : green);
    }
  }

  void ribbon() {
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      at(0, -9, 1, .5 * drift, () {
        final tail = Path()
          ..moveTo(0, 0)
          ..cubicTo(8, 14, 14, 37, 59, 28)
          ..lineTo(44, 42)
          ..lineTo(52, 54)
          ..quadraticBezierTo(15, 52, 0, 0);
        grad(tail, [bronze, gold, honey, bright]);
        path(tail, gold, .9);
        final p = Path()
          ..moveTo(0, 0)
          ..cubicTo(65, -90, 79, 44, 0, 6)
          ..close();
        grad(p, [gold, bright, gold, honey, bronze]);
        path(p, bright, .9);
        grad(
          Path()
            ..moveTo(3, 3)
            ..cubicTo(58, -34, 63, 26, 3, 3),
          [bronze, honey, bright, bronze],
        );
      });
      c.restore();
    }
    pearl(0, -6, 11, shade: gold);
  }

  // The painted bands meet the existing hero at the top and return to
  // the page surface underneath the separate card action.
  void tide() {
    final join = flat || header ? pine : token.bandGradient.colors.last;
    final end = mix(pine, accent, .29);
    final outer = Path()..addRect(Rect.fromLTWH(0, 0, w, h - 2));
    grad(
      outer,
      [join, mix(join, end, .67), end],
      a: Alignment.topCenter,
      b: Alignment.bottomCenter,
    );
    if (!header && !flat && day.classic) {
      final pad = token.space.md;
      grad(
        Path()..addRect(Rect.fromLTWH(pad, 0, w - 2 * pad, 1)),
        [dim(gold, .68), dim(gold, 0)],
        a: Alignment.centerLeft,
        b: Alignment.centerRight,
      );
    }
    final size = artY != null
        ? m.min(w * .46, day.gentle ? 116.0 : 139.0)
        : m.min(w * .41, h * .97);
    final cx = artY != null ? w / 2 : w - size * .59;
    final cy =
        artY ??
        h *
            (header || flat
                ? .46
                : day.classic
                ? .48
                : .535);
    final keepsake = const [
      IslamicEventKind.friday,
      IslamicEventKind.mondayThursdayFasting,
      IslamicEventKind.eidAlAdha,
    ].contains(id);
    halo(cx, cy, size, accent, (.44 + u * .38) * light);
    final ink = mix(accent, gold, .6);
    void fold(
      double a,
      double b,
      double d,
      double e,
      Color col,
      Color high, {
      double lineWidth = .9,
    }) {
      final left = Path()
        ..moveTo(0, h - a)
        ..cubicTo(w * .41, h - b, w * .57, h + d, w, h - e);
      final all = Path.from(left)
        ..lineTo(w, h - 2)
        ..lineTo(0, h - 2)
        ..close();
      grad(
        all,
        [dim(col, .05), col, high],
        a: Alignment.centerLeft,
        b: Alignment.centerRight,
      );
      path(left, dim(gold, .59), lineWidth);
    }

    final lift = day.prayer
        ? 7
        : day.book
        ? -5
        : 1;
    fold(
      29 + lift * .5,
      6,
      23 + drift * 13,
      size * .66,
      dim(ink, .22),
      dim(gold, .5),
    );
    fold(18, 10, -1 + 18 * drift, size * .54, mix(accent, pine, .43), ink);
    at(
      cx,
      cy + drift * (keepsake ? 12 : 22),
      size / 176,
      (keepsake ? .035 : .09) * drift,
      () {
        halo(0, -9, 64, bright, .18 + .28 * u);
        switch (id) {
          case IslamicEventKind.friday:
            at(0, 2, 1.10, 0, () {
              oval(-4, 43, 50, 3.8, dim(night, .28));
              perfume();
            });
          case IslamicEventKind.eidAlFitr:
            ribbon();
          case IslamicEventKind.eidAlAdha:
            at(0, 1, 1.12, 0, ram);
          case IslamicEventKind.ramadan:
            lamp();
          case IslamicEventKind.lastTenRamadan:
            mat();
          case IslamicEventKind.dayOfArafah:
            at(0, 7, 1.2, 0, mountain);
          case IslamicEventKind.ashura:
            at(0, 0, .85, 0, sea);
          case IslamicEventKind.daysOfTashreeq:
            dish();
          case IslamicEventKind.firstTenDhulHijjah:
            at(-6, 42, 1.12, .35, wheat);
          case IslamicEventKind.whiteDaysFasting:
          case IslamicEventKind.whiteDaysMondayThursdayFasting:
            for (int i = -1; i <= 1; i++) {
              pearl(i * 36.0, -2 - i * 11 + drift * 13 * i, 18 - i.abs() * 5.5);
            }
            if (id == IslamicEventKind.whiteDaysMondayThursdayFasting) {
              leaf(0, 30, 55, 1.29, mix(gold, teal, .33));
            }
          case IslamicEventKind.mondayThursdayFasting when day.thursday:
            at(-4, 0, 1.09, 0, thursday);
          case IslamicEventKind.mondayThursdayFasting:
            at(0, 0, 1.13, 0, () {
              oval(0, 37, 51, 4.3, dim(night, .29));
              glass();
              date(-22, 33, -.32);
              star(22, -45, 2.0 + pulse * 3, bright);
            });
          default:
            at(0, 16, 1.47, .46, () => spray(67, gold));
        }
        if (!day.gentle) {
          star(-59, -18, 2.6 + pulse * 3, gold);
          star(27, id == IslamicEventKind.eidAlAdha ? -56 : -45, 3 + pulse * 3, bright);
          dot(-45, -38, 1.2, dim(bright, .55));
          dot(52, -35, 1.1, dim(bright, .48));
        }
      },
    );
    fold(
      22,
      -5,
      13 + drift * 22,
      size * (keepsake ? .305 : .33),
      teal,
      mix(teal, accent, .62),
    );
    fold(
      12,
      17 + lift * .5,
      20 + drift * 14,
      size * .25,
      mix(gold, accent, .46),
      bright,
      lineWidth: 1.6,
    );
    final edge = Path()
      ..moveTo(0, h - 10)
      ..cubicTo(w * .36, h - 18 - lift, w * .54, h + 18, w, h - size * .19);
    path(
      Path.from(edge)
        ..lineTo(w, h + 1)
        ..lineTo(0, h + 1)
        ..close(),
      paper,
    );
    path(edge, dim(gold, .86), .9);
  }

  void thursday() {
    // A handled glass ewer, a shorter tumbler, and two dates at the front.
    // Its silhouette should be legible even without the tint of the glass.
    oval(0, 38, 69, 5.2, dim(night, .35));
    at(13, -5, 1, 0, () {
      final handle = Path()
        ..moveTo(17, -22)
        ..cubicTo(57, -41, 55, 8, 29, 15)
        ..lineTo(28, 8)
        ..cubicTo(47, 1, 49, -29, 18, -16)
        ..close();
      metal(handle);
      path(handle, bright, .9);
      final jug = Path()
        ..moveTo(-30, -43)
        ..quadraticBezierTo(-20, -41, 17, -43)
        ..cubicTo(11, -8, 37, -11, 31, 23)
        ..quadraticBezierTo(28, 44, 0, 42)
        ..quadraticBezierTo(-30, 44, -32, 23)
        ..cubicTo(-37, -4, -5, -10, -14, -32)
        ..quadraticBezierTo(-17, -39, -30, -43)
        ..close();
      grad(
        jug,
        [dim(bright, .81), dim(bright, .09), dim(pine, .24), dim(gold, .7)],
        a: Alignment.centerLeft,
        b: Alignment.centerRight,
      );
      path(jug, dim(bright, .9), 1.45);
      c.save();
      c.clipPath(jug);
      final water = Path()
        ..moveTo(-32, 0)
        ..quadraticBezierTo(0, -8 * pulse, 32, 0)
        ..lineTo(32, 42)
        ..lineTo(-32, 42)
        ..close();
      grad(water, [
        dim(mix(bright, accent, .35), .9),
        dim(teal, .57),
        dim(gold, .82),
      ]);
      oval(0, -1, 26, 5, dim(bright, .59));
      for (int i = -2; i <= 2; i++) {
        path(
          Path()
            ..moveTo(5.4 * i, -18)
            ..quadraticBezierTo(17.8 * i, 19, 6.6 * i, 40),
          dim(bright, .29),
          1.25,
        );
      }
      path(
        Path()
          ..moveTo(-13, -6)
          ..quadraticBezierTo(-30, 9, -24, 22),
        dim(bright, .86),
        2.35,
      );
      mark([13, -33, 14, -25], bright, 1.8);
      c.restore();
      final lip = Path()
        ..moveTo(-30, -43)
        ..quadraticBezierTo(-2, -50, 17, -43)
        ..quadraticBezierTo(-4, -37, -30, -43);
      grad(lip, [night, teal, dim(bright, .85)]);
      path(lip, gold, 1.65);
      mark([-28, -43, -10, -44], bright, 1.16);
      oval(1, -25, 14, 3.2, gold, 1.7);
      oval(1, 40, 18, 2.5, dim(gold, .88), 1.3);
      star(-13, -42, 2.8 + 3 * pulse, bright);
    });
    at(-34, 11, .70, 0, glass);
    date(-11, 34, -.43);
    date(19, 36, .22);
  }
}
