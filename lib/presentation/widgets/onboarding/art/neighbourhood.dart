part of 'illustration.dart';

// An imagined hillside neighbourhood. The light depends on whether Huda
// has a place for prayer times. The architecture is always illustrative.
final _window = _start(-116, 85)
  ..lineTo(-116, -7)
  ..cubicTo(-116, -39, -100, -53, -66, -61)
  ..cubicTo(-39, -68, -13, -74, 0, -96)
  ..cubicTo(13, -74, 39, -68, 66, -61)
  ..cubicTo(100, -53, 116, -39, 116, -7)
  ..lineTo(116, 85)
  ..close();

const _terracotta = Color(0xffcb7559);
const _limewash = Color(0xffffdda0);
const _sandstone = Color(0xffe5a667);

extension _Neighbourhood on _Studio {
  // An arched opening with a recess and an amber pane.
  Path _opening(double x, double y, double w, double h) {
    return _start(x - w / 2, y + h)
      ..lineTo(x - w / 2, y + w * .59)
      ..quadraticBezierTo(x - w / 2, y + w * .21, x, y)
      ..quadraticBezierTo(x + w / 2, y + w * .21, x + w / 2, y + w * .59)
      ..lineTo(x + w / 2, y + h)
      ..close();
  }

  void _house(
    double x,
    double y,
    double w,
    Color color, {
    int bays = 3,
    bool gate = false,
  }) {
    final stone = _mix(color, const Color(0xffb67070), .24 * travel);
    final side = _mix(stone, _indigo, .56);
    final shade = _mix(stone, _indigo, .31);
    final depth = w * .28;
    final end = x + w;
    draw(
      _start(end, y)
        ..lineTo(end + depth, y + depth * .4)
        ..lineTo(end + depth, 88)
        ..lineTo(end, 88),
      side,
    );
    wash(Rect.fromLTRB(x, y, end, 89), [stone, shade, ink], [0, .77, 1]);
    box(x - 1, y - 1, w + 2, 3, _mix(stone, _cream, .56));
    box(x, y + 2, w, 1.7, shade);
    line(end + 1, y, end + depth, y + depth * .4, _mix(color, side, .46), 2.3);
    for (var i = 0; i < bays; i++) {
      final spacing = w / (bays + .48);
      final wx = x + spacing * (i + .74);
      final h = spacing * 1.06;
      final t = _phase(travel * _open(time), (wx + 125) / 480, .87 + i * .036);
      final glass = _mix(ink, _mix(_gold, _cream, .58), t);
      final top = y + 5.5;
      final arch = _opening(wx, top, spacing * .57, h);
      draw(arch, shade, 1.8);
      draw(arch, glass);
      line(wx, top + 1, wx, top + h, side, .73);
      line(
        wx - spacing * .28,
        top + h * .45,
        wx + spacing * .28,
        top + h * .45,
        side,
        .7,
      );
      glow(wx, top + h * .55, spacing * .76, spacing, _gold, .58 * t);
    }
    for (var i = 0; i < 2; i++) {
      box(end + depth * .33, y + 7 + i * 10, depth * .33, 5, ink, .8);
    }
    if (gate) {
      final cx = x + w / 2;
      final arch = _opening(cx, y + 21, 16, 22);
      draw(arch, _cream, 3.6);
      draw(arch, _indigo);
      draw(_opening(cx, y + 23, 12, 20), enamel);
      line(cx, y + 24, cx, y + 43, _brass, .8);
      dot(cx - 2, y + 35, 1, _gold);
      dot(cx + 2, y + 35, 1, _gold);
      for (final side in [-1, 1]) {
        box(cx + side * 14 - 2, y + 26, 4, 8, ink, .9);
        box(cx + side * 14 - 1, y + 27, 2, 6, _mix(ink, _gold, travel));
      }
    }
  }

  void _cypress(double x, double y, double h, Color pigment) {
    at(x, y, () {
      draw(
        _start(0, 0)
          ..cubicTo(-10, -3, -5, -28, 0, -44)
          ..cubicTo(5, -28, 10, -3, 0, 0),
        pigment,
      );
      draw(
        _start(0, -43)
          ..quadraticBezierTo(3, -25, .6, -2)
          ..quadraticBezierTo(-6, -14, 0, -43),
        _tint(_sage, .42),
      );
      line(0, -5, 0, 6, pigment, 1.5);
    }, scale: h / 44);
  }

  void _hillside() {
    final evening = _mix(_lapis, ink, .7);
    for (var i = 0; i < 3; i++) {
      final y = -9 + i * 13.0;
      final path = _start(-126, y - 13)
        ..lineTo(-90, y - 22 + i * 7)
        ..lineTo(-76, y - 13)
        ..lineTo(-46, y - 19 + i * 6)
        ..lineTo(-12, y + 4)
        ..lineTo(20, y + 11)
        ..lineTo(61, y - 12)
        ..lineTo(85, y - 20 + i * 4)
        ..lineTo(129, y - 3)
        ..lineTo(129, 88)
        ..lineTo(-126, 88);
      draw(path, _mix(const Color(0xffff9878), evening, .32 + i * .25));
    }
    // Distant terraces pick up just the last of the sky.
    final random = math.Random(31);
    for (var i = 0; i < 25; i++) {
      final x = i * 10.0 - 124;
      final y = 16 - x.abs() * .19 - random.nextDouble() * 9;
      box(x, y, 12, 45, _mix(evening, _terracotta, random.nextDouble() * .64));
      line(x, y, x + 12, y, _tint(_gold, .72), .85);
      for (var j = 0; j < 2; j++) {
        box(x + 2 + j * 5, y + 3, 2, 3, _mix(evening, _gold, travel * .92));
      }
    }

    _cypress(-58, 23, 39, ink);
    _cypress(92, 6, 42, ink);
    _cypress(101, 12, 31, ink);
    _house(42, -14, 30, _sandstone);
    _house(27, -2, 29, _limewash);
    _house(64, 2, 40, _terracotta);
    _house(-105, 1, 35, _limewash);
    _house(-77, 14, 24, _terracotta, bays: 2);
    _house(-45, 9, 30, _sandstone);
    _cypress(20, 34, 38, ink);
    _cypress(-25, 33, 43, ink);
    _house(42, 23, 36, _sandstone);
    _house(-95, 31, 47, _sandstone, bays: 4);
    _house(-47, 36, 30, _terracotta, bays: 2);
    _house(-21, 20, 42, _limewash, gate: true);

    // A narrow stairway leads through the houses to the blue door.
    for (var i = 0; i < 8; i++) {
      final half = 10 + i * 2.0;
      final y = 63 + i * 3.5;
      box(-half, y, 2 * half, 4, _mix(_terracotta, ink, .57));
      box(-half, y, 2 * half, 1.65, _mix(_gold, _coral, i / 12));
    }
    _house(-69, 52, 43, _limewash);
    _house(28, 47, 45, _terracotta);
    _house(78, 32, 35, _limewash);
    _cypress(27, 78, 46, ink);
    _cypress(-77, 77, 52, ink);
    _cypress(76, 74, 26, ink);
    _palm(-102, -28, .36, -3, ink);
    _palm(105, -15, .35, 4, ink);
    wash(const Rect.fromLTRB(-120, 60, 120, 87), [
      _tint(ink, 0),
      _tint(ink, .71),
    ]);
  }

  void _shutter() {
    // Hinged leaves with pierced brass panels.
    final leaf = _start(119, -11)
      ..lineTo(155, -31)
      ..lineTo(155, 72)
      ..lineTo(119, 85)
      ..close();
    glass(leaf, 1.5);
    final panel = _start(124, -7)
      ..lineTo(150, -21)
      ..lineTo(150, 67)
      ..lineTo(124, 76)
      ..close();
    draw(panel, ink);
    canvas.save();
    canvas.clipPath(panel);
    for (var i = -4; i <= 8; i++) {
      final y = i * 14.0;
      line(120, y, 155, y - 42, _brass, .93);
      line(120, y, 155, y + 29, _brass, .93);
    }
    canvas.restore();
    draw(panel, _gold, .94);
    box(118, -6, 3, 87, _brass, 1);
    line(155, -32, 155, 74, _gold, 1.46);
    jewel(155, -33, 2.8, 5, _gold);
    for (final y in [1.0, 49.0]) {
      box(116, y, 7, 8, _brass, 1.6);
      line(117, y + 3, 122, y + 3, _cream, 1.25);
    }
  }

  void neighbourhood() {
    glow(0, -17, 181, 105, _brass, .21);
    dust(seed: 19, count: 26);
    sides(_shutter);
    canvas.save();
    canvas.clipPath(_window);
    final dusk = _mix(
      const Color(0xff475a90),
      _mix(_indigo, base, .27),
      travel,
    );
    wash(
      const Rect.fromLTRB(-120, -99, 120, 87),
      [
        dusk,
        _mix(const Color(0xffd39d97), const Color(0xff6e588f), travel),
        const Color(0xffffad77),
        _gold,
        ink,
      ],
      [0, .28, .46, .57, 1],
    );
    at(-23, -44 + 6 * (1 - rise), () {
      glow(0, 0, 42, 38, _gold, .41);
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(const Rect.fromLTWH(-15, -15, 30, 30)),
        Path()..addOval(const Rect.fromLTWH(-8, -20, 29, 29)),
      );
      draw(moon, _cream);
    });
    at(0, 9 * (1 - rise), _hillside);
    canvas.restore();
    draw(_window, _gold, 2.1);
    at(0, -3, () => draw(_window, _brass, 1), sx: 1.032, sy: 1.036);
    jewel(0, -100, 3.3, 8, _gold);
    box(-142, 83, 284, 7, ink, 3);
    box(-142, 83, 284, 2, _cream, 1);
    line(-129, 89, 129, 89, _brass, 1.6);
    sides(() {
      at(68, 89, () => sprig(size: .86), angle: 8);
      at(136, 78, () {
        leaf(0, 0, 30, .66, _jade);
        fern(8, -2, 50, .65, _brass);
        bloom(20, -16, .56, _coral, count: 7, delay: .37);
      });
      line(1, 96, 66, 96, _tint(_brass, .85));
      jewel(66, 96, 4, 2, _gold);
    });
    jewel(0, 96, 4, 6, _gold);
  }

  void windowLights() {
    for (final (left, y, w) in [
      (-66.0, -36.0, 21.0),
      (19.0, -33.0, 53.0),
      (-23.0, -15.0, 43.0),
    ]) {
      final x = left + 6 * sway(2, left / 125);
      draw(
        _start(x, y)
          ..quadraticBezierTo(x + w * .29, y - 6, x + w * .45, y - 2)
          ..quadraticBezierTo(x + w * .66, y - 4, x + w, y)
          ..close(),
        _tint(_cream, .39),
      );
      line(x + w * .1, y + 3, x + w * .7, y + 3, _tint(_gold, .66), .89);
    }
    const stars = [
      (-56.0, -45.0),
      (0.0, -69.0),
      (27.0, -49.0),
      (48.0, -39.0),
      (7.0, -35.0),
      (-8.0, -28.0),
    ];
    for (var i = 0; i < stars.length; i++) {
      final (x, y) = stars[i];
      final k = .62 + .27 * sway(4 + i, i * .2);
      dot(x, y, k * 1.6, _cream);
      if (i.isEven) glint(x, y, k * .58 * rise);
    }
    final power = travel * _phase(time, .5, 1);
    for (final (x, y) in [
      (-77.0, 12.0),
      (-35.0, 20.0),
      (12.0, 32.0),
      (46.0, 9.0),
      (57.0, -4.0),
      (51.0, 59.0),
    ]) {
      glow(x, y, 11, 13, _gold, power * (.41 + .18 * sway(6, x / 94)));
    }
    glint(0, -100, .45 + .27 * sway(3));
  }
}
