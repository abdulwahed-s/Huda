part of 'illustration.dart';

// A vertical pin and a single cast shadow. The two schools share the
// same drawing, even partway through reversing a selection.
const _foot = Offset(-60, 4);
const _measure = Offset(84, 18);
const _sand = Color(0xffd89757);

extension _Sundial on _Studio {
  // Both positions lie on the same quadratic arc.
  Offset get _sun {
    final t = .68 - .32 * travel;
    return Offset(-164 + 24 * t + 50 * t * t, 9 - 148 * t + 32 * t * t);
  }

  Color get _sunlight => _mix(_gold, const Color(0xffffa14a), travel);

  void sundial() {
    dust(seed: 71, count: 33);
    final sun = _sun;
    final warmth = _sunlight;
    glow(sun.dx, sun.dy, 195 + sun.dx, 114 + sun.dy, warmth, .37);
    final course = _start(-164, 9)..quadraticBezierTo(-152, -65, -90, -107);
    draw(course, _tint(_gold, .42), .85);
    for (var i = 0; i < 5; i++) {
      final t = i / 4;
      final x = sun.dx + 8 - 14 * t;
      final y = sun.dy + 4 + 8 * t;
      final ray = _start(x, y)
        ..lineTo(102 - 130 * t, 41)
        ..lineTo(66 - 128 * t, 41);
      gild(ray, edge: null, colors: [_tint(warmth, .13), _tint(warmth, 0)]);
    }
    dot(sun.dx, sun.dy, 18, warmth, .9);
    dot(sun.dx, sun.dy, 14.3, _mix(_cream, warmth, .57));
    glow(sun.dx, sun.dy, 15, 15, _paper, .85);
    // Lift the entire instrument together so the shadow stays attached.
    at(0, 10 * (1 - rise), () {
      glow(0, 77, 192, 37, dark, .86);
      _dialCase();
      _dialFace();
      _gnomon();
    });
  }

  void _dialCase() {
    // The lower rail follows the front half of the dial in perspective.
    const lower = Rect.fromLTWH(-165, -23, 330, 124);
    final body = _start(-165, 22)
      ..lineTo(-165, 39)
      ..arcTo(lower, math.pi, -math.pi, false)
      ..lineTo(165, 22)
      ..close();
    gild(body, horizontal: true, colors: [ink, enamel, ink, base, ink]);
    canvas.drawArc(
      lower.translate(0, -3),
      0,
      math.pi,
      false,
      stroke(_brass, 1.3),
    );
    for (var i = 1; i < 40; i++) {
      final a = i * math.pi / 40;
      final x = 165 * math.cos(a);
      final y = 29 + 62 * math.sin(a);
      final width = math.sin(a);
      at(x, y, () {
        jewel(0, 0, 5.6, 4.4, _brass);
        jewel(0, 0, 3.9, 2.8, i.isEven ? _lapis : _jade);
        dot(0, 0, 1, _cream);
      }, sx: width);
    }
    gild(
      Path()..addOval(const Rect.fromLTWH(-165, -40, 330, 124)),
      horizontal: true,
      colors: const [_brass, _cream, _brass, _gold, _ochre, _gold],
    );
    oval(0, 22, 158, 58.5, ink);
    oval(0, 22, 155, 57, _brass, 1);
  }

  void _dialFace() {
    gild(
      Path()..addOval(const Rect.fromLTWH(-151, -33, 302, 110)),
      colors: [_sand, _cream, _paper, _mix(_gold, _sand, .46 * travel), _brass],
    );
    final etch = _tint(_ochre, .58);
    oval(0, 22, 148, 53.4, etch, .8);
    oval(0, 22, 134, 47.6, etch, .72);
    for (var i = 0; i < 96; i++) {
      final a = i * _tau / 96;
      final x = math.cos(a);
      final y = math.sin(a);
      if (i % 12 == 0) {
        jewel(141 * x, 22 + 50.5 * y, 4.4, 2.7, _vermilion);
      } else {
        final full = i % 3 == 0;
        line(
          146 * x,
          22 + 52.5 * y,
          (full ? 135 : 140) * x,
          22 + (full ? 48 : 50) * y,
          etch,
          full ? 1.1 : .7,
        );
      }
    }
    // An engraved sunburst at the foot of the pin.
    at(_foot.dx, _foot.dy, () {
      dot(0, 0, 47, etch, 1.3);
      dot(0, 0, 43, etch, .8);
      radial(16, () {
        draw(
          _start(-4, -13)
            ..lineTo(0, -40)
            ..lineTo(4, -13),
          _tint(_brass, .73),
        );
        draw(
          _start(0, -40)
            ..lineTo(4, -13)
            ..lineTo(0, -13),
          _tint(_ochre, .46),
        );
        dot(7, -36, 1.6, _ochre);
      });
      dot(0, 0, 24, etch, 1.4);
    }, sy: .38);
    for (final stop in [_foot + _measure, _foot + _measure * 2]) {
      oval(stop.dx, stop.dy, 7.6, 4.6, etch, 1);
    }
    final tip = _foot + _measure * (1 + travel);
    _castShadow((tip - _foot).distance);
    oval(tip.dx, tip.dy, 5.6, 3.3, _vermilion);
    oval(tip.dx - 1, tip.dy - 1, 2, 1, _cream);
  }

  void _castShadow(double length) {
    final shade = _start(0, -5.8)
      ..lineTo(length, -2.8)
      ..quadraticBezierTo(length + 4, 0, length, 2.8)
      ..lineTo(0, 5.8)
      ..close();
    canvas.save();
    canvas.translate(_foot.dx, _foot.dy);
    canvas.rotate(_measure.direction);
    canvas.drawPath(
      shade,
      Paint()
        ..shader = LinearGradient(
          colors: [_tint(_indigo, .94), _tint(_indigo, .52)],
        ).createShader(shade.getBounds())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.45),
    );
    canvas.restore();
  }

  void _gnomon() {
    at(_foot.dx, _foot.dy, () {
      oval(0, 0, 16, 6.7, ink);
      oval(0, -2, 15, 5.8, _brass);
      oval(0, -3, 14, 5, _gold, 1.3);
      oval(0, -3, 10, 3.6, _ochre);
      gild(
        _start(-7, -4)
          ..lineTo(-3, -78)
          ..lineTo(0, -86)
          ..lineTo(3, -78)
          ..lineTo(7, -4)
          ..quadraticBezierTo(0, 0, -7, -4)
          ..close(),
        horizontal: true,
        edge: _ochre,
        weight: .85,
      );
      line(-2, -76, -4.4, -9, _cream, 1.3);
      oval(0, -10, 6, 1.8, _ochre, 1.4);
      oval(0, -12, 6, 1.6, _gold, 1.1);
      jewel(0, -72, 2.3, 7, _vermilion);
    });
  }

  void dialLight() {
    at(0, -104, () => _flock(.93), scale: .92);
    final sun = _sun;
    final breath = sway(3);
    at(sun.dx, sun.dy, () {
      glow(0, 0, 35, 35, _sunlight, .32 + .11 * breath);
      radial(12, () {
        line(0, -21, 0, -29 - breath * 2, _sunlight, 1.05);
        dot(5.8, -21.65, 1, _gold);
      });
    }, angle: 6 * sway(2));
    final a = 1.25 + .67 * sway(2);
    final dy = 10 * (1 - rise);
    glint(
      162 * math.cos(a),
      22 + 60 * math.sin(a) + dy,
      .54 + .3 * sway(4, .3),
    );
    glint(_foot.dx - 1, _foot.dy - 83 + dy, .46 + .24 * breath + .4 * pulse);
  }
}
