part of 'illustration.dart';

extension _Courtyard on _Studio {
  void _palm(double x, double y, double scale, double lean, Color color) {
    at(
      x,
      y,
      () {
        draw(
          _start(-10, 171)
            ..quadraticBezierTo(9, 82, -4, 0)
            ..lineTo(4, 0)
            ..quadraticBezierTo(16, 80, 8, 171)
            ..close(),
          color,
        );
        for (var i = 0; i < 18; i++) {
          line(
            7 - i * .7,
            15 + i * 8.0,
            14 - i * .7,
            20 + i * 8.0,
            _tint(_gold, .25),
            1.1,
          );
        }
        final random = math.Random(8840);
        for (var i = 0; i < 6; i++) {
          for (final side in [-1.0, 1.0]) {
            at(
              0,
              0,
              () {
                final frond = _start(-1, 2)
                  ..quadraticBezierTo(48, -36, 95, 25)
                  ..quadraticBezierTo(48, -30, 1, 5);
                for (var j = 1; j < 27; j += 2) {
                  final t = j / 27;
                  final px = 92 * t, py = 84 * t * t - 60 * t;
                  final length =
                      math.pow(math.sin(t * math.pi), .56) *
                      (18 + 8 * random.nextDouble());
                  final dx = length * (.22 + t * .68);
                  frond
                    ..moveTo(px, py)
                    ..relativeQuadraticBezierTo(
                      dx * .44,
                      length * .48,
                      dx * .4,
                      length + 2,
                    )
                    ..relativeQuadraticBezierTo(
                      -dx * .1,
                      -length * .6,
                      -dx * .4 - 5,
                      -length,
                    )
                    ..moveTo(px, py)
                    ..relativeLineTo(length * .84, -length * (.99 - t))
                    ..lineTo(px + 3, py + 2);
                }
                draw(frond, color);
              },
              sx: side,
              angle: side * (i * 20 - 38 + random.nextDouble() * 12),
              scale: 1 - i * .056,
              sy: .85 + random.nextDouble() * .25,
            );
          }
        }
      },
      scale: scale,
      angle: lean,
    );
  }

  void _minaret(double x, double y, double size, Color stone) {
    at(x, y, () {
      draw(
        _start(-13, 0)
          ..lineTo(-10, -124)
          ..lineTo(10, -124)
          ..lineTo(13, 0),
        stone,
      );
      box(-7, -176, 14, 58, stone);
      box(-5, -205, 10, 33, stone);
      draw(
        _start(-13, 0)
          ..lineTo(-10, -124)
          ..lineTo(-5, -124)
          ..lineTo(-5, 0),
        _tint(_gold, .41),
      );
      box(-6, -175, 2.4, 51, _tint(_gold, .44));
      box(4, -123, 6, 123, _tint(_indigo, .32));
      for (var i = 0; i < 2; i++) {
        at(0, -125.0 - i * 50, () {
          draw(
            _start(-10, 14)
              ..quadraticBezierTo(-10, 9, -16, 4)
              ..lineTo(-17, -1)
              ..lineTo(17, -1)
              ..lineTo(16, 4)
              ..quadraticBezierTo(10, 9, 10, 14),
            stone,
          );
          for (final dy in [0.0, 5.0, 17.0, 20.0]) {
            final half = dy > 5 ? 10.0 : 17 - dy * .6;
            line(-half, dy, half, dy, _tint(_cream, .68), 1.22);
          }
          for (var j = 0; j < 9; j++) {
            box(-14 + j * 3.4, -8, 1.45, 7, stone);
          }
          box(-16, -9, 32, 2, stone);
          box(-9, -17, 18, 4, stone);
        }, scale: 1 - i * .24);
      }
      draw(
        _start(-7, -205)
          ..quadraticBezierTo(-7, -211, 0, -217)
          ..quadraticBezierTo(7, -211, 7, -205),
        stone,
      );
      line(0, -214, 0, -230, stone, 1.5);
      dot(0, -220, 2.3, stone);
      for (var i = 0; i < 3; i++) {
        box(-7 + 5.0 * i, -100, 3.4, 12, _tint(_cream, .84 - i * .18), 2);
        box(-4 + 3.0 * i, -159, 1.5, 8, _gold, 1);
        for (var j = 0; j < 5; j++) {
          jewel(-8 + 4.0 * j, -69 + 5.0 * i, 1.5, 2, _tint(_gold, .52));
        }
      }
      for (var i = 0; i < 4; i++) {
        line(-11, -83 + i * 1.9, 11, -83 + i * 1.9, _tint(_gold, .54), .9);
      }
      draw(
        _start(-14, -22)
          ..lineTo(14, -22)
          ..lineTo(17, 0)
          ..lineTo(-17, 0),
        stone,
      );
      line(-14, -22, 14, -22, _gold, 1.1);
    }, scale: size);
  }

  void _dome(double x, double y, double size, Color stone) {
    at(x, y, () {
      draw(
        _start(-48, 0)
          ..lineTo(-48, -24)
          ..lineTo(-42, -24)
          ..lineTo(-42, -36)
          ..cubicTo(-43, -61, -17, -66, 0, -84)
          ..cubicTo(17, -66, 43, -61, 42, -36)
          ..lineTo(42, -24)
          ..lineTo(48, -24)
          ..lineTo(48, 0),
        stone,
      );
      line(0, -82, 0, -101, stone, 1.8);
      dot(0, -90, 2.5, stone);
      dot(0, -96, 1.5, stone);
      draw(
        _start(-42, -36)
          ..quadraticBezierTo(-43, -59, 0, -84)
          ..quadraticBezierTo(-28, -62, -26, -36),
        _tint(_gold, .28),
      );
      for (var i = -7; i <= 7; i++) {
        draw(
          _start(0, -84)..quadraticBezierTo(i * 6.0, -56, i * 5.75, -36),
          _tint(_gold, .45),
          1.05,
        );
      }
      line(-43, -36, 43, -36, _gold, 1.35);
      line(-42, -32, 42, -32, _brass, 1.3);
      line(-48, -24, 48, -24, _gold, 1.3);
      for (var i = 0; i < 11; i++) {
        final x = i * 8.0 - 42;
        draw(
          _start(x, -6)
            ..relativeLineTo(0, -9)
            ..relativeQuadraticBezierTo(2, -8, 4, 0)
            ..relativeLineTo(0, 9),
          _tint(_cream, .94 - i * .04),
        );
      }
    }, scale: size);
  }

  void _sun(double x, double y, double radius, double night) {
    at(x, y, () {
      glow(0, 0, 101, 99, _cream, .79 - .52 * night);
      final orb = Path()..addOval(const Rect.fromLTWH(-32, -32, 64, 64));
      if (night > .001) {
        final eclipse = Path()
          ..addOval(
            Rect.fromCircle(center: Offset(69 - night * 56, -13), radius: 32),
          );
        draw(Path.combine(PathOperation.difference, orb, eclipse), _paper);
      } else {
        draw(orb, _paper);
      }
      dot(0, 0, 36, _tint(_cream, .7 - .55 * night), .76);
      radial(
        48,
        () => line(0, -39, 0, -43, _tint(_cream, .6 - .46 * night), .72),
      );
    }, scale: radius / 32);
  }

  void _clouds(double night, double width) {
    final rand = math.Random(999);
    for (var i = 0; i < 16; i++) {
      at(
        rand.nextDouble() * width - width / 2 + 195 + 8 * (1 - rise),
        26 + rand.nextDouble() * 76,
        () {
          draw(
            _start(-120, 3)
              ..quadraticBezierTo(-91, -1, -76, 0)
              ..quadraticBezierTo(-68, -8, -52, -4)
              ..quadraticBezierTo(-28, -15, -8, -4)
              ..quadraticBezierTo(1, -5, 16, -1)
              ..lineTo(104, 3),
            _tint(_paper, .41 - .32 * night),
          );
          line(-97, 8, 23, 8, _tint(_gold, .55), 1.4);
        },
        sx: rand.nextDouble() * .54 + .26,
        sy: rand.nextDouble() * .49 + .21,
      );
    }
  }

  void _skyline(double width, Color hill, Color stone) {
    final rand = math.Random(27);
    for (var x = 187 - width / 2; x < 200 + width / 2; x += 14) {
      final h = 7 + rand.nextDouble() * 21;
      box(x, 168 - h, 15, h, hill);
      box(x + 3, 162 - h, 7, 9, hill);
      for (var i = 0; i < 2; i++) {
        box(x + 3 + i * 5, 170 - h, 1.9, 4, _tint(_cream, .66));
      }
    }
    _dome(66, 164, .58, hill);
    _minaret(82, 168, .42, hill);
    _dome(311, 166, .62, hill);
    _minaret(341, 168, .53, hill);
    _minaret(149, 168, .53, stone);
    _minaret(278, 167, .54, stone);
    _dome(254, 166, .45, stone);
    _dome(151, 166, .52, stone);
    _dome(198, 161, .99, stone);
    _dome(112, 168, .44, dark);
    _dome(298, 168, .39, dark);
    _minaret(246, 167, .696, dark);
    box(112, 147, 172, 22, dark);
    for (var i = 0; i < 15; i++) {
      final x = 118.0 + 11 * i;
      draw(
        _start(x, 165)
          ..relativeLineTo(0, -8)
          ..relativeQuadraticBezierTo(3.5, -11, 7, 0)
          ..relativeLineTo(0, 8),
        _tint(_gold, .69 + .31 * rand.nextDouble()),
      );
      jewel(x + 3, 146, 3, 5, dark);
    }
    line(110, 148, 286, 148, _brass, 1.4);
    line(116, 144, 279, 144, _gold, .8);
    box(195 - width / 2, 166, width, 3, dark);
  }

  void courtyard(double width) {
    final night = travel;
    final air = _mix(
      _mix(base, const Color(0xffffc18f), .89),
      _mix(ink, _lapis, .46),
      night,
    );
    final sun = _mix(
      const Color(0xffffdb97),
      _mix(base, const Color(0xffc0819e), .52),
      night,
    );
    final hill = _mix(base, sun, .49);
    final stone = _mix(base, sun, .2);
    at(-195, -114, () {
      final left = 195 - width / 2;
      wash(Rect.fromLTWH(left, 0, width, 168), [dark, air, sun], [0, .42, 1]);
      _sun(
        108 + night * 75,
        100 - 61 * night + 23 * (1 - rise),
        32 - 12 * night,
        night,
      );
      _clouds(night, width);
      draw(
        _start(left, 83)
          ..lineTo(23, 113)
          ..lineTo(42, 101)
          ..lineTo(90, 133)
          ..lineTo(111, 120)
          ..lineTo(147, 143)
          ..lineTo(175, 129)
          ..lineTo(228, 156)
          ..lineTo(292, 129)
          ..lineTo(312, 137)
          ..lineTo(354, 95)
          ..lineTo(364, 104)
          ..lineTo(195 + width / 2, 75)
          ..lineTo(195 + width / 2, 168)
          ..lineTo(left, 168),
        _mix(hill, sun, .47),
      );
      _skyline(width, hill, stone);
      wash(Rect.fromLTWH(left, 168, width, 60), [hill, stone, dark]);
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(left, 168, width, 60));
      at(0, 336, () => _skyline(width, hill, stone), sy: -1);
      wash(
        Rect.fromLTWH(left, 168, width, 60),
        [_tint(hill, .53), dark],
        [0, .89],
      );
      canvas.restore();
      line(left, 168, 195 + width / 2, 168, _tint(_cream, .78), 1);
      final rand = math.Random(60);
      for (var i = 0; i < 138; i++) {
        final p = rand.nextDouble();
        final x = left + width * rand.nextDouble();
        final y = 170 + 46 * p;
        line(
          x,
          y,
          x + rand.nextDouble() * 17 + 2,
          y,
          _tint(_cream, (1 - p) * (.15 + rand.nextDouble() * .55)),
          .7,
        );
      }
      _palm(55, 131, .38, 5, stone);
      _palm(331, 131, .33, -3, stone);
      _palm(3, 74, .86, -6, dark);
      _palm(385, 56, .94, -1, dark);
      _palm(356, 129, .59, 5, dark);
      for (final flip in [1.0, -1.0]) {
        at(flip < 0 ? 390 : 0, 0, () {
          draw(
            _start(left, 166)
              ..lineTo(0, 166)
              ..quadraticBezierTo(22, 168, 76, 182)
              ..lineTo(38, 187)
              ..lineTo(82, 215)
              ..lineTo(0, 227)
              ..lineTo(left, 228),
            dark,
          );
          for (var i = 0; i < 23; i++) {
            final x = rand.nextDouble() * 57;
            at(x, 172 + x * .47, () {
              draw(
                _start(0, 10)
                  ..quadraticBezierTo(-5, -16, -1, -6 - rand.nextDouble() * 30)
                  ..quadraticBezierTo(4, -4, 0, 10),
                dark,
              );
            }, angle: rand.nextDouble() * 85 - 40);
          }
        }, sx: flip);
      }
      wash(Rect.fromLTWH(left, 203, width, 25), [_tint(dark, 0), dark]);
      wash(Rect.fromLTWH(left, 0, width, 32), [dark, _tint(dark, 0)]);
    });
  }

  void reflections() {
    for (var i = 0; i < 5; i++) {
      final x = 93 + i * 51.0, y = 193 + 8 * math.cos((i - 2) * .94);
      final t = _phase(time, .16 + i * .11, .64 + i * .08);
      final wave = sway(7, -i * .18);
      final drift = 1.6 * sway(4, i * .18);
      final level = y + .84 * wave;
      glow(x + drift, level, 29, 21, _cream, (.72 + .11 * wave) * t);
      oval(
        x + drift,
        level,
        13 + 6 * t + 3 * pulse + 2.6 * wave,
        4 + .44 * wave,
        _tint(_cream, .67 * t),
        .75,
      );
      oval(x + drift, level, (9 + 1.9 * wave) * t, 1.89 * t, _cream);
      line(x - 4 - drift, y + 5, x + 2 - drift, y + 5, _tint(_gold, t), 1.4);
    }
  }
}
