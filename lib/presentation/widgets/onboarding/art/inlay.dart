part of 'illustration.dart';

Color _ribbonShade(QuranReadingMode mode) => switch (mode) {
  QuranReadingMode.scrollList => _vermilion,
  QuranReadingMode.horizontalPages => _lapis,
  QuranReadingMode.tajweed => _jade,
  QuranReadingMode.indopak => const Color(0xff77368e),
};

// Share the resting book's paper and ruling with the turning leaf.
// The sample points are built once, never per frame.
const _ivory = [Color(0xffffe4a6), _paper, _cream, Color(0xffe9c489)];
List<Offset> _sampleEdge(Path path, int segments) {
  final edge = path.computeMetrics().first;
  return [
    for (var i = 0; i <= segments; i++)
      edge.getTangentForOffset(edge.length * i / segments)!.position,
  ];
}

final _topEdge = _sampleEdge(
  _start(0, -78)
    ..quadraticBezierTo(16, -102, 38, -101)
    ..quadraticBezierTo(60, -100, 75, -123),
  28,
);
final _bottomEdge = _sampleEdge(
  _start(0, -28)
    ..quadraticBezierTo(21, -48, 40, -48)
    ..quadraticBezierTo(59, -48, 79, -68),
  28,
);
final _pageBorder = _start(5, -78)
  ..quadraticBezierTo(19, -96, 38, -95)
  ..quadraticBezierTo(57, -94, 71, -112)
  ..lineTo(74, -70)
  ..quadraticBezierTo(60, -55, 40, -54)
  ..quadraticBezierTo(20, -53, 5, -37)
  ..close();
final _margin = _sampleEdge(_pageBorder, 80);
final _pageRule = _start(11, -46)
  ..quadraticBezierTo(24, -58, 40, -59)
  ..quadraticBezierTo(56, -60, 67, -70);
final _ruling = _sampleEdge(_pageRule, 20);

double _weight(double from, bool selected, double t) {
  final eased = Curves.easeInOutCubic.transform(t);
  return from + ((selected ? 1.0 : 0.0) - from) * eased;
}

double _modelScale(bool review) => review ? .819 : .947;

extension _Inlay on _Studio {
  Path get _top => _start(-143, -5)
    ..lineTo(-11, -66)
    ..quadraticBezierTo(0, -71, 11, -66)
    ..lineTo(143, -5)
    ..quadraticBezierTo(154, 0, 143, 5)
    ..lineTo(11, 66)
    ..quadraticBezierTo(0, 71, -11, 66)
    ..lineTo(-143, 5)
    ..quadraticBezierTo(-154, 0, -143, -5)
    ..close();

  Path get _face => _start(-148.5, 0)
    ..lineTo(-148.5, 16)
    ..quadraticBezierTo(-149, 19, -142, 22)
    ..lineTo(-11, 83)
    ..quadraticBezierTo(0, 88, 11, 83)
    ..lineTo(142, 22)
    ..quadraticBezierTo(149, 19, 148.5, 16)
    ..lineTo(148.5, 0)
    ..lineTo(11, 64)
    ..quadraticBezierTo(0, 69, -11, 64)
    ..close();

  void deck() {
    glass(_face, .85);
    draw(
      _start(0, 67)
        ..lineTo(0, 85)
        ..lineTo(143, 21)
        ..quadraticBezierTo(149, 18, 148, 16)
        ..lineTo(148, 1)
        ..close(),
      _tint(dark, .6),
    );
    sides(() {
      for (var i = 0; i < 27; i++) {
        jewel(9 + i * 5.0, 71 - i * 2.32, 1, 3, _tint(_gold, .63));
      }
    });
    final top = _top;
    glass(top, 1.45);
    at(0, 0, () {
      draw(top, ink);
      draw(top, _gold, 1);
    }, scale: .935);
    at(0, 0, () => draw(top, _tint(_gold, .62), 1.3), scale: .89);
    canvas.save();
    canvas.clipPath(top);
    sides(() {
      for (var i = -9; i <= 9; i++) {
        final x = i * 7.0;
        line(
          x - 63,
          -x * .46 - 29,
          x + 63,
          -x * .46 + 29,
          _tint(_gold, .18),
          .88,
        );
      }
    });
    glow(0, -6, 141, 67, _gold, .47);
    canvas.restore();
    oval(0, 0, 86, 40, _tint(_gold, .64), .84);
    orbit(0, 0, 91, 43, count: 94);
    sides(() {
      at(
        111,
        0,
        () => radial(6, () {
          gild(
            _start(0, 0)
              ..quadraticBezierTo(-8, -8, 0, -15)
              ..quadraticBezierTo(8, -8, 0, 0),
            weight: .5,
          );
        }),
        sy: .52,
      );
    });
    dot(0, 52, 2, _gold);
    dot(0, 52, 5, _gold, .75);
    final rim = _start(-142, 19)
      ..lineTo(-11, 79)
      ..quadraticBezierTo(0, 84, 11, 79)
      ..lineTo(142, 19);
    draw(rim, _gold, 1.02);
    final t = answer < 1 ? answer : time;
    final x = -137 + 274 * _phase(t, .31, 1);
    glint(x, 81 - x.abs() * .43, math.sin(_phase(t, .3, 1) * math.pi));
    glow(-39, 66, 19, 8, _gold, .75);
    dot(-39, 66, 1.6, _paper);
  }

  void _page() {
    final binding = _start(0, -76)
      ..lineTo(74, -109)
      ..lineTo(88, -103)
      ..lineTo(91, -57)
      ..lineTo(0, -17)
      ..close();
    draw(binding, ink);
    draw(binding, _gold, 1.5);
    gild(
      _start(0, -76)
        ..lineTo(80, -108)
        ..lineTo(85, -59)
        ..lineTo(0, -23)
        ..close(),
    );
    gild(
      _start(0, -78)
        ..quadraticBezierTo(22, -97, 41, -95)
        ..quadraticBezierTo(60, -93, 79, -113)
        ..lineTo(82, -63)
        ..quadraticBezierTo(63, -45, 43, -44)
        ..quadraticBezierTo(23, -43, 0, -24)
        ..close(),
      colors: _ivory,
      edge: _cream,
      weight: 1.5,
    );
    final fore = _start(2, -23)
      ..quadraticBezierTo(15, -37, 43, -40)
      ..quadraticBezierTo(70, -43, 83, -59);
    for (var i = 0; i < 4; i++) {
      at(0, -1.45 * i, () => draw(fore, _ochre, .73));
    }
    gild(
      _start(0, -78)
        ..quadraticBezierTo(16, -102, 38, -101)
        ..quadraticBezierTo(60, -100, 75, -123)
        ..lineTo(79, -68)
        ..quadraticBezierTo(59, -48, 40, -48)
        ..quadraticBezierTo(21, -48, 0, -28)
        ..close(),
      colors: _ivory,
      edge: _paper,
      weight: 1.6,
    );
    draw(_pageBorder, _ochre, 1.05);
    for (var i = 0; i < 6; i++) {
      at(0, -5.0 * i, () => draw(_pageRule, _tint(_ochre, .78), 1.25));
    }
    draw(
      _start(0, -28)
        ..quadraticBezierTo(-4, -60, 0, -78)
        ..quadraticBezierTo(14, -99, 31, -100)
        ..quadraticBezierTo(12, -94, 4, -74)
        ..lineTo(6, -33)
        ..close(),
      _tint(_ochre, .43),
    );
    line(0, -28, 0, -78, _brass, 1.36);
  }

  double get _spread => .78 + .22 * _open(_phase(time, .08, .84));

  // Model the illustrated leaf as a continuous strip. The outer corner
  // lags the crease. At the spine both sides of the fold are visible, so
  // filling a single outline here would leave a gap where it crosses itself.
  void turningLeaf() {
    if (travel <= 0 || travel >= 1) return;
    final facing = math.cos(travel * math.pi);
    final lift = 1 - facing * facing;
    final opacity = _open(_phase(lift, 0, .12));
    final spread = _spread;
    Offset project(Offset p) {
      final u = p.dx / 79;
      final curl = 52 * u * (1 - u);
      return Offset(
        spread * (p.dx * facing - lift * curl),
        p.dy - lift * u * (29 - 12 * u),
      );
    }

    glow(31 * facing, -62, 60, 46, _ochre, .36 * lift);
    final top = _topEdge.map(project).toList();
    final bottom = _bottomEdge.map(project).toList();
    final outline = Path()..addPolygon([...top, ...bottom.reversed], true);
    final paper = Vertices(VertexMode.triangleStrip, [
      for (var i = 0; i < top.length; i++) ...[top[i], bottom[i]],
    ]);
    final shade = LinearGradient(
      begin: Alignment(-facing, -1),
      end: Alignment(facing, 1),
      colors: [for (final color in _ivory) _tint(color, opacity)],
    );
    canvas.drawVertices(
      paper,
      BlendMode.srcOver,
      Paint()..shader = shade.createShader(outline.getBounds()),
    );
    paper.dispose();
    draw(outline, _tint(_paper, opacity), 1.6);

    final inkLevel = opacity * facing * facing;
    draw(
      Path()..addPolygon(_margin.map(project).toList(), true),
      _tint(_ochre, inkLevel),
      1.05,
    );
    for (var i = 0; i < 6; i++) {
      final dy = -5.0 * i;
      final rule = Path()
        ..addPolygon([
          for (final p in _ruling) project(p.translate(0, dy)),
        ], false);
      draw(rule, _tint(_ochre, .78 * inkLevel), 1.25);
    }
    glint(top.last.dx, top.last.dy, .5 * lift);
  }

  void book({bool reading = false}) {
    sides(() {
      gild(
        _start(-59, -66)
          ..lineTo(61, 0)
          ..lineTo(47, 8)
          ..lineTo(-72, -57)
          ..close(),
      );
      glass(
        _start(-72, -57)
          ..lineTo(47, 8)
          ..lineTo(46, 17)
          ..lineTo(-74, -46)
          ..close(),
        1.4,
      );
      gild(
        _start(47, 8)
          ..lineTo(61, 0)
          ..lineTo(61, 9)
          ..lineTo(46, 17)
          ..close(),
      );
      line(-68, -50, 40, 10, _gold, 1.1);
      for (var i = 0; i < 8; i++) {
        dot(10 + 4.0 * i, i * 2.2 - 7, 1, _gold);
      }
    });
    gild(
      _start(0, -26)
        ..quadraticBezierTo(-10, -22, -8, -14)
        ..lineTo(0, -10)
        ..lineTo(8, -14)
        ..quadraticBezierTo(10, -22, 0, -26),
    );
    dot(0, -17, 3, ink);
    final spread = _spread;
    at(0, 0, _page, sx: -spread);
    at(0, 0, _page, sx: spread);
    if (!reading) ribbon();
    glint(73, -119, .86 * light);
  }

  void ribbon([Color? color]) {
    final bend = 2.4 * sway(5) + .72 * sway(8);
    final lift = .98 * sway(5, .24);
    final ribbon = _start(18, -46)
      ..quadraticBezierTo(10 + bend * .2, -23, 23 + bend, -3 + lift)
      ..lineTo(27 + bend * .8, -11 + lift)
      ..lineTo(36 + bend, -8 + lift)
      ..quadraticBezierTo(21 + bend * .2, -28, 28, -50)
      ..close();
    draw(ribbon, color ?? _ribbonShade(art.reading));
    draw(ribbon, _gold, .89);
    draw(
      _start(21, -46)
        ..quadraticBezierTo(16 + bend * .2, -23, 27 + bend * .93, -8 + lift),
      _gold,
      .91,
    );
    dot(22 + bend * .26, -23, 1.5, _gold);
  }

  void _spire() {
    glass(
      _start(-8, 0)
        ..lineTo(-8, -91)
        ..lineTo(0, -96)
        ..lineTo(8, -91)
        ..lineTo(8, 0)
        ..lineTo(0, 4)
        ..close(),
    );
    gild(
      _start(-8, 0)
        ..lineTo(-8, -91)
        ..lineTo(0, -96)
        ..lineTo(0, 4)
        ..close(),
    );
    for (final y in [-62.0, -88.0]) {
      oval(0, y - 4, 12, 5, _gold);
      final balcony = _start(-12, y - 4)
        ..quadraticBezierTo(0, y + 4, 12, y - 4)
        ..lineTo(12, y + 1)
        ..quadraticBezierTo(0, y + 11, -12, y + 1)
        ..close();
      draw(balcony, ink);
      draw(balcony, _gold, .85);
      for (var i = 0; i < 6; i++) {
        box(-8 + 3.0 * i, y, 1, 3, _brass);
      }
    }
    gild(
      _start(-6, -94)
        ..lineTo(-6, -111)
        ..lineTo(0, -126)
        ..lineTo(6, -111)
        ..lineTo(6, -94)
        ..close(),
    );
    line(0, -124, 0, -134, _gold);
    dot(0, -131, 2.4, _cream);
    for (var i = 0; i < 3; i++) {
      box(-6 + 4.0 * i, -52, 2, 8, _paper, 1);
    }
  }

  void mosque() {
    sides(() => at(75, -10 - (1 - rise) * 9, _spire, scale: .9));
    glass(
      _start(-77, -20)
        ..lineTo(0, -52)
        ..lineTo(77, -20)
        ..lineTo(77, 1)
        ..lineTo(0, 34)
        ..lineTo(-77, 1)
        ..close(),
    );
    for (final side in [-1.0, 1.0]) {
      at(0, 0, () {
        final wall = _start(0, 31)
          ..lineTo(78, 0)
          ..lineTo(78, -21)
          ..lineTo(0, 11)
          ..close();
        draw(wall, side == -1 ? enamel : dark);
        draw(wall, _gold, .94);
        for (var i = 0; i < 6; i++) {
          at(4 + i * 12.25, 29 - i * 5.0, () {
            canvas.skew(0, -.38);
            gild(
              _start(0, 0)
                ..lineTo(0, -11)
                ..quadraticBezierTo(5, -22, 10, -11)
                ..lineTo(10, 0)
                ..close(),
              weight: .74,
            );
            draw(
              _start(2, 0)
                ..lineTo(2, -9)
                ..quadraticBezierTo(5, -18, 8, -9)
                ..lineTo(8, 0),
              ink,
            );
          });
        }
        line(0, 13, 78, -19, _gold, 1.3);
        line(0, 10, 78, -22, _gold, 1.3);
      }, sx: side);
    }
    oval(0, -29, 45, 16, _gold);
    glass(
      _start(-45, -57)
        ..lineTo(45, -57)
        ..lineTo(45, -29)
        ..quadraticBezierTo(0, -3, -45, -29)
        ..close(),
    );
    for (var i = 0; i < 10; i++) {
      at(-41 + i * 9.0, -22 - math.pow(i - 4.5, 2) * .48, () {
        draw(
          _start(0, 0)
            ..lineTo(0, -11)
            ..quadraticBezierTo(3, -22, 6, -11)
            ..lineTo(6, 0),
          _cream,
        );
      });
    }
    oval(0, -57, 47, 13, _gold);
    gild(
      _start(-45, -57)
        ..quadraticBezierTo(-46, -83, -20, -97)
        ..quadraticBezierTo(-3, -106, 0, -119)
        ..quadraticBezierTo(3, -106, 20, -97)
        ..quadraticBezierTo(46, -83, 45, -57)
        ..quadraticBezierTo(0, -35, -45, -57),
      horizontal: true,
    );
    for (var i = -8; i <= 8; i++) {
      draw(
        _start(0, -116)
          ..cubicTo(i * 1.6, -91, i * 6.0, -98, i * 5.4, -47 - i * i * .15),
        _tint(i.isOdd ? _paper : _ochre, .81),
        .96,
      );
    }
    line(0, -118, 0, -140, _gold, 1.6);
    dot(0, -123, 4, _gold);
    dot(0, -130, 2.7, _gold);
    glint(0, -130, light);
  }

  void _tiles() {
    const positions = [
      Offset(0, -111),
      Offset(-72, -63),
      Offset(72, -63),
      Offset(0, -15),
    ];
    for (var i = 0; i < 4; i++) {
      final point = positions[i];
      final settle = _open(_phase(time, .05 + i * .1, .91));
      at(point.dx, point.dy - 20 * (1 - settle), () {
        glass(_face, 2);
        glass(_top, 2);
        at(0, 0, () => draw(_top, _gold, 1.7), scale: .93);
        at(0, 0, () {
          canvas.rotate(math.pi / 4);
          switch (i) {
            case 0:
              radial(12, () => jewel(0, -48, 11, 30, _gold));
            case 1:
              radial(5, () => oval(0, -42, 18, 27, _gold));
            case 2:
              radial(28, () => dot(0, 58, 5, _gold));
            case 3:
              radial(4, () => box(5, 5, 47, 47, _gold, 6));
          }
        }, sy: .46);
        dot(0, 0, 7, _cream);
      }, scale: .44);
    }
  }

  void model(List<double> weights, {bool review = false}) {
    glow(0, -6, 168, 107, _brass, .32);
    dust(seed: 14);
    if (review) {
      sides(() => at(80, 71, () => sprig(size: .99), angle: -8));
    }
    at(0, 27, () {
      orbit(0, -28, 195, 82, count: 132, opacity: .45);
      oval(0, -14, 172, 78, _tint(_gold, .36), .81);
      for (var i = -10; i <= 10; i++) {
        line(
          12.3 * i,
          0,
          12.3 * i,
          -56 - 36 * math.cos(i * 1.83),
          _tint(_gold, .16),
          .8,
        );
      }
      glow(0, 46, 169, 54, _brass, .28);
      at(0, 12 * (1 - rise), deck);
      glow(0, -15, 116, 52, _gold, .39 + .19 * light);
      final landing = _open(_phase(time, .06, .83));
      for (final kind in HomeThemeId.values) {
        final weight = _weight(weights[kind.index], kind == art.home, answer);
        if (weight < .002) continue;
        // Let the outgoing piece sink into the light as the new object
        // rises. Never distort the drawing. Only blend during a change.
        if (weight < .998) {
          const bounds = Rect.fromLTRB(-150, -160, 150, 42);
          canvas.save();
          canvas.clipRect(bounds);
          canvas.saveLayer(
            bounds,
            Paint()..color = _tint(Colors.white, weight),
          );
        }
        at(
          0,
          -7 + 16 * (1 - landing) + 48 * (1 - weight) - 4 * pulse,
          () {
            switch (kind) {
              case HomeThemeId.prayerToday:
                mosque();
              case HomeThemeId.quranJourney:
                book();
              case HomeThemeId.classic:
                _tiles();
            }
          },
          scale: .91 + .09 * landing,
        );
        if (weight < .998) {
          canvas.restore();
          canvas.restore();
        }
      }
      glow(0, -7, 122, 45, _cream, .58 * pulse);
      if (review) {
        for (var i = 0; i < 5; i++) {
          final t = _open(_phase(time, .22 + .087 * i, .98));
          final x = (i - 2) * 38.0;
          final y = 69.0 - (i - 2).abs() * 16;
          glow(x, y, 18, 12, _gold, t * .87);
          jewel(x, y, 3 * t, 5 * t, _paper);
        }
      }
    }, scale: _modelScale(review));
  }

  void manuscript() {
    dust(seed: 28);
    glow(0, 7, 156, 125, _gold, .32);
    orbit(0, 3, 145, 91, count: 120);
    oval(0, 5, 138, 88, _tint(_gold, .38), .84);
    oval(0, 69, 121, 28, _tint(ink, .54));
    oval(0, 69, 121, 28, _tint(_brass, .62), .94);
    sides(() => at(64, 63, () => sprig(size: 1.09), angle: -12));
    at(0, 62, () {
      glow(0, 4, 100, 15, _gold, .48);
      book(reading: true);
    }, scale: 1.18);
    bloom(0, 84, .61, _vermilion, count: 7, delay: .28);
  }
}
