part of 'illustration.dart';

double _lampLevel(PrayerAlertStyle style) => switch (style) {
  PrayerAlertStyle.off => .08,
  PrayerAlertStyle.silent => .36,
  PrayerAlertStyle.short => .63,
  PrayerAlertStyle.focus => .77,
  PrayerAlertStyle.full || PrayerAlertStyle.alarm => 1.0,
};

// The three pivots sit just below the rosettes on the brass rail.
final _lampRail = _start(-166, -43)
  ..cubicTo(-166, -77, -142, -94, -108, -94)
  ..cubicTo(-68, -94, -31, -83, 0, -102)
  ..cubicTo(31, -83, 68, -94, 108, -94)
  ..cubicTo(142, -94, 166, -77, 166, -43);
const _centerHook = Offset(0, -91);
const _leftHook = Offset(-108, -83);
const _rightHook = Offset(108, -83);

extension _Instruments on _Studio {
  void _pin(double x, double y, double size, Color color) {
    at(x, y, () {
      final pin = _start(0, 30)
        ..cubicTo(-3, 23, -20, 7, -20, -7)
        ..cubicTo(-20, -33, 20, -33, 20, -7)
        ..cubicTo(20, 7, 3, 23, 0, 30);
      draw(pin, color);
      draw(pin, _cream, 1.35);
      dot(0, -7, 10, ink);
      dot(0, -7, 9, _gold, 1.2);
      dot(0, -7, 4, _cream);
    }, scale: size);
  }

  void keys() {
    dust(count: 23);
    glow(0, -5, 156, 112, _gold, .19);
    orbit(0, 0, 128, 95);
    sides(() {
      at(76, 61, () => sprig(size: .76), angle: -14);
      draw(
        _start(0, -78)
          ..cubicTo(37, -115, 120, -82, 138, -19)
          ..quadraticBezierTo(151, 22, 172, 4)
          ..quadraticBezierTo(187, -7, 166, -20),
        _tint(_gold, .69),
        1.1,
      );
      dot(166, -20, 2.6, _gold);
    });
    for (final location in [true, false]) {
      final lit = location ? art.located : art.notifications;
      final sign = location == rtl ? -1.0 : 1.0;
      at(
        0,
        8,
        () {
          gild(
            _start(-5, -51)
              ..lineTo(5, -51)
              ..lineTo(5, 78)
              ..lineTo(-5, 78)
              ..close(),
            horizontal: true,
          );
          line(-3, -42, -3, 74, _cream, 1.2);
          line(2, -44, 2, 72, _ochre, .9);
          gild(
            _start(4, 51)
              ..lineTo(25, 51)
              ..lineTo(25, 61)
              ..lineTo(18, 61)
              ..lineTo(18, 66)
              ..lineTo(25, 66)
              ..lineTo(25, 76)
              ..lineTo(4, 76)
              ..close(),
          );
          box(8, 55, 5, 16, ink, 1);
          for (final y in [-31.0, -26.0, -18.0, 41.0, 46.0, 81.0]) {
            gild(
              Path()..addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(-8, y, 16, 4),
                  const Radius.circular(2),
                ),
              ),
              weight: .6,
            );
          }
          at(0, -65, () {
            glow(0, 0, 62, 62, _gold, lit ? .65 : .14);
            radial(10, () {
              gild(
                Path()..addOval(const Rect.fromLTWH(-9, -40, 18, 19)),
                weight: .77,
              );
              dot(0, -34, 3.2, ink);
              dot(0, -34, 1.25, _gold);
            });
            gild(Path()..addOval(const Rect.fromLTWH(-32, -32, 64, 64)));
            dot(0, 0, 27, lit ? enamel : ink);
            dot(0, 0, 24, _gold, 1);
            if (location) {
              _pin(0, 0, .62, lit ? _gold : _brass);
            } else {
              gild(
                _start(-14, 9)
                  ..quadraticBezierTo(-9, 5, -10, -3)
                  ..cubicTo(-10, -17, 10, -17, 10, -3)
                  ..quadraticBezierTo(9, 5, 14, 9)
                  ..close(),
              );
              dot(0, -14, 2, _gold);
              dot(0, 13, 2.7, _gold);
              line(-10, 6, 10, 6, _ochre);
            }
            if (lit) glint(21, -21, .63 + .36 * pulse);
          }, angle: -39);
        },
        angle: -sign * (39 + 6 * (1 - rise)),
        sx: -sign,
      );
    }
    bloom(0, 8, .54, _vermilion, count: 7, delay: .23);
  }

  void _lamp(double drop, double scale, double opening, double brightness) {
    at(0, drop, () {
      final lift = 58 * (1 - opening);
      glow(0, -lift / 2, 102, 108, _gold, .13 * opening + .41 * brightness);
      final cap = _start(-39, -27)
        ..cubicTo(-36, -48, -9, -43, 0, -68)
        ..cubicTo(9, -43, 36, -48, 39, -27)
        ..close();
      gild(cap, horizontal: true);
      for (var j = -3; j <= 3; j++) {
        draw(
          _start(0, -64)..quadraticBezierTo(j * 3.0, -46, j * 11.0, -28),
          _ochre,
          1.1,
        );
      }
      dot(0, -68, 5, _gold);
      dot(0, -76, 3.5, _gold);
      // The upper dome and lower bowl are rigid. Open the glass
      // between them as the rim descends, keeping the arches undistorted.
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-42, -25, 42, 40 - lift));
      final cage = _start(-36, -24)
        ..lineTo(36, -24)
        ..lineTo(28, 41)
        ..lineTo(-28, 41)
        ..close();
      gild(
        cage,
        colors: [enamel, ink, _mix(ink, _brass, brightness), ink, enamel],
      );
      glow(0, 9, 38, 48, _gold, .32 + .68 * brightness);
      sides(() {
        final window = _start(-24, 34)
          ..lineTo(-30, -8)
          ..quadraticBezierTo(-29, -15, -25, -18)
          ..quadraticBezierTo(-19, -16, -18, -9)
          ..lineTo(-14, 34)
          ..close();
        gild(
          window,
          colors: [ink, _mix(base, _gold, brightness), _brass],
          weight: .91,
        );
        line(17, -23, 13, 40, _gold, 2.35);
      });
      final center = _start(-10, 36)
        ..lineTo(-13, 0)
        ..cubicTo(-14, -15, -4, -11, 0, -21)
        ..cubicTo(4, -11, 14, -15, 13, 0)
        ..lineTo(10, 36)
        ..close();
      gild(
        center,
        colors: [_ochre, _mix(base, _paper, brightness), _gold, _ochre],
      );
      glow(0, 11, 17, 36, _paper, brightness);
      canvas.restore();
      for (final (y, w) in [
        (-26.0, 42.0),
        (40 - lift, 36.0),
        (46 - lift, 33.0),
      ]) {
        gild(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(-w, y - 3, 2 * w, 6),
              const Radius.circular(3),
            ),
          ),
          weight: .9,
        );
        for (var i = -4; i <= 4; i++) {
          dot(i * w / 5, y, 1.34, ink);
        }
      }
      gild(
        _start(-29, 50 - lift)
          ..quadraticBezierTo(0, 78 - lift, 29, 50 - lift)
          ..close(),
      );
      dot(0, 66 - lift, 5, _gold);
      jewel(0, 77 - lift, 3.9, 8, _brass);
      glint(-23, -29, light * (.5 + .5 * brightness));
    }, scale: scale);
  }

  void lanterns() {
    dust(seed: 83);
    orbit(0, 19, 144, 86);
    // The posts disappear into the same flowers that frame the lamps.
    draw(_lampRail, _brass, 8);
    draw(_lampRail, ink, 6);
    draw(_lampRail, _gold, 1.2);
    sides(() {
      gild(
        _start(162, -43)
          ..lineTo(170, -43)
          ..lineTo(170, 53)
          ..lineTo(162, 53)
          ..close(),
        horizontal: true,
        weight: .65,
      );
      box(164, -40, 4, 90, enamel, 1);
      for (final y in [-43.0, -37.0, 24.0]) {
        box(159, y - 2, 14, 4, _brass, 1.5);
        line(160, y - 1, 172, y - 1, _cream, 1);
      }
      for (var i = 0; i < 5; i++) {
        jewel(166, -29 + i * 11.0, 1.8, 3.5, _gold);
      }
      // Paired strands of beads are fastened at the rosettes.
      final strand = _start(0, -102)..quadraticBezierTo(56, -27, 108, -94);
      draw(strand, _tint(_brass, .85), 1);
      for (var i = 1; i < 14; i++) {
        final t = i / 14;
        final x = 112 * t - 4 * t * t;
        final y = -102 + 150 * t - 142 * t * t;
        dot(x, y, i.isOdd ? 2.25 : 1.6, i.isOdd ? _gold : _brass);
      }
      at(84, 62, () => sprig(size: .68), angle: 16);
    });
    _lampHook(_centerHook, _vermilion);
    _lampHook(_leftHook, _lapis);
    _lampHook(_rightHook, _lapis);
  }

  void _lampHook(Offset pivot, Color stone) {
    at(pivot.dx, pivot.dy, () {
      line(0, -11, 0, -3, _brass, 3.2);
      dot(0, 0, 3.6, ink);
      dot(0, 0, 3.6, _gold, 1.4);
      at(0, -11, () {
        radial(8, () => oval(0, -5.5, 2.3, 3.7, _gold));
        dot(0, 0, 5.6, _ochre);
        dot(0, 0, 4.6, stone);
        dot(0, 0, 4.6, _cream, .9);
        dot(-1, -1.4, 1.25, _paper);
      });
    });
  }

  void swingingLamps() {
    for (var i = 0; i < 3; i++) {
      oval(
        0,
        19,
        84 + i * 24.0,
        54 + i * 13.0,
        _tint(_gold, .1 + .22 * travel * rise),
        .85,
      );
    }

    void hang(
      Offset pivot,
      double y,
      double scale,
      double delay,
      double swing,
    ) {
      final main = pivot == _centerHook;
      double ease(double start, double end) =>
          Curves.easeInOutSine.transform(_phase(time - delay, start, end));
      final lower = ease(0, .46);
      final opening = ease(.1, .65);
      final lit = ease(.32, .83);
      // The knob on top of the dome is 76 units above the lamp centre.
      final neck = 76 * scale;
      final chain = 6 + (y - pivot.dy - neck - 6) * lower;
      final t = _phase(time, delay + .1, 1);
      final settle = swing * math.sin(t * _tau) * (1 - t) * (1 - t) * 1.6;
      final breeze = main
          ? 2.1 * sway(5, .1)
          : 3.2 * sway(6, pivot.dx < 0 ? 0 : .31);
      final flame =
          .966 +
          .021 * sway(11, pivot.dx / 230) +
          .013 * sway(17, pivot.dx / 95);
      final brightness = travel * (main ? 1 : .84) * flame * lit;

      // Keep the links evenly spaced as the chain extends. The lamp
      // and chain swing together about the eyelet on the rail.
      at(pivot.dx, pivot.dy, () {
        line(0, 3, 0, chain, _brass, .67);
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(-4, 3, 4, chain));
        for (
          var link = chain - 3 * scale;
          link > -4 * scale;
          link -= 7 * scale
        ) {
          oval(0, link, 2.4 * scale, 4.3 * scale, _gold, 1);
        }
        canvas.restore();
        _lamp(chain + neck, scale, opening, brightness);
      }, angle: settle + breeze);
    }

    hang(_centerHook, 15, 1, 0, 4.5);
    hang(_leftHook, -22, .64, .07, -7);
    hang(_rightHook, -22, .64, .13, 7);
  }

  void panel() {
    dust();
    glow(0, -6, 187, 126, _gold, .24);
    at(0, 1, () {
      glass(
        _start(-20, 48)
          ..lineTo(20, 48)
          ..lineTo(26, 82)
          ..lineTo(52, 87)
          ..lineTo(52, 93)
          ..lineTo(-52, 93)
          ..lineTo(-52, 87)
          ..lineTo(-26, 82)
          ..close(),
      );
      gild(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-124, -89, 248, 152),
            const Radius.circular(11),
          ),
        ),
      );
      box(-120, -85, 240, 140, ink, 8);
      canvas.save();
      canvas.clipRect(const Rect.fromLTWH(-115, -80, 230, 128));
      at(0, -14, () => courtyard(390), scale: .6);
      canvas.restore();
      box(-114, -80, 228, 16, dark, 4);
      for (var i = 0; i < 3; i++) {
        dot(-105 + i * 7.0, -72, 1.69, _gold);
      }
      box(44, -75, 64, 6, art.panel ? _cream : _brass, 3);
      dot(0, 59, 1.9, ink);
      at(97 + 29 * (1 - rise), -9, () {
        final tray = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-48, -49, 96, 98),
              const Radius.circular(8),
            ),
          );
        draw(tray, ink);
        draw(tray, _gold, 1.4);
        for (var i = 0; i < 5; i++) {
          final y = i * 17.0 - 34;
          jewel(-33, y, 3, 5, _gold);
          box(-23, y - 2, 31, 4, _cream, 2);
          box(17, y - 2, 20, 4, _gold, 2);
        }
        glint(-36, -48, light);
      });
      at(-170, 70, () => sprig(size: .84));
    });
  }

  void clock() {
    dust(seed: 3);
    glow(0, 2, 152, 117, _brass, .38);
    orbit(0, 0, 154, 86);
    for (final dir in [-1.0, 1.0]) {
      at(119 * dir, 5, () {
        radial(12, () {
          gild(
            _start(-6, -31)
              ..lineTo(-4, -41)
              ..lineTo(4, -41)
              ..lineTo(6, -31)
              ..close(),
            weight: .81,
          );
        });
        gild(Path()..addOval(const Rect.fromLTWH(-34, -34, 68, 68)));
        dot(0, 0, 25, ink);
        radial(8, () => line(0, -26, 0, 0, _brass, 4));
        dot(0, 0, 10, _gold);
        dot(0, 0, 6, _ochre);
        dot(0, 0, 3, _cream);
      }, angle: dir * 56 * rise);
    }
    sides(() => at(73, 82, () => sprig(size: .79), angle: 29));
    dot(0, -87, 21, _gold, 4);
    box(-10, -91, 20, 11, _brass, 3);
    gild(Path()..addOval(const Rect.fromLTWH(-87, -85, 174, 174)));
    dot(0, 2, 81, ink);
    dot(0, 2, 78, _gold, 1.35);
    dot(0, 2, 61, _brass, .91);
    at(0, 2, () {
      radial(60, () => line(0, -73, 0, -69, _gold, .96));
      radial(12, () => jewel(0, -68, 3.3, 7.8, _cream));
      radial(12, () {
        final petal = _start(0, -6)
          ..quadraticBezierTo(-3, -22, -14, -41)
          ..quadraticBezierTo(-6, -43, 0, -56)
          ..quadraticBezierTo(6, -43, 14, -41)
          ..quadraticBezierTo(3, -22, 0, -6);
        draw(petal, _tint(enamel, .8));
        draw(petal, _tint(_gold, .5), .8);
      });
    });
  }

  void escapement() {
    at(0, 2, () {
      // Clockwork escapement, with a flower instead of a displayed time.
      at(0, 0, () {
        radial(8, () => jewel(0, -27, 5, 21, _gold));
        bloom(
          0,
          0,
          .99,
          art.reliable ? _jade : _lapis,
          heart: _indigo,
          warmth: light,
        );
      }, angle: rise * 50 + pulse * 18 + 7 * sway(6));
    });
  }

  void letter() {
    dust(seed: 11, count: 29);
    glow(0, 0, 166, 108, _gold, .21);
    orbit(0, 0, 154, 85);
    sides(() => at(68, 54, () => sprig(size: .98), angle: -22));
    at(0, 5 + 7 * (1 - rise), () {
      final rect = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-106, -60, 212, 120),
            const Radius.circular(6),
          ),
        );
      gild(rect, colors: const [_brass, _cream, _paper, _brass]);
      sides(() {
        draw(
          _start(0, 0)
            ..lineTo(103, 57)
            ..lineTo(103, -56)
            ..close(),
          _tint(_ochre, .25),
        );
        line(3, 0, 101, 56, _brass, 1.4);
        line(6, 8, 87, 54, _cream, 1.3);
      });
      final flap = _start(-104, -58)
        ..lineTo(104, -58)
        ..lineTo(6, 14)
        ..quadraticBezierTo(0, 18, -6, 14)
        ..close();
      gild(
        flap,
        colors: const [_paper, _gold, _gold, _brass],
        edge: _ochre,
        weight: 1.1,
      );
      sides(() {
        line(0, 10, 89, -54, _ochre, .95);
        line(0, 6, 82, -54, _paper, 1.3);
      });
      line(-88, -53, 88, -53, _brass);
      box(-106, -5, 212, 10, _vermilion);
      box(-5, -60, 10, 120, _vermilion);
      at(0, 0, () {
        radial(12, () => dot(0, -20, 8, _vermilion));
        dot(0, 0, 23, _ochre);
        dot(0, 0, 22, _vermilion);
        dot(0, 0, 21, _brass, 1.4);
        bloom(0, 0, .64, _vermilion, count: 7, heart: _ochre);
      });
    }, angle: -6);
  }
}
