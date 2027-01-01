import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m7/m7.dart';

/// The wedding garden: a pavilion among roses at the end of the day, lamps
/// lit in pairs, and a bower of climbing roses to stand under.
class WeddingPage extends CardPage {
  WeddingPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xcf9e55,
          gleam: 0xffdda0,
          ink: 0x4a1226,
          accent: 0xa82a48,
          sheet: [0xfff4e6, 0xf9e2cc, 0xdba88f],
          night: false,
        ),
      );

  static const _second = 0x5a3037;

  @override
  WordInk get words => const WordInk(
    ink: 0x451225,
    lit: 0xb4243f,
    glow: 0xfffcec,
    glowAlpha: .9,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x4a1226, second: _second, accent: 0xa32443);
  @override
  (double, double) get coverRoom => (92, 440);
  @override
  (double, double) get ayahRoom => (92, 652);
  @override
  (double, double) get letterRoom => (92, 640);
  @override
  double get coverSize => 128;
  @override
  double get letterWide => 456;

  @override
  FilmNature get nature => around(NatureSound.fountain);

  /// The roses, the fountain and the lamps of the approved wedding card, in
  /// that card's own units.
  late final _roses = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.wedding, '18')),
  );
  static const _zoom = 1.5, _foot = Offset(270, 429);

  double get _down => mix(mix(0, 236, rise), 222, back);

  static double _aroundWords(double x, double y) =>
      smooth(90, 230, y) *
      (1 - smooth(470, 590, y)) *
      smooth(120, 320, (x - 270).abs() + 70);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      _roses.bake(
        'front',
        const Rect.fromLTWH(40, 56, 460, 400),
        _roses.roseGarden,
        3.1,
      ),
      mountains(
        'hills',
        box(-10, 540, 560, 270),
        seed: 18,
        top: 668,
        peaks: const [Peak(60, 34, 120), Peak(480, 44, 120)],
        light: 0xd6dcae,
        mid: 0xa5c4a4,
        shade: 0x74a69a,
        haze: 0xffe4b8,
        rough: 7,
        size: .012,
        sun: 1,
        hazeFrom: 20,
        hazeTo: 130,
      ),
      bake('trees', box(-60, 560, 660, 640), _trees, 2.0),
      bake('pavilion', box(90, 420, 360, 440), _pavilion, 2.6),
      washSky('sky', box(-10, -260, 560, 1080), [
        (0, 0x5fa9a3),
        (.28, 0x93c9b8),
        (.50, 0xcfdfc0),
        (.68, 0xf6e6bf),
        (.82, 0xffd09f),
        (.93, 0xfbae8e),
        (1, 0xf09a86),
      ], seed: 17),
      cloudBank(
        'cloud',
        box(-80, 80, 760, 520),
        seed: 52,
        light: 0xfff6e2,
        mid: 0xffd9bb,
        shade: 0xeaa79a,
        cover: .575,
        size: .0078,
        stretch: 3.6,
        sun: (.2, .9),
        alpha: .8,
        where: _aroundWords,
      ),
      bake('bower', box(-60, -40, 660, 420), _bower, 2.2),
    ]);
  }

  // ---- the pavilion -----------------------------------------------------------

  static const _floor = 796.0, _top = 612.0;
  static const _posts = [146.0, 224.0, 316.0, 394.0];

  /// A pointed arch with a scalloped edge, standing on [y].
  Path _arch(double x, double y, double w, double h, {int foils = 5}) {
    final spring = y - h * .56;
    Offset on(double f) {
      // The left side, from the spring to the point.
      final a = p(x - w / 2, spring),
          b = p(x - w / 2, spring - h * .30),
          q = p(x - w * .20, spring - h * .36),
          z = p(x, y - h);
      final g = 1 - f;
      return a * (g * g * g) +
          b * (3 * g * g * f) +
          q * (3 * g * f * f) +
          z * (f * f * f);
    }

    final out0 = Path()
      ..moveTo(x - w / 2, y)
      ..lineTo(x - w / 2, spring);
    for (int i = 1; i <= foils; i++) {
      final a = on((i - 1) / foils), b = on(i / foils);
      out0.arcToPoint(b, radius: Radius.circular((b - a).distance * .60));
    }
    for (int i = foils - 1; i >= 0; i--) {
      final a = on((i + 1) / foils), b = on(i / foils);
      out0.arcToPoint(
        p(2 * x - b.dx, b.dy),
        radius: Radius.circular((b - a).distance * .60),
      );
    }
    return out0
      ..lineTo(x + w / 2, y)
      ..close();
  }

  void _trees() {
    final r = Random(20);
    // Lawn, warm where the light falls on it.
    rect(
      -60,
      742,
      660,
      460,
      grad(0, 742, 0, 1010, [0xd9cf86, 0xa9b867, 0x6f9a58, 0x35704f]),
    );
    for (int i = 0; i < 2600; i++) {
      final f = r.nextDouble(),
          x = -60 + r.nextDouble() * 660,
          y = 746 + f * 440;
      line(
        x,
        y,
        x + 1.5 - r.nextDouble() * 3,
        y - 2 - r.nextDouble() * (4 + 7 * f),
        i % 3 == 0 ? 0xf3e79c : 0x4d8250,
        .8 + f * .6,
        .34,
      );
    }
    // Petals the wind has left on the grass.
    for (int i = 0; i < 90; i++) {
      final f = r.nextDouble();
      place(
        100 + r.nextDouble() * 340,
        850 + f * 220,
        .5 + f * .4,
        r.nextDouble() * tau,
        () => path(
          'M 0 0 C -5 -4 -9 -9 -5 -13 C 0 -16 6 -12 5 -7 C 4 -3 2 -1 0 0 Z',
          const [0xf6b3b8, 0xffe6dc, 0xe98a98][i % 3],
          0,
          .9,
        ),
      );
    }
    for (int i = 0; i < 22; i++) {
      final x = -30 + i * 28.0 + r.nextDouble() * 12;
      roundTree(
        x,
        752 + r.nextDouble() * 8,
        34 + r.nextDouble() * 20,
        dark: 0x4a8068,
        mid: 0x7eaa72,
        hi: 0xeadf98,
        seed: i,
        wide: 1.25,
        side: 1,
      );
    }
    for (final sx in const [-1.0, 1.0]) {
      for (final (i, (dx, y, h)) in const [
        (238.0, 786.0, 196.0),
        (206.0, 792.0, 150.0),
        (270.0, 800.0, 236.0),
        (178.0, 796.0, 108.0),
      ].indexed) {
        cypress(
          270 + sx * dx,
          y,
          h,
          dark: 0x1d4f47,
          mid: 0x3f7a5c,
          hi: 0xc2c878,
          seed: i + (sx > 0 ? 9 : 0),
          side: 1,
        );
      }
    }
    // Rose hedges to either side of the steps.
    _roses.begin(c, 0);
    for (final sx in const [-1.0, 1.0]) {
      for (int i = 0; i < 7; i++) {
        _roses.bush(
          270 + sx * (146 + i * 25.0),
          812 + 8 * sin(i * 1.7),
          38 + 4 * sin(i * 2.3),
          i.isEven ? 0x2c6a50 : 0x3a7a56,
          flowers: true,
        );
      }
    }
  }

  void _pavilion() {
    final marble = grad(0, _top, 0, _floor, [0xfffcf4, 0xffeedb, 0xf6cdb6]);
    const rose = 0xb4546a, gold0 = 0xc58a3e, bright = 0xffe9b0;
    // Steps.
    for (int i = 0; i < 4; i++) {
      final w = 336 - i * 20.0, y = _floor + 27 - i * 9.0;
      rect(
        270 - w / 2,
        y,
        w,
        9.5,
        grad(0, y, 0, y + 9.5, [0xfffaee, 0xf8d9bf, 0xd19c86]),
      );
      line(270 - w / 2, y + .6, 270 + w / 2, y + .6, 0xffffff, 1.3);
    }
    // The room: evening rose at the top, lamplight at the floor.
    rect(
      140,
      _top - 6,
      260,
      _floor - _top + 6,
      grad(0, _top, 0, _floor, [0x8f3a58, 0xc4657a, 0xf3a78a, 0xffdca4]),
    );
    mask(Path()..addRect(box(140, _top - 6, 260, _floor - _top + 6)), () {
      for (int i = -14; i < 30; i++) {
        line(
          140 + i * 13.0,
          _top,
          140 + i * 13.0 + 190,
          _floor,
          bright,
          .7,
          .16,
        );
        line(
          140 + i * 13.0,
          _floor,
          140 + i * 13.0 + 190,
          _top,
          bright,
          .7,
          .16,
        );
      }
    });
    dot(270, 706, 120, radial(270, 706, 120, [0xfff0c4, 0xffd59a], [.75, 0]));
    // A vase of roses in the middle, a small tree on either side.
    _roses.begin(c, 0);
    path(
      'M 256 $_floor L 284 $_floor L 280 ${_floor - 5} L 274 ${_floor - 9} C 288 ${_floor - 16} 289 ${_floor - 30} 280 ${_floor - 38} L 260 ${_floor - 38} C 251 ${_floor - 30} 252 ${_floor - 16} 266 ${_floor - 9} L 260 ${_floor - 5} Z',
      grad(252, 0, 288, 0, [0xb9783a, 0xffe6a8, 0xd99a4c, 0x8f5528]),
    );
    for (int i = 0; i < 9; i++) {
      _roses.leaf(270, _floor - 40, 27, -1.5 + i * .375, pale: i.isEven);
    }
    for (final (i, (x, y, z)) in const [
      (258.0, 754.0, 8.5),
      (282.0, 754.0, 8.5),
      (270.0, 746.0, 10.0),
      (248.0, 746.0, 7.0),
      (292.0, 746.0, 7.0),
      (262.0, 734.0, 8.0),
      (279.0, 733.0, 8.0),
      (270.0, 757.0, 7.5),
    ].indexed) {
      _roses.bloom(
        x,
        y,
        z,
        i * 1.2,
        variety: i % 4 == 3 ? 4 : 3,
        second: i % 3 == 1,
      );
    }
    for (final x in const [185.0, 355.0]) {
      path(
        'M ${x - 9} $_floor L ${x + 9} $_floor L ${x + 11} ${_floor - 17} L ${x - 11} ${_floor - 17} Z',
        grad(x - 11, 0, x + 11, 0, [0x9c4a5c, 0xe39a94, 0x8a3c52]),
      );
      line(x - 12, _floor - 17, x + 12, _floor - 17, bright, 2);
      line(x, _floor - 17, x, _floor - 40, 0x5a3a2c, 2);
      _roses.bush(x, _floor - 47, 21, 0x3a7a56, flowers: true);
    }
    // Curtains, gathered to every post.
    for (final (l, r0) in const [
      (146.0, 224.0),
      (224.0, 316.0),
      (316.0, 394.0),
    ]) {
      final m = (l + r0) / 2, w = (r0 - l) / 2;
      for (final sx in const [-1.0, 1.0]) {
        double fx(double f) => m + sx * w * f;
        final cloth = Path()
          ..moveTo(fx(1.05), _top)
          ..lineTo(fx(.05), _top)
          ..cubicTo(fx(.10), _top + 62, fx(.62), _top + 88, fx(.80), _top + 112)
          ..cubicTo(fx(.70), _top + 134, fx(.58), _top + 160, fx(.62), _floor)
          ..lineTo(fx(1.05), _floor)
          ..close();
        path(
          cloth,
          grad(fx(.1), _top, fx(1), _floor, [
            0xffe4de,
            0xf7b8bb,
            0xd4748c,
            0xf3aeb0,
          ]),
        );
        for (int i = 0; i < 5; i++) {
          final f = .24 + i * .16;
          path(
            Path()
              ..moveTo(fx(f), _top)
              ..cubicTo(
                fx(f + .06),
                _top + 60,
                fx(.80 + i * .02),
                _top + 86,
                fx(.83 + i * .03),
                _top + 112,
              )
              ..cubicTo(
                fx(.74 + i * .05),
                _top + 136,
                fx(.68 + i * .07),
                _top + 160,
                fx(.68 + i * .07),
                _floor,
              ),
            i.isEven ? 0xb4506c : 0xfff2ea,
            1.1,
            .55,
          );
        }
        path(cloth, 0xfff2e4, 1.1, .8);
        oval(fx(.88), _top + 112, 7, 3, gold0);
        oval(fx(.88), _top + 111.4, 7, 2.2, bright);
      }
    }
    // The hanging lamp.
    line(270, _top, 270, _top + 50, gold0, 1.2);
    path(
      'M 262 ${_top + 58} Q 263 ${_top + 48} 270 ${_top + 46} Q 277 ${_top + 48} 278 ${_top + 58} Z',
      grad(262, 0, 278, 0, [0x9c6430, bright, 0x9c6430]),
    );
    for (int i = -2; i <= 2; i++) {
      dot(270 + i * 5.0, _top + 62 - i.abs() * 1.2, 2, 0xfffbe0);
    }
    // The wall above the arches.
    final wall = Path.combine(
      PathOperation.difference,
      Path()..addRect(box(138, _top, 264, 86)),
      Path()
        ..addPath(_arch(185, _floor, 66, 168), Offset.zero)
        ..addPath(_arch(270, _floor, 80, 176, foils: 6), Offset.zero)
        ..addPath(_arch(355, _floor, 66, 168), Offset.zero),
    );
    path(wall, marble);
    mask(wall, () {
      for (final x in const [146.0, 224.0, 316.0, 394.0]) {
        // A spray of small flowers in every corner.
        place(x, 648, 1, 0, () {
          for (final sx in const [-1.0, 1.0]) {
            path(
              Path()
                ..moveTo(0, 26)
                ..cubicTo(sx * 4, 6, sx * 12, -4, sx * 24, -18),
              gold0,
              1.1,
              .9,
            );
            for (int i = 0; i < 5; i++) {
              final f = .2 + i * .19;
              final q = p(sx * 26 * f * f, 26 - 46 * f);
              place(
                q.dx,
                q.dy,
                .5,
                sx * (.6 + i * .3) + (i.isEven ? .8 : -.8),
                () => path(
                  'M 0 0 C -5 -4 -5 -11 1 -15 C 6 -10 5 -4 0 0 Z',
                  0x7da583,
                ),
              );
            }
            blossom(sx * 21, -14, 5, 0, k: const [rose, 0xf3a7ac, 0xffe9e4]);
          }
          blossom(0, -4, 7, 0, k: const [rose, 0xf3a7ac, 0xffe9e4]);
        });
      }
    });
    for (final (x, w, h, f) in const [
      (185.0, 66.0, 168.0, 5),
      (270.0, 80.0, 176.0, 6),
      (355.0, 66.0, 168.0, 5),
    ]) {
      final a = _arch(x, _floor, w, h, foils: f);
      group(() {
        c.clipRect(box(90, 560, 360, 138));
        path(a, 0x8f4a4a, 3.2, .8);
        path(a, bright, 1.7);
      });
    }
    // Posts.
    for (final x in _posts) {
      const w = 12.0, head = 700.0;
      rect(
        x - w / 2,
        head,
        w,
        _floor - head,
        grad(x - w / 2, 0, x + w / 2, 0, [
          0xc98f7c,
          0xfffaf0,
          0xffecd8,
          0xd49c88,
        ]),
      );
      for (double y = head + 12; y < _floor - 14; y += 7) {
        path(
          Path()
            ..moveTo(x - w / 2, y + 5)
            ..quadraticBezierTo(x, y + 3, x + w / 2, y - 3),
          rose,
          .7,
          .30,
        );
      }
      path(
        'M ${x - 6} $head C ${x - 7} ${head - 8} ${x - 12} ${head - 12} ${x - 13} ${head - 20} L ${x + 13} ${head - 20} C ${x + 12} ${head - 12} ${x + 7} ${head - 8} ${x + 6} $head Z',
        grad(x - 13, 0, x + 13, 0, [0xd49c88, 0xfffaf0, 0xffecd8, 0xc98f7c]),
      );
      for (int i = -2; i <= 2; i++) {
        path(
          Path()
            ..moveTo(x + i * 2.0, head)
            ..quadraticBezierTo(x + i * 2.4, head - 12, x + i * 5.4, head - 19),
          gold0,
          .8,
          .8,
        );
      }
      for (final (y, ww) in const [
        (head, 8.5),
        (head - 20, 14.0),
        (_floor - 3, 11.0),
        (_floor - 9, 9.0),
      ]) {
        rect(
          x - ww,
          y - 1.6,
          ww * 2,
          3.6,
          grad(x - ww, 0, x + ww, 0, [0x9c6430, bright, 0xd09a4e, 0x8a5428]),
        );
      }
    }
    // Eaves: marble, a band of tile, marble, and a crest.
    rect(
      130,
      _top - 8,
      280,
      9,
      grad(0, _top - 8, 0, _top + 1, [0xfffcf2, 0xe9b89e]),
    );
    rect(
      134,
      _top - 25,
      272,
      17,
      grad(134, 0, 406, 0, [0x7e2c48, 0xa63f58, 0xb84c60, 0xa63f58, 0x7e2c48]),
    );
    for (int i = 0; i < 19; i++) {
      final x = 141 + i * 14.33;
      place(x, _top - 16.5, 1, 0, () {
        path(star(i.isEven ? 5.6 : 3.4, 8, .62), bright);
        if (i.isEven) dot(0, 0, 1.6, 0xa63f58);
      });
    }
    line(134, _top - 25, 406, _top - 25, bright, 1.4);
    line(134, _top - 8, 406, _top - 8, bright, 1.4);
    rect(
      124,
      _top - 33,
      292,
      8.4,
      grad(0, _top - 33, 0, _top - 25, [0xffffff, 0xf0c5aa]),
    );
    line(124, _top - 33, 416, _top - 33, 0xffffff, 1.4);
    for (int i = 0; i < 27; i++) {
      place(129.5 + i * 10.8, _top - 33, 1, 0, () {
        path(
          'M -4.6 0 C -5.6 -5 -1.6 -6 0 -10.6 C 1.6 -6 5.6 -5 4.6 0 Z',
          0xfff1dd,
        );
        path(
          'M -4.6 0 C -5.6 -5 -1.6 -6 0 -10.6 C 1.6 -6 5.6 -5 4.6 0',
          gold0,
          .9,
        );
        dot(0, -2.8, 1.2, rose);
      });
    }
    // Two small kiosks and the great dome.
    void dome(double x, double y, double r, int ribs) =>
        place(x, y, r / 52, 0, () {
          const f = 'M -50 0 C -66 -30 -38 -58 0 -88 C 38 -58 66 -30 50 0 Z';
          path(
            f,
            grad(-58, 0, 58, 0, [
              0x8f3a54,
              0xd97c80,
              0xffd8ac,
              0xf2a48c,
              0x983e58,
            ]),
          );
          mask(d(f), () {
            for (int i = -ribs; i <= ribs; i++) {
              final v = i / ribs;
              path(
                Path()
                  ..moveTo(v * 50, 0)
                  ..cubicTo(v * 66, -30, v * 38, -58, 0, -88),
                i.isEven ? bright : 0x8f3a54,
                i.isEven ? 1.5 : .8,
                .8,
              );
            }
            path(d(f), radial(-16, -50, 34, [0xffffff, 0xffffff], [.34, 0]));
          });
          path(f, 0xfff0cc, 1.2);
          line(0, -88, 0, -108, gold0, 2);
          dot(0, -92, 4, bright);
          dot(0, -100, 2.8, bright);
          path(
            'M 0 -116 C -2.4 -110 -2 -106 0 -104 C 2 -106 2.4 -110 0 -116 Z',
            bright,
          );
        });
    for (final x in const [150.0, 390.0]) {
      for (final sx in const [-1.0, 1.0]) {
        rect(
          x + sx * 13 - 2,
          _top - 62,
          4,
          30,
          grad(x + sx * 13 - 2, 0, x + sx * 13 + 2, 0, [0xfffaf0, 0xd49c88]),
        );
      }
      path(
        'M ${x - 11} ${_top - 33} L ${x - 11} ${_top - 50} Q ${x - 10} ${_top - 58} $x ${_top - 61} Q ${x + 10} ${_top - 58} ${x + 11} ${_top - 50} L ${x + 11} ${_top - 33} Z',
        0xffd79a,
        0,
        .75,
      );
      rect(
        x - 19,
        _top - 66,
        38,
        5,
        grad(0, _top - 66, 0, _top - 61, [0xffffff, 0xe9b89e]),
      );
      dome(x, _top - 66, 17, 4);
    }
    rect(
      218,
      _top - 62,
      104,
      29,
      grad(218, 0, 322, 0, [0xe2b29c, 0xfffaf0, 0xffeeda, 0xd9a490]),
    );
    for (int i = 0; i < 9; i++) {
      final x = 226.0 + i * 11;
      path(
        'M ${x - 3.4} ${_top - 36} L ${x - 3.4} ${_top - 48} Q ${x - 3} ${_top - 54} $x ${_top - 57} Q ${x + 3} ${_top - 54} ${x + 3.4} ${_top - 48} L ${x + 3.4} ${_top - 36} Z',
        grad(0, _top - 57, 0, _top - 36, [0xffb45e, 0xfff2bc]),
      );
    }
    rect(
      213,
      _top - 68,
      114,
      6.4,
      grad(213, 0, 327, 0, [0x9c6430, bright, 0xffffff, 0xd09a4e, 0x8a5428]),
    );
    dome(270, _top - 68, 52, 8);
    // Roses along the eaves, gathered over the posts.
    _roses.begin(c, 0);
    for (int j = 0; j < 3; j++) {
      swag(_posts[j], _top + 4, _posts[j + 1], _top + 4, 9, 9, (i, x, y, a) {
        _roses
          ..leaf(x, y, 11, a + (i.isEven ? .9 : 2.2), pale: i % 3 == 0)
          ..bloom(
            x,
            y,
            4.6 + 1.1 * sin(i * 2.4),
            i * .9,
            variety: i % 3 == 1 ? 4 : 3,
            second: i.isEven,
          );
      }, thick: 0);
    }
    for (final x in _posts) {
      for (int i = 0; i < 6; i++) {
        _roses.leaf(x, _top + 4, 17, i * 1.05, pale: i.isEven);
      }
      _roses
        ..bloom(x - 7, _top + 6, 6.5, .4, variety: 3)
        ..bloom(x + 7, _top + 6, 6.5, 1.4, variety: 3, second: true)
        ..bloom(x, _top, 8.4, .9, variety: 3, second: x > 200 && x < 350);
      path(
        'M $x ${_top + 10} C ${x - 6} ${_top + 28} ${x + 5} ${_top + 40} ${x - 3} ${_top + 60}',
        0xf3a7ac,
        2,
        .9,
      );
      path(
        'M $x ${_top + 10} C ${x + 6} ${_top + 24} ${x - 3} ${_top + 36} ${x + 5} ${_top + 50}',
        0xffe4de,
        1.6,
        .9,
      );
    }
  }

  /// Roses climbing in from both corners.
  void _bower() {
    mirror(() {
      _roses.begin(c, 0);
      const stems =
          'M -40 330 C -8 250 -14 160 6 96 C 16 60 46 34 96 20 C 140 8 190 10 236 -14 M 4 110 C -6 70 -14 40 -40 10 M 40 46 C 60 58 84 60 104 54';
      path(stems, 0x3c4a2c, 5);
      path(stems, 0x9a8a4a, 1.4);
      final r = Random(71);
      for (final m in d(stems).computeMetrics()) {
        for (double i = 4; i < m.length; i += 9) {
          final q = m.getTangentForOffset(i)!, side = r.nextBool() ? 1 : -1;
          _roses.leaf(
            q.position.dx,
            q.position.dy,
            rand(r, 20, 34),
            -q.angle + pi / 2 + side * rand(r, .5, 1.5),
            pale: r.nextInt(3) == 0,
            width: 1.15,
          );
        }
      }
      for (final (i, (x, y, z)) in const [
        (8.0, 92.0, 27.0),
        (46.0, 40.0, 24.0),
        (100.0, 22.0, 20.0),
        (-8.0, 160.0, 22.0),
        (2.0, 222.0, 16.0),
        (150.0, 10.0, 15.0),
        (24.0, 62.0, 15.0),
        (74.0, 54.0, 14.0),
        (196.0, 0.0, 12.0),
        (-14.0, 40.0, 24.0),
        (20.0, 8.0, 26.0),
        (70.0, -2.0, 18.0),
        (-6.0, 276.0, 12.0),
      ].indexed) {
        _roses.bloom(
          x,
          y,
          z,
          i * 1.1,
          variety: i % 4 == 3 ? 4 : 3,
          second: i % 3 == 1,
        );
      }
    });
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .52);
      layer('sky');
    });
    dot(
      270,
      600 + down * .9,
      330,
      radial(
        270,
        600 + down * .9,
        330,
        [0xfff4d2, 0xffdba4, 0xffd9a0],
        [.85, .30, 0],
      ),
    );
    beams(270, 640 + down * .9, 620, 0xfff3cf, .11, seed: 4);
    group(() {
      c.translate(-t * 1.2, down * .6);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .9);
      layer('hills');
    });
    group(() {
      c.translate(0, down);
      layer('trees');
      layer('pavilion');
      // The hall inside is lit.
      dot(
        270,
        700,
        104,
        radial(
          270,
          700,
          104,
          [0xffe9b4, 0xffc48a],
          [.34 + .06 * sin(t * .8), 0],
        ),
      );
      dot(270, 674, 22, radial(270, 674, 22, [0xfffbe0, 0xffdf9a], [.85, 0]));
    });
    within(_roses, _zoom, _foot, down, _roses.fountain);
    // Small lights strung from the roses to the roof.
    for (final side in [-1.0, 1.0]) {
      swag(
        270 + side * 290,
        500 + down,
        270 + side * 4,
        444 + down,
        40,
        15,
        (i, x, y, a) {
          final v = .7 + .3 * sin(t * 1.3 + i * 1.9 + side);
          dot(
            x,
            y + 3,
            9,
            radial(x, y + 3, 9, [0xffd98a, 0xffb85a], [.55 * v, 0]),
          );
          dot(x, y + 3, 1.9, 0xfffbe6);
        },
        cord: 0x6d4a35,
        thick: .9,
      );
    }
    within(_roses, _zoom, _foot, down * 1.14, () {
      _roses
        ..layer('front')
        ..lampFlames();
    });
    place(270, -40, 1, .004 * sin(t * .55), () {
      c.translate(-270, 40);
      layer('bower');
    });
  }
}
