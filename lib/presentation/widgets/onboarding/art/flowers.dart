part of 'illustration.dart';

final _welcomeArch = _start(-73, -9)
  ..cubicTo(-66, -61, -24, -47, 0, -75)
  ..cubicTo(24, -47, 66, -61, 73, -9);
final _archMetric = _welcomeArch.computeMetrics().first;

extension _Flowers on _Studio {
  void leaf(
    double x,
    double y,
    double angle,
    double size,
    Color pigment, {
    bool reverse = false,
  }) {
    at(
      x,
      y,
      () =>
          _stamp(('leaf', pigment), const Rect.fromLTRB(-24, -86, 22, 4), (s) {
            final shape = _start(0, 0)
              ..quadraticBezierTo(-20, -24, -8, -55)
              ..quadraticBezierTo(-3, -69, -8, -82)
              ..quadraticBezierTo(18, -49, 6, -23)
              ..close();
            s.draw(shape, pigment);
            s.draw(shape, _brass, 1.1);
            s.draw(
              _start(-8, -79)
                ..quadraticBezierTo(1, -52, -4, -32)
                ..lineTo(0, -2)
                ..quadraticBezierTo(-21, -31, -8, -57),
              _tint(_indigo, .28),
            );
            s.draw(
              _start(0, 0)
                ..quadraticBezierTo(-6, -19, -3, -41)
                ..quadraticBezierTo(1, -65, -8, -82),
              _brass,
              1.25,
            );
            for (var i = 0; i < 7; i++) {
              final y = -14.0 - i * 6;
              s.line(-3, y, i > 4 ? 3 : 5, y - 8, _tint(_cream, .72), .82);
            }
          }),
      scale: size,
      angle: angle,
      sx: reverse ? -1 : 1,
    );
  }

  void bloom(
    double x,
    double y,
    double size,
    Color pigment, {
    int count = 8,
    Color heart = _brass,
    double delay = 0,
    double warmth = 0,
  }) {
    final t = _open(_phase(time, delay, .96));
    if (t == 0) return;
    at(
      x,
      y,
      () {
        glow(0, 0, 53, 53, _gold, warmth * .6);
        _stamp(
          ('bloom', pigment, count, heart),
          const Rect.fromLTRB(-34, -34, 34, 34),
          (s) => s._petals(pigment, count, heart),
          full: 1 / t,
        );
        glint(0, 0, warmth);
      },
      angle: (1 - t) * -35 + light * 5,
      scale: size * t * (1 + warmth * .08),
    );
  }

  void _petals(Color pigment, int count, Color heart) {
    final petal = _start(0, 0)
      ..cubicTo(-7, -5, -14, -20, -8, -27)
      ..quadraticBezierTo(-4, -31, 0, -28)
      ..quadraticBezierTo(4, -31, 8, -27)
      ..cubicTo(14, -20, 7, -5, 0, 0);
    final vein = _start(0, -6)
      ..lineTo(0, -23)
      ..moveTo(-2, -9)
      ..lineTo(-4, -18)
      ..moveTo(2, -9)
      ..lineTo(4, -18);
    final scallop = _start(-4, -5)
      ..quadraticBezierTo(-7, -13, 0, -17)
      ..quadraticBezierTo(7, -13, 4, -5)
      ..close();
    radial(count, () {
      draw(petal, pigment);
      draw(petal, _gold, 1.15);
      draw(
        _start(0, -6)
          ..quadraticBezierTo(-10, -19, -4, -25)
          ..lineTo(0, -21)
          ..lineTo(4, -25)
          ..quadraticBezierTo(10, -19, 0, -6),
        _tint(_paper, .3),
      );
      draw(vein, _cream, .86);
    });
    radial(count, () {
      draw(scallop, heart);
      draw(scallop, _cream, .92);
    });
    dot(0, 0, 10, _indigo);
    dot(0, 0, 10, _gold, 1.45);
    dot(0, 0, 3.9, _gold);
    radial(10, () => dot(0, 7, 1.12, _cream));
  }

  void tulip(double x, double y, double angle, double size, Color tone) {
    at(
      x,
      y,
      () => _stamp(
        ('tulip', tone),
        const Rect.fromLTRB(-42, -86, 42, 12),
        (s) => s._tulip(tone),
      ),
      scale: size,
      angle: angle + light * 3,
    );
  }

  void _tulip(Color tone) {
    final body = _start(0, 0)
      ..quadraticBezierTo(-38, -11, -8, -56)
      ..lineTo(1, -81)
      ..quadraticBezierTo(4, -55, 14, -44)
      ..quadraticBezierTo(33, -9, 0, 0);
    draw(body, _coral);
    draw(body, _brass, 1.2);
    draw(
      _start(-1, -3)
        ..quadraticBezierTo(-14, -27, 0, -65)
        ..quadraticBezierTo(10, -22, -1, -3),
      tone,
    );
    sides(() {
      final part = _start(0, -1)
        ..quadraticBezierTo(-17, -44, -35, -67)
        ..quadraticBezierTo(-20, -46, -25, -29)
        ..quadraticBezierTo(-27, -6, 0, -1);
      draw(part, tone);
      draw(part, _brass, 1.6);
      draw(
        _start(-2, -4)
          ..quadraticBezierTo(-20, -18, -25, -42)
          ..moveTo(-10, -6)
          ..quadraticBezierTo(-24, -17, -23, -33),
        _gold,
        1.15,
      );
      draw(
        _start(0, 0)
          ..quadraticBezierTo(-18, 0, -26, -16)
          ..quadraticBezierTo(-7, -14, 0, 0),
        _jade,
      );
    });
    jewel(0, -3, 5, 11, _jade);
  }

  void fern(double x, double y, double angle, double size, Color tone) {
    at(
      x,
      y,
      () => _stamp(
        ('fern', tone),
        const Rect.fromLTRB(-46, -116, 46, 6),
        (s) => s._fern(tone),
      ),
      scale: size,
      angle: angle,
    );
  }

  void _fern(Color tone) {
    draw(_start(0, 0)..quadraticBezierTo(-24, -65, 0, -110), _brass, 1.9);
    final bud = _start(0, 0)
      ..quadraticBezierTo(-6, -15, 4, -26)
      ..quadraticBezierTo(13, -8, 0, 0);
    for (var i = 1; i < 9; i++) {
      final t = i / 10;
      at(
        -48 * t * (1 - t),
        -106 * t,
        () => sides(() {
          at(0, 0, () {
            draw(bud, tone);
            draw(bud, _brass, .9);
            line(0, 1, 4, -22, _gold, .93);
          }, angle: 30 + t * 38);
        }),
        scale: 1 - t * .55,
      );
    }
    dot(0, -110, 3, _brass);
  }

  void frontispiece() {
    glow(0, -2, 178, 115, _brass, .24);
    dust(count: 28);
    at(0, 0, () {
      for (final flip in [-1.0, 1.0]) {
        at(0, 0, () {
          final fold = _start(92, -99)
            ..cubicTo(157, -57, 91, 52, 177, 103)
            ..cubicTo(146, 58, 224, -35, 147, -78)
            ..quadraticBezierTo(110, -78, 92, -99);
          draw(fold, _mix(enamel, _indigo, .57));
          draw(fold, _tint(_brass, .72), 1);
          final cord = _start(80, -98)..cubicTo(145, -60, 79, 63, 167, 106);
          draw(cord, _tint(_gold, .64), .94);
          dot(80, -98, 2.2, _gold);
          dot(167, 106, 2.2, _gold);
          final arc = _welcomeArch;
          draw(arc, _tint(_gold, .88), 1.1);
          at(0, -6, () => draw(arc, _tint(_gold, .5), .81));
          jewel(0, -78, 4, 8, _gold);
          dot(0, -91, 2, _gold);
          sides(() {
            for (var i = 0; i < 5; i++) {
              dot(15.0 + i * 6, -75.0 + i * 3.1, 1, _brass);
            }
          });
        }, angle: flip < 0 ? 180 : 0);
      }
      glint(0, -75, light);
      for (final direction in [-1, 1]) {
        at(
          0,
          0,
          () {
            final vine = _start(194, 106)
              ..cubicTo(173, 61, 95, 44, 123, -22)
              ..cubicTo(153, -95, 94, -106, 73, -79)
              ..quadraticBezierTo(63, -56, 85, -59)
              ..quadraticBezierTo(99, -67, 88, -73);
            draw(vine, _gold, 1.4);
            draw(
              _start(142, 37)
                ..cubicTo(81, 27, 90, 86, 58, 74)
                ..cubicTo(37, 65, 59, 48, 66, 59),
              _gold,
              1.1,
            );
            draw(
              _start(147, 62)
                ..cubicTo(195, 63, 175, 5, 157, -8)
                ..quadraticBezierTo(123, -42, 165, -55),
              _brass,
              1.4,
            );
            dot(88, -73, 3.4, _gold);
            dot(66, 59, 3.6, _brass);
            fern(121, 28, -22, .64, _sage);
            leaf(150, 46, -17, 1.27, _jade);
            leaf(126, 56, -54, .67, _sage, reverse: true);
            leaf(157, 54, 42, .96, _vermilion);
            leaf(140, 5, 37, 1.03, _lapis);
            fern(153, 36, 33, .91, _brass);
            tulip(125, -16, -24, .78, direction == 1 ? _vermilion : _lapis);
            tulip(156, 32, 35, .67, direction == 1 ? _lapis : _vermilion);
            leaf(150, 59, -65, .73, _jade);
            leaf(103, 64, -125, .6, _sage);
            leaf(173, 87, -70, .78, _lapis);
            bloom(
              151,
              -76,
              .61,
              _cream,
              count: 6,
              delay: .1,
              heart: _vermilion,
            );
            bloom(185, -41, .63, _vermilion, count: 7, delay: .23);
            bloom(
              95,
              54,
              .7,
              direction == 1 ? _vermilion : _lapis,
              count: 7,
              delay: .32,
            );
            bloom(162, 63, .81, _coral, count: 7, delay: .41, heart: _jade);
            bloom(60, 75, .34, _cream, count: 6, delay: .51);
          },
          sx: direction.toDouble(),
          sy: direction == 1 ? 1 : -1,
        );
      }
    }, sx: rtl ? -1 : 1);
  }

  void welcomeRoses() {
    for (final direction in [-1, 1]) {
      at(
        0,
        0,
        () {
          final breeze = sway(4, direction * .14);
          bloom(
            132 + 1.7 * breeze,
            13 + sway(5, direction * .23),
            1.26 + .024 * breeze,
            direction == 1 ? _lapis : _vermilion,
            count: 9,
            heart: _indigo,
            delay: direction == 1 ? .23 : .14,
            warmth: pulse + .065 * (1 + breeze),
          );
        },
        sx: (rtl ? -direction : direction).toDouble(),
        sy: direction.toDouble(),
      );
    }
  }

  void garden() {
    glow(0, 14, 188, 103, _gold, .18);
    dust(seed: 87);
    at(0, 0, () {
      sides(() {
        draw(
          _start(0, 86)
            ..cubicTo(65, 95, 78, 45, 121, 32)
            ..cubicTo(162, 25, 177, -23, 145, -30)
            ..cubicTo(125, -30, 133, -7, 144, -13),
          _gold,
          1.6,
        );
        draw(_start(0, 80)..cubicTo(24, 30, 128, 64, 114, -44), _gold, 2);
        draw(
          _start(0, 65)
            ..cubicTo(75, 19, 19, -56, 74, -73)
            ..cubicTo(117, -81, 105, -45, 85, -48),
          _brass,
          1.3,
        );
        leaf(8, 77, 30, 1.3, _sage);
        leaf(48, 56, 10, .98, _lapis, reverse: true);
        leaf(54, 64, 63, .87, _jade);
        leaf(111, 42, 26, 1.1, _sage);
        fern(60, 55, 19, .85, _sage);
        tulip(68, 3, -8, .71, _vermilion);
        tulip(142, 26, 51, .62, _lapis);
        fern(109, 54, 79, .69, _brass);
        bloom(57, 57, .54, _coral, count: 6, delay: .21);
        bloom(147, 29, .48, _cream, count: 6, delay: .23);
        bloom(34, -7, .47, _jade, count: 6, delay: .3);
        jewel(86, -48, 3, 5, _gold);
      });
      line(0, 85, 0, -66, _gold, 2);
      bloom(0, 58, .92, _lapis, count: 9, heart: _indigo, delay: .43);
      jewel(0, 89, 4, 10, _brass);
    }, sx: rtl ? -1 : 1);
  }

  void reminderFlowers() {
    at(0, 0, () {
      final (a, b, c) = art.reminders;
      final (oldA, oldB, oldC) = previous.reminders;
      final values = [a, b, c];
      final old = [oldA, oldB, oldC];
      for (var i = 0; i < 3; i++) {
        final level = old[i] == values[i]
            ? (values[i] ? 1.0 : 0.0)
            : values[i]
            ? _open(answer)
            : 1 - _open(answer);
        final x = (i - 1) * 106.0;
        final y = i == 1 ? -49.0 : -23.0;
        final pigment = [_lapis, _vermilion, _jade][i];
        final breeze = sway(4, i * -.16);
        at(x + 2.05 * breeze, y + .9 * sway(5, i * -.22), () {
          orbit(0, 0, 46, 46, count: 48, opacity: .38 + .57 * level);
          bloom(
            0,
            0,
            1.05 + .32 * level + .019 * breeze,
            _mix(pigment, _coral, .45 * level),
            heart: _mix(_indigo, _gold, level),
            delay: .12 + i * .14,
            warmth: level,
          );
        });
      }
    }, sx: rtl ? -1 : 1);
  }

  void sprig({double size = 1}) {
    at(0, 0, () {
      draw(
        _start(1, 0)
          ..cubicTo(72, 0, 50, -88, 88, -89)
          ..cubicTo(126, -91, 113, -56, 102, -68),
        _brass,
        1.4,
      );
      dot(102, -68, 2, _gold);
      fern(35, -12, 8, .74, _sage);
      leaf(26, -8, 49, .82, _jade);
      leaf(55, -21, 67, .74, _lapis);
      tulip(56, -45, 18, .62, _vermilion);
      leaf(78, -19, 46, .62, _sage, reverse: true);
      bloom(50, -22, .78, _lapis, count: 9, heart: _indigo, delay: .12);
      bloom(85, -39, .51, _vermilion, count: 7, delay: .3);
      bloom(15, -7, .44, _cream, count: 6, delay: .38);
    }, scale: size);
  }
}

class OnboardingFlower extends CustomPainter {
  const OnboardingFlower(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final studio = _Studio(
      canvas,
      _indigo,
      color,
      1,
      1,
      0,
      const OnboardingArt(),
      const OnboardingArt(),
      false,
    );
    studio.at(size.width / 2, size.height / 2, () {
      studio.bloom(0, 0, 1, _vermilion, heart: color);
    }, scale: size.shortestSide / 62);
  }

  @override
  bool shouldRepaint(OnboardingFlower old) => color != old.color;
}
