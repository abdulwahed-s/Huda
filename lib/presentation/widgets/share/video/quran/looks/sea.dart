import 'dart:async';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../quran_page.dart';
import 'sea_water.dart';

/// The sea at sunset. A small wave breaks on the sand as the film begins, and
/// another when the reciter has finished.
class SeaPage extends QuranPage {
  SeaPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xe8c48a,
          gleam: 0xffe9bd,
          ink: 0xfff7e8,
          accent: 0xffd9a0,
          sheet: [0x2a4a6b, 0x1d3655, 0x142840],
          night: true,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0xfffaf0,
    lit: 0xffdf9e,
    glow: 0xffc987,
    second: 0xfff8ec,
    shadow: 16,
    shadowColor: 0x15304f,
  );
  @override
  (double, double) get room => (78, 584);
  @override
  double get margin => 8;
  @override
  double get smallest => 46;
  @override
  int? footInk(double y) => y > 545 ? 0x3a2447 : null;

  static const _horizon = SeaWater.horizon;
  static const _sunX = SeaWater.sunX, _sunY = SeaWater.sunY;

  /// From one wave to the next: about 6.6 seconds, and so that one breaks
  /// just after the voice.
  late final double _beat = () {
    final all = clipsEnd + .3 - SeaWater.firstBreak;
    return all / max(1, (all / 6.6).round());
  }();

  // ------------------------------------------------------------- the water

  /// The water is worked out picture by picture, many at once and a little
  /// ahead of the film.
  static const _rate = 30, _batch = 12;
  final _ahead = <int, Future<List<SeaPicture>>>{};
  SeaPicture? _sea;

  int _number(double time) => (time * _rate).round();

  Future<List<SeaPicture>> _work(int from, int count) => SeaWater.at(
    [for (int i = 0; i < count; i++) (from + i) / _rate],
    beat: _beat,
    fine: bakeQuality > .6,
  );

  @override
  Future<void> ensure(double time) async {
    await super.ensure(time);
    final i = _number(time), first = i ~/ _batch;
    if (_sea == null) {
      // One picture is enough to show it.
      _sea = (await _work(i, 1)).single;
      return;
    }
    final last = (_number(duration) / _batch).floor();
    _ahead.removeWhere((batch, _) => batch < first || batch > first + 2);
    for (int batch = first; batch <= min(last, first + 2); batch++) {
      _ahead[batch] ??= _work(batch * _batch, _batch);
    }
    _sea = (await _ahead[first]!)[i % _batch];
  }

  @override
  void disposeLayers() {
    super.disposeLayers();
    _ahead.clear();
    _sea = null;
  }

  // ------------------------------------------------------------ the picture

  @override
  Future<void> prepareWorld() => Future.wait([
    bakePixels(this, 'sky', box(0, 0, 540, _horizon + 4), 1, 41, _sky),
    bakePixels(this, 'cloud', box(-60, 90, 660, 540), 1, 41, _cloud()),
    // Two seamless foams: lace that has opened, and froth just after a break.
    bakePixels(this, 'lace', box(0, 0, 512, 512), _fineLace, 41, _lace()),
    bakePixels(this, 'froth', box(0, 0, 512, 512), 1, 41, _froth()),
    bakePixels(this, 'grit', box(0, 800, 540, 160), 1.5, 41, _grit()),
    ensure(0),
  ]);

  static const _fineLace = 1.5;

  /// The sky, with the glow of the sun.
  static (Rgb, double) _sky(Noise n, double x, double y) {
    final dx = x - _sunX, dy = (y - _sunY) * 1.25;
    final d = sqrt(dx * dx + dy * dy);
    return (
      SeaSky.at(_horizon - y)
          .screen(const Rgb(1, .78, .47), .78 * exp(-d / 58))
          .screen(const Rgb(1, .62, .42), .36 * exp(-d / 170)),
      1,
    );
  }

  /// Long, flat bands low in the sky, and a breath of cirrus higher up.
  static PixelField _cloud() {
    final m = Noise(7);
    final far = (Rgb.hex(0x8a6d8c), Rgb.hex(0xf0a78f));
    final near = (Rgb.hex(0xb06f77), Rgb.hex(0xffdfa6));
    return (n, x, y) {
      final up = _horizon - y, warp = m.fbm(x * .006, y * .012, 3) * 60;
      double band(double down) =>
          n.fbm(x * .0068 + 3, (y + down + warp * .35) * .034, 6, .52);
      final here = band(0);
      // None behind the middle of the sky, where the last lines stand.
      final side = smooth(150, 262, (x - 270).abs());
      final low =
          smooth(.52, .74, here) *
          smooth(6, 30, up) *
          (1 - smooth(mix(26, 120, side), mix(62, 235, side), up));
      final high =
          smooth(
            .54,
            .86,
            n.fbm(x * .0052 + y * .004 + 40, (y + warp) * .014, 6, .55),
          ) *
          smooth(150, 260, up) *
          (1 - smooth(400, 500, up)) *
          .34;
      final a = clamp(low * .86 + high);
      if (a < .004) return (const Rgb(1, 1, 1), 0);
      // The side that faces the sun is lit; thick middles fall into mauve.
      final lit = clamp(.5 + (low > 0 ? (here - band(7)) * 7 : .2));
      final by = exp(-((x - _sunX).abs() + (y - _sunY).abs() * 1.2) / 210);
      return (
        far.$1
            .mix(near.$1, by)
            .mix(far.$2.mix(near.$2, by), lit)
            .mix(SeaSky.at(up + 60), smooth(110, 300, up) * .35),
        a,
      );
    };
  }

  static PixelField _lace() {
    final m = Noise(7);
    return (n, x, y) {
      final u = x / 512, v = y / 512;
      final wx = u * 27 + m.tile(u * 11, v * 11, 11, 3) * 2.6;
      final wy = v * 27 + m.tile(u * 11 + 4, v * 11 + 7, 11, 3) * 2.6;
      final (a, b) = n.cells(wx, wy, 27);
      final (c, d) = n.cells(wx * 3 + 5, wy * 3, 81);
      final thick = m.tile(u * 8 + 3, v * 8, 8, 3);
      final w = mix(.02, .66, smooth(.36, .68, thick));
      final web = 1 - smooth(w * .5, w + .07, b - a);
      final fine = 1 - smooth(.04, .34, d - c);
      return (
        const Rgb(1, 1, 1),
        web * (.60 + .40 * fine) + fine * .26 * smooth(.42, .6, thick),
      );
    };
  }

  static PixelField _froth() {
    final m = Noise(7);
    return (n, x, y) {
      final u = x / 512, v = y / 512;
      final (a, _) = n.cells(
        u * 60 + m.tile(u * 20, v * 20, 20, 2) * 2,
        v * 60,
        60,
      );
      final body = smooth(.30, .56, m.tile(u * 14, v * 14, 14));
      final tone = .74 + .26 * smooth(.62, .1, a);
      return (Rgb(tone, tone * .985, tone * .985), body * (.80 + .2 * tone));
    };
  }

  static PixelField _grit() {
    final m = Noise(7);
    return (n, x, y) {
      final v =
          m.fbm(x * .02, y * .07, 4) - .5 + (n.at(x * .9, y * 1.3) - .5) / 2;
      return (
        v > 0 ? const Rgb(1, .86, .74) : const Rgb(.10, .09, .2),
        v.abs() * .26 * smooth(802, 870, y),
      );
    };
  }

  /// A foam that repeats, [scale] pixels to a unit of it.
  Shader _repeated(String id, double scale) => memo(
    ('repeated', id),
    () => ImageShader(
      layers[id]!,
      TileMode.repeated,
      TileMode.repeated,
      Float64List(16)
        ..[0] = 1 / scale
        ..[5] = 1 / scale
        ..[10] = 1
        ..[15] = 1,
      filterQuality: FilterQuality.medium,
    ),
  );

  @override
  void paintWorld() {
    layer('sky');
    group(() {
      c.clipRect(box(0, 0, 540, _horizon + 2));
      c.translate(6 - glide(.55, 60), 0);
      layer('cloud');
    });
    dot(
      _sunX,
      _sunY,
      52,
      radial(_sunX, _sunY, 52, [0xfff0bd, 0xffd38b, 0xffb877], [.62, .26, 0]),
    );
    dot(
      _sunX,
      _sunY,
      17.5,
      grad(0, _sunY - 18, 0, _sunY + 18, [0xfffbe2, 0xffe9ad]),
    );
    _sand();
    _sea!.water.draw(c);
    _sea!.rolls.forEach(_roll);
  }

  void _sand() {
    rect(
      0,
      _horizon - 1,
      540,
      400,
      grad(0, _horizon, 0, 770, [0xf0a57f, 0x3a5674, 0x234a62]),
    );
    rect(
      0,
      730,
      540,
      236,
      grad(
        0,
        730,
        0,
        960,
        [0x9d7382, 0xa87a88, 0x8b6c85, 0x5f5577, 0x4a4467],
        [0, .3, .52, .78, 1],
        [0, 1, 1, 1, 1],
      ),
    );
    group(() {
      c.clipRect(box(0, 772, 540, 194));
      c.translate(_sunX - 4, 824);
      c.scale(1, 2.2);
      dot(
        0,
        0,
        118,
        radial(0, 0, 118, [0xffc890, 0xf6a77f, 0xe59a80], [.5, .16, 0]),
      );
    });
    layer('grit');
  }

  void _roll(SeaRoll roll) {
    final front = roll.front;
    if (roll.wave case final wave?) {
      wave.draw(c);
      final lip = Path()..moveTo(SeaWater.column(0), front[0]);
      for (int q = 1; q < front.length; q++) {
        lip.lineTo(SeaWater.column(q), front[q]);
      }
      path(
        lip,
        grad(
          0,
          0,
          540,
          0,
          [0xeab8a4, 0xf7cdaa, 0xffe6b8, 0xf2c0a4],
          [0, .4, _sunX / 540, 1],
        ),
        1,
        .6 * roll.rise,
      );
    }
    roll.sheet?.draw(c);
    roll.lace?.draw(c, _repeated('lace', _fineLace));
    roll.froth?.draw(c, _repeated('froth', 1));
    if (roll.age < 1) return;
    // The edge: a bright bead of foam over its own small shadow.
    final edge = Path()..moveTo(SeaWater.column(0), front[0] - roll.bead[0]);
    for (int q = 1; q < front.length; q++) {
      edge.lineTo(SeaWater.column(q), front[q] - roll.bead[q]);
    }
    for (int q = front.length - 1; q >= 0; q--) {
      edge.lineTo(SeaWater.column(q), front[q] + roll.bead[q] * .4);
    }
    edge.close();
    final a = smooth(1, 1.3, roll.age) * (1 - smooth(2.2, 3, roll.age));
    path(edge.shift(p(0, 2.6)), 0x2b2548, 0, .28 * a);
    path(edge, 0xfff3e6, 0, .9 * a * (1 - .4 * smooth(1.2, 2.7, roll.age)));
  }
}
