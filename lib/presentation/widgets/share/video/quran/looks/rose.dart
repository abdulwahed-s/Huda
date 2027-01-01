import 'dart:async';
import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/solid.dart';
import '../quran_page.dart';
import 'rose_flower.dart';

/// One rose in a morning garden. Every petal is a curved surface, lit and
/// shaded, and the flower opens slowly while the ayat are recited.
class RosePage extends QuranPage {
  RosePage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb98a4a,
          gleam: 0xfff0cf,
          ink: 0x4a1f33,
          accent: 0x9c2f4c,
          sheet: [0xfff6ec, 0xf9e4da, 0xe9c4bb],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x43182c,
    lit: 0xb02a52,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x6d4050,
  );
  @override
  (double, double) get room => (96, 548);
  @override
  double get margin => 8;

  static const _x = 286.0, _y = 772.0, _size = 196.0;

  // -------------------------------------------------------------- the flower

  /// The flower is worked out at this many moments of its opening. Between two
  /// of them one picture turns into the next, both drawn as large as the flower
  /// is then, so that its petals never double.
  late final int _moments = bakeQuality > .9 ? 48 : 24;

  /// How far the rose has opened, in moments.
  double _opened(double time) =>
      (_moments - 1) * out(u(0, duration - .5, time) * .9);
  double _open(int moment) => mix(.52, .97, moment / (_moments - 1));

  final _pictures = <int, _Bloom>{};

  /// The pictures around [time] are needed; the next ones are begun early.
  @override
  Future<void> ensure(double time) async {
    await super.ensure(time);
    final from = _opened(time).floor(), to = min(_moments - 1, from + 1);
    _pictures.removeWhere((moment, bloom) {
      final gone = moment < from || moment > from + 4;
      if (gone) bloom.dispose();
      return gone;
    });
    for (int i = from; i <= min(_moments - 1, from + 3); i++) {
      _pictures[i] ??= _Bloom(pictureRose(_open(i), 2 * bakeQuality));
    }
    await _pictures[from]!.ready;
    await _pictures[to]!.ready;
  }

  @override
  void disposeLayers() {
    super.disposeLayers();
    for (final bloom in _pictures.values) {
      bloom.dispose();
    }
    _pictures.clear();
  }

  void _flower() {
    final at = _opened(t), i = at.floor(), f = at - i;
    final a = _pictures[i]!, b = _pictures[min(_moments - 1, i + 1)]!;
    final size = mix(a.size, b.size, f);
    void draw(_Bloom bloom, double strong, [BlendMode? blend]) => place(
      _x,
      _y,
      size / bloom.size,
      0,
      () => c.drawImageRect(
        bloom.image,
        box(0, 0, bloom.image.width * 1.0, bloom.image.height * 1.0),
        box(roseArea.left, roseArea.top, roseArea.width, roseArea.height),
        brush(0xffffff, 0, strong)
          ..filterQuality = FilterQuality.medium
          ..blendMode = blend ?? BlendMode.srcOver,
      ),
    );
    if (f < .004) {
      draw(a, 1);
    } else {
      // The two add up to exactly one flower, at its rims too.
      group(() {
        c.saveLayer(box(_x - 260, _y - 250, 520, 460), Paint());
        draw(a, 1 - f);
        draw(b, f, BlendMode.plus);
        c.restore();
      });
    }
    for (final (k, (_, _, _, z, lean)) in roseDew.indexed) {
      final (ax, ay) = a.dew[k];
      final (bx, by) = b.dew[k];
      _drop(_x + mix(ax, bx, f), _y + mix(ay, by, f), z, lean);
    }
  }

  // --------------------------------------------------------------- the garden

  @override
  Future<void> prepareWorld() => Future.wait([
    bakePixels(this, 'garden', box(0, 0, 540, 960), .5, 23, _garden()),
    // Far leaves are small pictures, so they fall out of focus.
    _bakeLeaves('far', .42),
    _bakeLeaves('leaves', 2 * bakeQuality),
    ensure(0),
  ]);

  static PixelField _garden() {
    final r = Random(4);
    final discs = [
      for (int i = 0; i < 74; i++)
        () {
          final y = mix(420, 1000, pow(r.nextDouble(), .8).toDouble());
          return (
            r.nextDouble() * 620 - 40,
            y,
            mix(14, 58, r.nextDouble()) * mix(.7, 1.15, y / 960),
            r.nextInt(10),
            mix(.05, .30, r.nextDouble()),
          );
        }(),
    ];
    final base = Ramp(const [
      (0, 0xfff7ea),
      (.20, 0xfef0e0),
      (.42, 0xf9e4d2),
      (.56, 0xe9dcc0),
      (.68, 0xbfc79c),
      (.80, 0x8aa476),
      (.91, 0x5f8058),
      (1.0, 0x3f6146),
    ]);
    final shrub = Rgb.hex(0x476b4a), pink = Rgb.hex(0xf3b9b6);
    final lights = [
      for (final k in const [0xffe9bd, 0xfff3d2, 0xe6efb4, 0xffd9c4, 0xf6bdbd])
        Rgb.hex(k),
    ];
    return (n, x, y) {
      final warp = n.fbm(x * .004, y * .004, 3) - .5;
      Rgb v = base.read(clamp(y / 960 + warp * .22 * smooth(300, 620, y)));
      // Soft masses of shrub far out of focus.
      final m = n.fbm(x * .0075 + 8, y * .0075, 3);
      v = v
          .mix(shrub, smooth(.50, .72, m) * smooth(520, 800, y) * .55)
          .mix(
            pink,
            smooth(.58, .74, n.fbm(x * .010 + 40, y * .010, 2)) *
                smooth(520, 640, y) *
                (1 - smooth(780, 900, y)) *
                .55,
          );
      for (final (dx, dy, dr, k, a) in discs) {
        final d = sqrt((x - dx) * (x - dx) + (y - dy) * (y - dy)) / dr;
        if (d > 1.12) continue;
        final on = (1 - smooth(.90, 1.10, d)) * (.72 + .28 * smooth(.55, 1, d));
        v = v.screen(lights[k % 5], on * a);
      }
      // Morning light from the upper left.
      final ray =
          exp(-pow(((x - 60) + y * .10) / 330, 2)) * (1 - smooth(300, 900, y));
      v = v.screen(const Rgb(1, .95, .82), ray * .28);
      final far = sqrt(pow((x - 270) / 380, 2) + pow((y - 470) / 640, 2));
      return (v * (1 - smooth(.55, 1.25, far) * .16 * smooth(420, 900, y)), 1);
    };
  }

  /// x, y, angle, length, tilt, shade, warm, fresh, width, seed.
  static const _far = [
    (-.45, -.62, 196.0, 1.30, .1, .60, .0, .0, .33, 11),
    (.55, -.55, -14.0, 1.35, .1, .62, .0, .0, .33, 12),
    (-.30, -.20, 160.0, 1.45, .1, .70, .0, .05, .33, 13),
    (.40, -.15, 27.0, 1.40, .1, .72, .0, .05, .33, 14),
    (-.3, -.8, 238.0, 1.2, .3, .5, .0, .0, .33, 15),
    (.4, -.8, -50.0, 1.2, .3, .5, .0, .0, .33, 16),
    (.05, -.7, 268.0, 1.2, .4, .46, .0, .0, .33, 17),
  ];
  static const _near = [
    (.02, -.36, 264.0, 1.10, .5, .66, .0, .0, .36, 7),
    (.10, -.26, -42.0, 1.42, .45, .82, .0, .0, .33, 8),
    (-.10, -.26, 219.0, 1.40, .45, .84, .4, .0, .33, 1),
    (-.22, -.18, 184.0, 1.52, .32, 1.0, .3, .0, .33, 3),
    (.28, -.16, 2.0, 1.44, .30, 1.02, .5, .0, .33, 4),
  ];

  static const _leafArea = (
    left: -80.0,
    top: 420.0,
    width: 700.0,
    height: 580.0,
  );

  static (Uint8List, int, int) _leaves(bool far, double res) {
    final eye = Eye(.62, 0);
    final sun = (eye.right * -.58 + eye.up * .66 + eye.to * .48).unit;
    return paintSolids(
      [
        for (final (
              i,
              (x, y, angle, long, tilt, shade, warm, fresh, wide, seed),
            )
            in (far ? _far : _near).indexed)
          () {
            final a = angle * pi / 180;
            final leaf = leafPatch(
              from: eye.right * x + eye.up * y,
              along:
                  (eye.right * cos(a) + eye.up * sin(a) + eye.to * tilt).unit,
              up: (eye.up * .55 + eye.to * .85).unit,
              length: long,
              wide: wide * long,
              seed: seed,
            );
            lightLeaf(leaf, eye, sun, shade: shade, warm: warm, fresh: fresh);
            return leaf..lift = i * 10;
          }(),
      ],
      eye,
      _leafArea,
      _x,
      _y,
      _size,
      res,
    );
  }

  Future<void> _bakeLeaves(String id, double res) async {
    final far = id == 'far';
    final (px, w, h) = await Isolate.run(() => _leaves(far, res));
    keep(
      id,
      box(_leafArea.left, _leafArea.top, _leafArea.width, _leafArea.height),
      await imageOf(px, w, h),
    );
  }

  /// One drop of dew: it bends the light, so its far side is the bright one.
  void _drop(double x, double y, double r, double lean, {bool leaf = false}) {
    final dark = leaf ? 0x173a22 : 0xa83559,
        bright = leaf ? 0xdff0b4 : 0xffe9e6;
    place(x, y, 1, lean, () {
      oval(r * .28, r * .55, r * 1.05, r * .8, dark, 0, .34);
      oval(
        0,
        0,
        r,
        r * .84,
        grad(
          -r * .5,
          -r * .7,
          r * .5,
          r * .8,
          [dark, blend(dark, bright, .45), bright],
          const [0, .5, 1],
          const [.62, .42, .95],
        ),
      );
      oval(0, 0, r, r * .84, bright, .5, .5);
      oval(-r * .34, -r * .34, r * .24, r * .17, 0xffffff, 0, .96);
      oval(r * .30, r * .36, r * .34, r * .18, 0xffffff, 0, .5);
    });
  }

  static const _leafDew = [
    (112.0, 786.0, 5.4, .2),
    (87.0, 801.0, 3.2, .1),
    (463.0, 781.0, 6.0, -.2),
    (437.0, 798.0, 3.4, 0.0),
    (482.0, 797.0, 2.6, 0.0),
    (171.0, 868.0, 4.2, .3),
    (404.0, 880.0, 4.6, -.3),
  ];

  @override
  void paintWorld() {
    layer('garden');
    group(() {
      c.translate(_x, 1040);
      c.rotate(drift(1, 1.2) * .0065);
      c.translate(-_x, -1040);
      group(() {
        c.translate(drift(3) * 1.4, 0);
        layer('far');
      });
      place(
        _x,
        _y + 92,
        1,
        0,
        () => dot(
          0,
          0,
          170,
          radial(0, 0, 170, [0x173322, 0x173322, 0x173322], [.96, .72, 0]),
        ),
        .8,
      );
      layer('leaves');
      // The flower rests on its leaves.
      const under = 0x12291a;
      place(
        _x,
        _y + 40,
        1,
        0,
        () => dot(
          0,
          0,
          215,
          radial(0, 0, 215, [under, under, under, under], [.62, .5, .2, 0]),
        ),
        .62,
      );
      group(() {
        c.translate(_x, _y);
        c.rotate(drift(2) * .010);
        c.translate(-_x, -_y);
        _flower();
      });
      for (final (x, y, r, a) in _leafDew) {
        _drop(x, y, r, a, leaf: true);
      }
    });
  }
}

/// One picture of the flower, from the moment it is asked for.
class _Bloom {
  _Bloom(Future<RosePicture> made) {
    ready = () async {
      final v = await made;
      if (_gone) return;
      final image = await imageOf(v.pixels, v.width, v.height);
      if (_gone) return image.dispose();
      _image = image;
      size = v.size;
      dew = v.dew;
    }();
  }
  late final Future<void> ready;
  ui.Image? _image;
  ui.Image get image => _image!;
  late final double size;
  late final List<(double, double)> dew;
  bool _gone = false;

  void dispose() {
    _gone = true;
    _image?.dispose();
    _image = null;
  }
}
