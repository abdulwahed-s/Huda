import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Home from Hajj: as in the villages of Egypt, the wall round the pilgrim's
/// door is painted for the return: the Kaaba, the ship, the plane, palms and
/// flowers, stroke after stroke. On the roof the two white cloths are drying.
class MuralPage extends CardPage {
  MuralPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb07a34,
          gleam: 0xfff0c8,
          ink: 0x1e3a56,
          accent: 0xb0421c,
          sheet: [0xf7f2e4, 0xd9e6ea, 0x93bccd],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1b3650,
    lit: 0xb53c12,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x3a526a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x1d3852, second: 0x47607a, accent: 0xb03e14);
  @override
  (double, double) get coverRoom => (48, 380);
  @override
  (double, double) get ayahRoom => (42, 540);
  @override
  (double, double) get letterRoom => (40, 540);
  @override
  double get coverSize => 112;
  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 156, rise), 150, back);
  static const _roof = 520.0, _foot = 902.0;
  static double _soft(double x, double y) =>
      smooth(20, 160, y) * (1 - smooth(420, 520, y));

  static (Rgb, double) _lime(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .010, y * .012, 5) - .5) * .09 +
            (n.fbm(x * .07, y * .05, 3) - .5) * .05,
        worn =
            smooth(.60, .72, n.fbm(x * .013 + 4, y * .016, 5)) *
            smooth(760, 900, y);
    return (
      Rgb.hex(0xfffaf0)
              .mix(Rgb.hex(0xf1e4cc), smooth(520, 900, y))
              .mix(Rgb.hex(0xcfa67a), worn * .8) *
          (1 + v),
      1,
    );
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -210, 560, 1000), const [
        (0, 0x6fb0d2),
        (.32, 0xa4d0de),
        (.56, 0xd7eae0),
        (.74, 0xfff0ce),
        (1, 0xffe2b0),
      ], seed: 231),
      cloudBank(
        'clouds',
        box(-120, 0, 820, 540),
        seed: 45,
        light: 0xffffff,
        mid: 0xfbf3e6,
        shade: 0xc9d8e0,
        cover: .58,
        size: .0088,
        stretch: 3.2,
        soft: .08,
        sun: (.4, -.7),
        alpha: .85,
        where: _soft,
      ),
      bake('behind', box(-10, 420, 560, 130), _behind, 2),
      bakePixels(
        this,
        'lime',
        box(-10, _roof, 560, _foot - _roof + 6),
        1.4,
        6,
        _lime,
      ),
      bake('house', box(-10, _roof - 30, 560, 620), _house, 2.4),
    ]);
  }

  void _behind() {
    // The neighbours' roofs, a minaret, palms.
    for (final (x, w, h, k) in const [
      (-10.0, 92.0, 46.0, 0xe8cfa6),
      (78.0, 70.0, 34.0, 0xf0dcb8),
      (384.0, 82.0, 40.0, 0xe8cfa6),
      (462.0, 100.0, 52.0, 0xf0dcb8),
    ]) {
      rect(
        x,
        540 - h,
        w,
        h,
        grad(x, 0, x + w, 0, [
          blend(k, 0xffffff, .3),
          k,
          blend(k, 0x9a7450, .25),
        ]),
      );
      for (int i = 0; i < 2; i++) {
        rect(x + 16 + i * 30, 540 - h + 12, 8, 13, 0x6f8a98);
      }
    }
    rect(480, 446, 16, 60, grad(480, 0, 496, 0, const [0xfff6e2, 0xd0b088]));
    rect(476, 470, 24, 5, 0xc9a478);
    path('M 478 446 Q 480 434 488 426 Q 496 434 498 446 Z', 0x5fa090);
    for (final (x, h) in const [(54.0, 84.0), (430.0, 72.0)]) {
      path(
        'M $x 540 Q ${x + 3} ${540 - h * .5} ${x + 1} ${540 - h}',
        0x8a6a48,
        4,
      );
      for (int k = 0; k < 9; k++) {
        blade(
          x + 1,
          540 - h,
          30,
          -2.3 + k * .575,
          dark: 0x3f7a50,
          hi: 0xb9d08a,
          wide: .6,
        );
      }
    }
  }

  void _house() {
    // The roof's edge, with little steps.
    for (double x = -4; x < 552; x += 34) {
      path(
        'M $x ${_roof + 2} L $x ${_roof - 9} L ${x + 8} ${_roof - 9} L ${x + 8} ${_roof - 18} L ${x + 20} ${_roof - 18} L ${x + 20} ${_roof - 9} L ${x + 28} ${_roof - 9} L ${x + 28} ${_roof + 2} Z',
        grad(x, 0, x + 28, 0, const [0xffffff, 0xe3d0ae]),
      );
    }
    rect(
      -10,
      _roof - 1,
      560,
      9,
      grad(0, _roof - 1, 0, _roof + 8, const [0xffffff, 0xd9c39c]),
    );
    rect(
      -10,
      _roof + 8,
      560,
      12,
      grad(
        0,
        _roof + 8,
        0,
        _roof + 20,
        const [0x8a6a48, 0x8a6a48],
        null,
        const [.28, 0],
      ),
    );
    // The door: two leaves of old blue wood under an arch.
    path(
      'M 204 $_foot L 204 704 C 204 662 236 640 270 632 C 304 640 336 662 336 704 L 336 $_foot Z',
      0xe6cfa4,
    );
    path(
      'M 214 $_foot L 214 706 C 214 670 242 650 270 643 C 298 650 326 670 326 706 L 326 $_foot Z',
      grad(214, 0, 326, 0, const [0x3f8fa8, 0x2f7690, 0x1f566e]),
    );
    mask(
      d(
        'M 214 $_foot L 214 706 C 214 670 242 650 270 643 C 298 650 326 670 326 706 L 326 $_foot Z',
      ),
      () {
        for (double y = 712; y < _foot; y += 62) {
          for (final x in const [221.0, 275.0]) {
            rule(x, y, 44, 54, 0xbfe0e4, 1.6, .7);
            rule(x + 3, y + 3, 44, 54, 0x123a4e, 1.4, .5);
            place(x + 22, y + 27, 1, 0, () {
              path(star(15, 8, .62), 0x4fa3b8);
              path(star(15, 8, .62), 0xe3f2ee, 1.1, .8);
              path(star(6, 8, .6), 0xf0c04c);
            });
          }
        }
        line(270, 640, 270, _foot, 0x123a4e, 2.4, .8);
        rect(
          214,
          640,
          112,
          34,
          grad(
            0,
            640,
            0,
            690,
            const [0x123a4e, 0x123a4e],
            null,
            const [.45, 0],
          ),
        );
      },
    );
    for (final x in const [260.0, 280.0]) {
      dot(x, 800, 5.4, radial(x - 1, 798, 7, const [0xfff0c0, 0xb07a34]));
      oval(x, 808, 5, 7, 0xb07a34, 1.8);
    }
    // The step and the street.
    rect(
      -10,
      _foot,
      560,
      210,
      grad(0, _foot, 0, 1010, const [0xead2a6, 0xd0ac7c]),
    );
    rect(
      192,
      _foot - 5,
      156,
      15,
      grad(0, _foot - 5, 0, _foot + 10, const [0xfff6e2, 0xc9ae84]),
    );
    rect(
      -10,
      _foot,
      560,
      11,
      grad(
        0,
        _foot,
        0,
        _foot + 11,
        const [0x7a5a3c, 0x7a5a3c],
        null,
        const [.35, 0],
      ),
    );
    final r = Random(9);
    for (int i = 0; i < 160; i++) {
      final x = r.nextDouble() * 560 - 10,
          y = _foot + 12 + r.nextDouble() * 180;
      oval(
        x,
        y,
        1.5 + r.nextDouble() * 4,
        .7 + r.nextDouble() * 1.4,
        i.isEven ? 0xfff2d4 : 0xa8845a,
        0,
        .5,
      );
    }
    for (final (x, w, k) in const [
      (168.0, 24.0, 0xc0623a),
      (372.0, 24.0, 0xc0623a),
    ]) {
      shade(x + 3, _foot + 12, w * 2.4, 11, .35, 4, 0x5a3c24);
      path(
        'M ${x - w * .8} ${_foot - 24} L ${x + w * .8} ${_foot - 24} L ${x + w * .58} ${_foot + 11} L ${x - w * .58} ${_foot + 11} Z',
        grad(x - w, 0, x + w, 0, [
          blend(k, 0xffffff, .3),
          k,
          blend(k, 0x20140c, .35),
        ]),
      );
      for (int i = 0; i < 18; i++) {
        blade(
          x + (r.nextDouble() - .5) * 24,
          _foot - 22,
          26 + r.nextDouble() * 24,
          (r.nextDouble() - .5) * 2.0,
          dark: 0x3f7a4c,
          hi: 0xb8d488,
          wide: 1.1,
        );
      }
      for (int i = 0; i < 9; i++) {
        blossom(
          x + (r.nextDouble() - .5) * 46,
          _foot - 40 - r.nextDouble() * 26,
          8,
          i * 1.0,
          turn: .85,
          k: const [0xd8405c, 0xff98a4, 0xffe0e0],
        );
      }
    }
  }

  // -------------------------------------------------------------- the mural

  /// What the brush paints, in its order: shape, colour, width (0 fills it).
  static final List<(Path, int, double)> _strokes = () {
    final out = <(Path, int, double)>[];
    void s(String f, int k, [double w = 0]) => out.add((d(f), k, w));
    void ring(double x, double y, double r, int k, [double w = 0]) => out.add((
      Path()..addOval(Rect.fromCircle(center: p(x, y), radius: r)),
      k,
      w,
    ));
    const blue = 0x2a6f9c,
        red = 0xc9452c,
        green = 0x3f8f58,
        gold = 0xe2a02c,
        black = 0x2a2c34;
    // Palms and flowers underneath.
    for (final x in const [52.0, 136.0, 404.0, 492.0]) {
      s('M $x 884 C ${x + 4} 866 ${x - 2} 846 $x 830', 0x9a6a3c, 5);
      for (int i = 0; i < 7; i++) {
        final a = -pi + .1 + i * (pi - .2) / 6;
        s(
          'M $x 830 Q ${x + cos(a) * 14} ${830 + sin(a) * 20 - 5} ${x + cos(a) * 28} ${830 + sin(a) * 19 + 7}',
          green,
          4.4,
        );
      }
    }
    for (final x in const [94.0, 448.0]) {
      s('M $x 884 L $x 850', green, 3.4);
      for (int i = 0; i < 6; i++) {
        ring(x + cos(i * pi / 3) * 9, 842 + sin(i * pi / 3) * 9, 5.6, red);
      }
      ring(x, 842, 5, gold);
      s(
        'M $x 872 C ${x - 14} 868 ${x - 16} 858 ${x - 18} 854 C ${x - 6} 856 ${x - 2} 862 $x 872 Z',
        green,
      );
      s(
        'M $x 872 C ${x + 14} 868 ${x + 16} 858 ${x + 18} 854 C ${x + 6} 856 ${x + 2} 862 $x 872 Z',
        green,
      );
    }
    // A band along the foot of the wall.
    s('M 8 890 L 176 890 M 364 890 L 532 890', blue, 5);
    // The frame round the door, in two colours.
    s(
      'M 194 $_foot L 194 702 C 194 654 230 632 270 622 C 310 632 346 654 346 702 L 346 $_foot',
      red,
      5,
    );
    s(
      'M 184 $_foot L 184 700 C 184 646 224 622 270 611 C 316 622 356 646 356 700 L 356 $_foot',
      blue,
      3,
    );
    for (int i = 0; i < 9; i++) {
      final a = pi + .28 + i * (pi - .56) / 8,
          x = 270 + cos(a) * 104,
          y = 700 + sin(a) * 102;
      ring(x, y, 5.4, i.isEven ? gold : green);
    }
    // The Kaaba, on the left.
    s('M 50 700 L 118 700 L 118 772 L 50 772 Z', black);
    s('M 118 700 L 142 690 L 142 758 L 118 772 Z', 0x4a4c56);
    s('M 50 718 L 118 718 L 142 707', gold, 5);
    s('M 74 772 L 74 742 L 90 742 L 90 772 Z', gold);
    s('M 30 782 L 160 782', green, 4);
    // Two minarets beside it.
    s('M 24 782 L 24 676 L 34 676 L 34 782 Z', 0xf0d9a8);
    s('M 24 782 L 24 676 L 34 676 L 34 782 Z', blue, 2.4);
    s('M 21 700 L 37 700 M 21 728 L 37 728', blue, 2.6);
    s('M 22 676 C 22 664 29 658 29 650 C 29 658 36 664 36 676 Z', green);
    s('M 154 782 L 154 676 L 164 676 L 164 782 Z', 0xf0d9a8);
    s('M 154 782 L 154 676 L 164 676 L 164 782 Z', blue, 2.4);
    s('M 151 700 L 167 700 M 151 728 L 167 728', blue, 2.6);
    s('M 152 676 C 152 664 159 658 159 650 C 159 658 166 664 166 676 Z', green);
    // The plane, over it.
    s(
      'M 34 606 C 60 596 116 592 146 594 C 158 595 160 603 148 606 C 118 612 62 614 34 606 Z',
      0xf4f8fa,
    );
    s(
      'M 34 606 C 60 596 116 592 146 594 C 158 595 160 603 148 606 C 118 612 62 614 34 606 Z',
      blue,
      2.6,
    );
    s('M 40 604 L 26 586 L 38 586 L 58 600 Z', red);
    s('M 88 606 L 62 628 L 76 628 L 112 606 Z', red);
    s(
      'M 66 603 L 68 603 M 80 602 L 82 602 M 94 601 L 96 601 M 108 600 L 110 600 M 122 600 L 124 600',
      blue,
      4,
    );
    // The ship, on the right.
    s(
      'M 382 744 L 516 744 C 512 764 500 776 486 778 L 412 778 C 396 776 386 764 382 744 Z',
      red,
    );
    s('M 402 744 L 402 726 L 492 726 L 492 744 Z', 0xf4f8fa);
    s('M 402 744 L 402 726 L 492 726 L 492 744 Z', blue, 2.4);
    s('M 430 726 L 430 702 L 446 702 L 446 726 Z', gold);
    s('M 458 726 L 458 702 L 474 702 L 474 726 Z', gold);
    s('M 430 708 L 446 708 M 458 708 L 474 708', black, 3.4);
    s(
      'M 412 735 L 414 735 M 428 735 L 430 735 M 444 735 L 446 735 M 460 735 L 462 735 M 476 735 L 478 735',
      blue,
      5,
    );
    s(
      'M 370 788 C 380 778 390 778 398 788 C 406 798 416 798 424 788 C 432 778 442 778 450 788 C 458 798 468 798 476 788 C 484 778 494 778 502 788 C 510 798 520 798 528 788',
      blue,
      4.4,
    );
    s(
      'M 376 802 C 386 792 396 792 404 802 C 412 812 422 812 430 802 C 438 792 448 792 456 802 C 464 812 474 812 482 802 C 490 792 500 792 508 802',
      0x5fa3c4,
      3.4,
    );
    // A green dome over it.
    s('M 420 664 C 418 636 434 624 449 612 C 464 624 480 636 478 664 Z', green);
    s('M 410 664 L 488 664 L 488 676 L 410 676 Z', 0xf0d9a8);
    s('M 410 664 L 488 664 L 488 676 L 410 676 Z', blue, 2.4);
    s('M 449 612 L 449 600', gold, 3);
    s('M 502 676 L 502 612 L 511 612 L 511 676 Z', 0xf0d9a8);
    s('M 502 676 L 502 612 L 511 612 L 511 676 Z', blue, 2.4);
    s(
      'M 500 612 C 500 602 506 597 506.500 590 C 507 597 513 602 513 612 Z',
      green,
    );
    // The bands along the top.
    for (int i = 0; i < 7; i++) {
      for (final x0 in const [18.0, 374.0]) {
        final x = x0 + i * 24;
        s(
          'M $x 560 L ${x + 11} 548 L ${x + 22} 560 L ${x + 11} 572 Z',
          i.isEven ? red : gold,
        );
      }
    }
    s('M 10 578 L 194 578 M 366 578 L 532 578 M 10 542 L 532 542', blue, 3);
    return out;
  }();

  static int _rows(Rect b) => max(2, (b.height / 9).ceil());

  /// The same line by line: how long the brush needs for it and for the way
  /// there, where it begins and where it ends.
  static final List<
    ({
      Path shape,
      int k,
      double w,
      double long,
      double way,
      Offset from,
      Offset to,
    })
  >
  _work = () {
    final out =
        <
          ({
            Path shape,
            int k,
            double w,
            double long,
            double way,
            Offset from,
            Offset to,
          })
        >[];
    void add(Path f, int k, double w, double long, Offset from, Offset to) =>
        out.add((
          shape: f,
          k: k,
          w: w,
          long: long,
          way: out.isEmpty ? 0 : 6 + (from - out.last.to).distance * .34,
          from: from,
          to: to,
        ));
    for (final (f, k, w) in _strokes) {
      if (w == 0) {
        final b = f.getBounds(), n = _rows(b);
        add(
          f,
          k,
          0,
          30 + sqrt(b.width * b.height) * .9,
          p(b.left, b.top + .5 * b.height / n),
          p(n.isOdd ? b.right : b.left, b.bottom - .5 * b.height / n),
        );
      } else {
        final all = f.computeMetrics().toList();
        for (final m in all) {
          add(
            all.length == 1 ? f : m.extractPath(0, m.length),
            k,
            w,
            m.length * .62 + 6,
            m.getTangentForOffset(0)!.position,
            m.getTangentForOffset(m.length)!.position,
          );
        }
      }
    }
    return out;
  }();

  /// The way out of the picture when the wall is done.
  static const _out = Offset(640, 470);
  static final double _all = _work.fold(
    150.0,
    (a, one) => a + one.way + one.long,
  );

  /// The wall as the film opens: the brush is on the last line of the frame
  /// round the door.
  static final double _begun = () {
    double at = 0;
    for (final one in _work) {
      at += one.way + one.long;
      if (one.w == 3 && one.long > 200) return (at - one.long * .22) / _all;
    }
    return .3;
  }();

  void _mural(double f) {
    double at = _all * f;
    (Offset, int, double)? brushAt;
    for (final (i, one) in _work.indexed) {
      if (at < one.way) {
        final g = s(at / one.way), last = _work[i - 1];
        brushAt = (
          Offset.lerp(last.to, one.from, g)!,
          blend(last.k, one.k, g),
          sin(pi * g) * min(1, one.way / 30),
        );
        break;
      }
      at -= one.way;
      final g = clamp(at / one.long);
      at -= one.long;
      final (:shape, :k, :w, long: _, way: _, from: _, to: _) = one;
      if (g >= 1) {
        path(shape, k, w, .92);
        continue;
      }
      if (w > 0) {
        final m = shape.computeMetrics().first;
        path(m.extractPath(0, m.length * g), k, w, .92);
        brushAt = (m.getTangentForOffset(m.length * g)!.position, k, 0);
      } else {
        // The brush fills it from side to side.
        final b = shape.getBounds(), rows = _rows(b), row = g * rows;
        group(() {
          c.clipPath(shape);
          for (int j = 0; j < rows; j++) {
            final q = clamp(row - j);
            if (q <= 0 && j > 0) break;
            final y = b.top + (j + .5) * b.height / rows,
                x0 = j.isEven ? b.left : b.right,
                x1 = j.isEven ? b.right : b.left,
                x = mix(x0, x1, q);
            line(x0, y, x, y, k, b.height / rows + 3, .92);
            brushAt = (p(x, y), k, 0);
          }
        });
      }
      break;
    }
    if (brushAt == null && at < 150) {
      final last = _work.last, g = s(clamp(at / 150));
      brushAt = (Offset.lerp(last.to, _out, g)!, last.k, sin(pi / 2 * g));
    }
    if (brushAt case (final q, final k, final up)?) {
      // Only the brush itself; between two lines it is a little off the wall.
      group(() {
        c.translate(q.dx, q.dy - 5 * up);
        c.rotate(-.78 + .10 * sin(t * 3));
        c.drawLine(
          p(8, 10 + 9 * up),
          p(76, 10 + 9 * up),
          brush(0x5a3c24, 6, .18 - .06 * up),
        );
        path('M -3 0 C 2 -7 12 -7 20 -5 L 20 5 C 12 7 2 7 -3 0 Z', k);
        rect(20, -5, 11, 10, grad(0, -5, 0, 5, const [0xf6f8fa, 0x8a97a2]));
        path(
          'M 31 -4 L 84 -2.6 Q 90 0 84 2.6 L 31 4 Z',
          grad(0, -4, 0, 4, const [0xf3cf94, 0xa8713c]),
        );
      });
    }
  }

  /// A white cloth on the line between [x0] and [x1].
  void _cloth(double x0, double x1, double y, double h, double seed) {
    const n = 15;
    double sag(double x) => 5 * sin(pi * (x - 118) / 304);
    double wind(double u, double v) =>
        v *
            v *
            (17 * (.6 + .4 * sin(t * .8 + seed)) +
                8 * sin(t * 1.9 + u * 3 + seed)) +
        v * 5 * sin(t * 2.4 + u * 7 - v * 3 + seed);
    double lift(double u, double v) =>
        v * v * 7 * (.5 + .5 * sin(t * 1.5 + u * 5 + seed));
    for (int i = 0; i < n; i++) {
      final a = i / n, b = (i + 1) / n + .006, f = Path();
      for (int j = 0; j <= 7; j++) {
        final v = j / 7,
            x = mix(x0, x1, a) + wind(a, v),
            yy = y + sag(mix(x0, x1, a)) + h * v - lift(a, v);
        j == 0 ? f.moveTo(x, yy) : f.lineTo(x, yy);
      }
      for (int j = 7; j >= 0; j--) {
        final v = j / 7;
        f.lineTo(
          mix(x0, x1, b) + wind(b, v),
          y + sag(mix(x0, x1, b)) + h * v - lift(b, v),
        );
      }
      f.close();
      final m = .5 + .5 * sin(a * 9 + t * 1.9 + seed),
          k = blend(0xc9d4dc, 0xffffff, .30 + .70 * m);
      path(f, grad(0, y, 0, y + h, [blend(k, 0xffffff, .4), k]));
    }
    for (final x in [x0 + 5, (x0 + x1) / 2, x1 - 5]) {
      rect(x - 1.6, y + sag(x) - 5, 3.2, 11, 0xb07a44);
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      group(() {
        c.translate(t * 2.2 - 50, 0);
        layer('clouds');
      });
    });
    group(() {
      c.translate(0, down);
      layer('behind');
      // Two poles, a line, two cloths.
      for (final x in const [118.0, 422.0]) {
        line(x, _roof, x, 414, 0x8a6a48, 4.4);
        line(x - 1, _roof, x - 1, 414, 0xe6c79c, 1.4);
      }
      path('M 118 417 Q 270 427 422 417', 0x6a5238, 1.4);
      _cloth(140, 252, 417, 66, 0);
      _cloth(276, 400, 417, 74, 1.7);
      layer('lime');
      _mural(mix(_begun, 1, u(.3, duration - 2.0)));
      layer('house');
      rect(
        -10,
        _roof,
        560,
        420,
        radial(430, _roof, 560, const [0xfff2cc, 0xffe6b0], const [.26, 0]),
      );
    });
  }
}
