import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_shelves.dart';

import 'tree_play.dart';
import 'tree_shape.dart';
import 'tree_sky.dart';

/// How a scene looks around the tree: its theme, the page it stands on and
/// the moon of the Hijri day.
@immutable
class TreeLook {
  const TreeLook({
    required this.tokens,
    required this.dark,
    required this.ratio,
    this.page,
    this.moonDay = 10,
    this.mirror = false,
    this.shade = 0,
    this.shadeTo = .46,
  });
  final HudaTokens tokens;
  final bool dark, mirror;

  /// The screen's pixels per point, so leaves and flowers stay crisp.
  final double ratio;

  /// The page's colour, when the scene ends in the gilt curve.
  final Color? page;
  final int moonDay;

  /// How far the sky deepens at its start, behind words that stand there.
  final double shade, shadeTo;

  Color get top => tokens.pureBlack ? Colors.black : tokens.chromeEnd;

  @override
  bool operator ==(Object other) =>
      other is TreeLook &&
      other.top == top &&
      other.tokens.gilt == tokens.gilt &&
      other.dark == dark &&
      other.mirror == mirror &&
      other.ratio == ratio &&
      other.page == page &&
      other.moonDay == moonDay &&
      other.shade == shade &&
      other.shadeTo == shadeTo;
  @override
  int get hashCode => Object.hash(top, tokens.gilt, dark, mirror, ratio, page, moonDay, shade, shadeTo);
}

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _glow(Canvas c, Offset at, double r, Color k, double a) => c.drawCircle(
  at,
  r,
  Paint()
    ..shader = ui.Gradient.radial(
      at,
      r,
      [k.withValues(alpha: a), k.withValues(alpha: a * .34), k.withValues(alpha: 0)],
      const [0, .42, 1],
    ),
);

/// Fixed places for the stars, clouds, glints and grass, made once.
abstract final class _Sown {
  static List<T> _make<T>(int seed, int n, T Function(math.Random r, int i) one) {
    final r = math.Random(seed);
    return List.generate(n, (i) => one(r, i), growable: false);
  }

  static final stars = _make(5, 420, (r, i) => (r.nextDouble(), math.pow(r.nextDouble(), 1.3) * .78, .35 + r.nextDouble() * .5, .3 + r.nextDouble() * .4, i % 11 == 0));
  static final clouds = _make(9, 20, (r, _) => (60 + r.nextDouble() * 120, .50 + r.nextDouble() * .36, r.nextDouble(), .5 + r.nextDouble() * .5));
  static final glints = _make(35, 1500, (r, _) => (r.nextDouble(), math.pow(r.nextDouble(), 1.5).toDouble(), r.nextDouble()));
  static final grass = _make(21, 1400, (r, i) => (r.nextDouble(), i % 3 == 0 ? 0.0 : math.pow(r.nextDouble(), 1.4).toDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble()));
}

/// Brush strokes sent to the screen as one sheet of triangles, their edges
/// feathered by hand. The tree has over a thousand moving strokes; as paths
/// each frame would cost several times more, and on a Mac they would be
/// drawn without the graphics chip.
class _Mesh {
  static const _most = 48000;
  final _at = Float32List(_most * 2);
  final _ink = Int32List(_most);
  final _order = Uint16List(_most ~/ 4 * 18);
  int _n = 0, _m = 0;
  double _ux = 1, _uy = 0, _soft = .5;
  bool _on = false;

  /// [ratio] is the screen's pixels per point: an edge fades over one.
  void start(double ratio) {
    _n = _m = 0;
    _soft = .55 / ratio;
    _on = false;
  }

  void lift() => _on = false;

  /// The stroke goes on to a place where its two sides are ([px], [py])
  /// and ([qx], [qy]).
  void to(double px, double py, double qx, double qy, int inkP, int inkQ) {
    if (_n + 4 > _most) return;
    final dx = px - qx, dy = py - qy, len = math.sqrt(dx * dx + dy * dy);
    if (len > 1e-6) {
      _ux = dx / len;
      _uy = dy / len;
    }
    final fx = _ux * _soft, fy = _uy * _soft, o = _n * 2;
    var a = inkP, b = inkQ;
    if (len >= _soft * 2) {
      _at[o] = px + fx;
      _at[o + 1] = py + fy;
      _at[o + 2] = px - fx;
      _at[o + 3] = py - fy;
      _at[o + 4] = qx + fx;
      _at[o + 5] = qy + fy;
      _at[o + 6] = qx - fx;
      _at[o + 7] = qy - fy;
    } else {
      // Finer than a pixel: as wide as one, and fainter.
      final x = (px + qx) / 2, y = (py + qy) / 2, half = len / 2 + _soft;
      _at[o] = x + _ux * half;
      _at[o + 1] = y + _uy * half;
      _at[o + 2] = _at[o + 4] = x;
      _at[o + 3] = _at[o + 5] = y;
      _at[o + 6] = x - _ux * half;
      _at[o + 7] = y - _uy * half;
      a = _fade(a, len / half);
      b = _fade(b, len / half);
    }
    _ink[_n] = a & 0xffffff;
    _ink[_n + 1] = a;
    _ink[_n + 2] = b;
    _ink[_n + 3] = b & 0xffffff;
    if (_on) {
      for (var i = _n - 4; i < _n - 1; i++) {
        _order[_m] = i;
        _order[_m + 1] = i + 1;
        _order[_m + 2] = i + 4;
        _order[_m + 3] = i + 1;
        _order[_m + 4] = i + 5;
        _order[_m + 5] = i + 4;
        _m += 6;
      }
    }
    _n += 4;
    _on = true;
  }

  /// The same along a line: a place, the way across it, half its width.
  void along(double x, double y, double nx, double ny, double half, int ink) =>
      to(x + nx * half, y + ny * half, x - nx * half, y - ny * half, ink, ink);

  static int _fade(int ink, double by) => (((ink >> 24) & 0xff) * by).round() << 24 | ink & 0xffffff;

  void draw(Canvas c) {
    if (_m == 0) return;
    final v = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_at, 0, _n * 2),
      colors: Int32List.sublistView(_ink, 0, _n),
      indices: Uint16List.sublistView(_order, 0, _m),
    );
    c.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
  }
}

/// Pictures the scene draws once and uses again: the still parts of the
/// sky and land, and one small sheet each of leaves and flowers.
///
/// Sheets are drawn at nearly the size they are shown, so they are used at
/// low filter quality: a higher one makes smaller copies of the whole sheet
/// for every draw of every frame.
///
/// The header and the tree's page share them, so opening the tree draws
/// nothing twice.
class TreeArt {
  ui.Picture? _sky, _far, _near;
  Object? _stillKey;
  ui.Image? _leaves, _halo;
  Object? _leafKey;
  double _leafPx = 0, _bedRatio = 0;
  final _beds = List<_Bed?>.filled(CardShelf.values.length, null);
  final _mesh = _Mesh();

  // Room for every leaf, the three by each blossom, and the blossoms.
  Float32List _at = Float32List(0), _from = Float32List(0);
  Float32List _place = Float32List(0);
  Uint8List _cell = Uint8List(0);
  Float32List _bloomAt = Float32List(0), _bloomFrom = Float32List(0);
  Float32List _haloAt = Float32List(0), _haloFrom = Float32List(0);
  Int32List _haloInk = Int32List(0);

  /// The drawn sheets live on the graphics card, which may forget them
  /// while the app is away.
  void forget() {
    for (final p in [_sky, _far, _near]) {
      p?.dispose();
    }
    for (final i in [_leaves, _halo, for (final b in _beds) b?.image]) {
      i?.dispose();
    }
    _sky = _far = _near = null;
    _leaves = _halo = null;
    _beds.fillRange(0, _beds.length, null);
    _stillKey = _leafKey = null;
  }

  static ui.Image _image(int w, int h, void Function(Canvas c) draw) {
    final r = ui.PictureRecorder();
    draw(Canvas(r));
    final p = r.endRecording();
    try {
      return p.toImageSync(w, h);
    } finally {
      p.dispose();
    }
  }

  /// Sizes move in steps of a quarter, so a growing scene doesn't redraw
  /// its sheets on every frame.
  static double _step(double px, double lo, double hi) => math
      .pow(1.25, (math.log(px.clamp(lo, hi)) / math.log(1.25)).round())
      .toDouble();

  // ---- leaves -----------------------------------------------------------

  static final Path _blade = Path()
    ..moveTo(0, 0)
    ..cubicTo(-.27, -.26, -.24, -.68, .06, -1)
    ..cubicTo(.22, -.66, .30, -.28, 0, 0)
    ..close();

  static const _widths = [.88, 1.05, 1.22];
  static const _columns = 11;
  double get _leafW => (_leafPx * .84).ceilToDouble() + 4;
  double get _leafH => (_leafPx * 1.10).ceilToDouble() + 4;

  /// Rows of five shades by three widths, behind the wood and before it,
  /// then the three that sit under a blossom.
  void _sheet(SkyInk ink, TreeLook look, double hour, double px) {
    final step = _step(px, 9, 130);
    final key = ((hour * 32).round(), step, look.top, look.ratio);
    if (key == _leafKey) return;
    _leafKey = key;
    _leafPx = step;
    _leaves?.dispose();
    final top = look.top, q = look.ratio;
    final cw = _leafW, ch = _leafH;
    void blade(Canvas c, int cell, double wide, Color fill, [Color? edge, double line = 0]) {
      final m = Matrix4.identity()
        ..translateByDouble((cell % _columns + .5) * cw, (cell ~/ _columns + 1) * ch - 3, 0, 1)
        ..scaleByDouble(_leafPx * wide, _leafPx, 1, 1);
      final p = _blade.transform(m.storage);
      c.drawPath(p, Paint()..color = fill);
      if (edge != null) c.drawPath(p, _stroke(edge, line * q));
    }

    _leaves = _image((cw * _columns).ceil(), (ch * 3).ceil(), (c) {
      for (var group = 0; group < 2; group++) {
        for (var i = 0; i < 5; i++) {
          final own = treeMix(ink.leaf[i], top, i < 2 ? .16 : .04);
          final fill = treeMix(own, ink.leaf[math.min(4, i + 1)], group == 0 ? 0 : .22);
          for (var w = 0; w < 3; w++) {
            blade(
              c,
              (group * 5 + i) * 3 + w,
              _widths[w],
              fill,
              // Lit leaves keep a darker edge, so a bright side still reads
              // as leaves.
              i == 2 ? ink.rim.withValues(alpha: .16) : i > 2 ? ink.leaf[1].withValues(alpha: i == 4 ? .50 : .32) : null,
              i == 2 ? .6 : .7,
            );
          }
        }
      }
      for (final (i, tone) in const [3, 2, 1].indexed) {
        blade(c, 30 + i, .714, ink.leaf[tone], ink.rim.withValues(alpha: .35), .6);
      }
    });
  }

  // ---- flowers ----------------------------------------------------------

  /// How far each of the five ways a flower is drawn looks aside.
  static const _tilts = [.52, .63, .74, .85, .96];

  /// Flowers of each occasion in [used], about [px] in radius. One already
  /// drawn a little small serves until its turn: at most one sheet is
  /// drawn again in a frame, so a growing scene never waits.
  void _bed(TreeLook look, double px, List<int> used) {
    if (_bedRatio != look.ratio) {
      for (final b in _beds) {
        b?.image.dispose();
      }
      _beds.fillRange(0, _beds.length, null);
      _bedRatio = look.ratio;
    }
    final step = _step(px, 9, 150);
    var again = false;
    for (final shelf in CardShelf.values) {
      if (used[shelf.index] == 0) continue;
      final old = _beds[shelf.index];
      if (old != null) {
        final fits = old.px >= step * .99 && old.px < step * 2;
        if (fits || again) continue;
        again = true;
      }
      old?.image.dispose();
      _beds[shelf.index] = _Bed.of(shelf, step, look.ratio);
    }
  }

  /// A soft round light, white, to be tinted.
  ui.Image get _soft => _halo ??= _image(96, 96, (c) {
    const at = Offset(48, 48);
    c.drawCircle(at, 47, Paint()..shader = ui.Gradient.radial(at, 47, const [Color(0xffffffff), Color(0x4dffffff), Color(0x00ffffff)], const [0, .45, 1]));
  });
}

/// One occasion's flower: five ways it looks, and a petal of it to fall.
class _Bed {
  const _Bed(this.image, this.px, this.cell);
  final ui.Image image;
  final double px, cell;

  factory _Bed.of(CardShelf shelf, double px, double ratio) {
    final cell = (px * 2.16).ceilToDouble() + 4, ink = petalInk(shelf);
    final image = TreeArt._image((cell * 6).ceil(), cell.ceil(), (c) {
      for (var v = 0; v < 5; v++) {
        paintBlossom(c, Offset((v + .5) * cell, .5 * cell), px, ink, turn: v * 1.7 + shelf.index, tilt: TreeArt._tilts[v]);
      }
      c.translate(5.5 * cell, .5 * cell + px * .5);
      final p = petalPath(px * .6, px);
      c.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, -px), [treeColor(ink[1]), treeColor(ink[2])]));
      c.drawPath(p, _stroke(treeColor(ink[0], .35), .5 * ratio));
    });
    return _Bed(image, px, cell);
  }
}

/// One petal of the jasmine, its tip up.
Path petalPath(double w, double l) => Path()
  ..moveTo(0, 0)
  ..cubicTo(-w * .55, -l * .22, -w * 1.18, -l * .72, -w * .46, -l * .95)
  ..quadraticBezierTo(-w * .16, -l * 1.04, 0, -l * .90)
  ..quadraticBezierTo(w * .16, -l * 1.04, w * .46, -l * .95)
  ..cubicTo(w * 1.18, -l * .72, w * .55, -l * .22, 0, 0)
  ..close();

/// A five-petal blossom, the flower of the envelope's seal. [open] runs
/// from a shut bud to a flower.
void paintBlossom(Canvas c, Offset at, double r, List<int> k, {double open = 1, double turn = 0, double face = 0, double tilt = 1, double lean = 0, double glow = 0}) {
  final o = Curves.easeOutCubic.transform(open.clamp(0, 1));
  if (glow > 0) {
    c.drawCircle(at, r * 2.5, Paint()..shader = ui.Gradient.radial(at, r * 2.5, [treeColor(k[1], math.min(1, glow * o)), treeColor(k[1], math.min(1, glow * .3 * o)), treeColor(k[1], 0)], const [0, .45, 1]));
  }
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(face * (1 - o));
  final grow = r * (.42 + .58 * treeEase(treePart(open, 0, .8)));
  // The green cup it opens from.
  final cup = Paint()..color = treeColor(0x3f7a5c);
  for (final s in const [-1.0, 1.0]) {
    c.drawPath(Path()..moveTo(0, grow * .30)..quadraticBezierTo(s * grow * .42, grow * .05, s * grow * .20, -grow * .52)..quadraticBezierTo(s * grow * .02, -grow * .1, 0, grow * .30), cup);
  }
  c.rotate(lean * o);
  c.scale(1, ui.lerpDouble(1, tilt, o)!);
  c.rotate(turn * o);
  for (final i in const [0, 2, 4, 1, 3]) {
    // Shut, every petal stands along the stem; open, they share the round.
    final full = i * 2 * math.pi / 5;
    final from = full > math.pi ? full - 2 * math.pi : full;
    c.save();
    c.rotate(ui.lerpDouble((i - 2) * .13, from, treeEase(treePart(open, .12, .95)))!);
    final l = grow * (.94 + .06 * math.sin(i * 7.1));
    final petal = petalPath(grow * ui.lerpDouble(.26, .56, o)!, l);
    c.drawPath(petal, Paint()..shader = ui.Gradient.radial(Offset.zero, l, [treeColor(k[0]), treeColor(k[1]), treeColor(k[2])], const [.10, .48, .98]));
    c.drawPath(petal, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.45, grow * .035)
      ..color = treeMix(treeColor(k[0]), treeColor(0xffe9b4), .30).withValues(alpha: .65));
    if (grow > 9) {
      final vein = _stroke(treeColor(k[0], .38), grow * .022);
      for (final a in const [-.18, 0.0, .18]) {
        c.drawLine(Offset(math.sin(a) * l * .30, -math.cos(a) * l * .30), Offset(math.sin(a) * l * .66, -math.cos(a) * l * .66), vein);
      }
    }
    c.restore();
  }
  final heart = treePart(open, .55, 1);
  if (heart > 0) {
    final gold = Paint()..color = treeColor(0xf3c04a, heart);
    final dark = Paint()
      ..color = treeColor(0x9a5c1c, heart)
      ..strokeWidth = math.max(.4, grow * .03);
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 + .3, d = grow * (i.isEven ? .30 : .22) * heart;
      final q = Offset(math.cos(a), math.sin(a)) * d;
      if (grow > 6) c.drawLine(Offset.zero, q, dark);
      c.drawCircle(q, math.max(.5, grow * .042), gold);
    }
    c.drawCircle(Offset.zero, grow * .085, Paint()..color = treeColor(0xffe08a, heart));
  }
  c.restore();
}

/// The tree and the place it stands in: a sky that keeps the hour, hills,
/// a river, a rise of ground, and a blossom for every card sent.
class TreePainter extends CustomPainter {
  TreePainter(this.play, this.look, this.place, {bool live = true})
    : super(repaint: live ? play : null);
  final TreePlay play;
  TreeArt get art => play.art;
  final TreeLook look;
  final TreePlace place;

  @override
  void paint(Canvas c, Size s) {
    final ink = SkyInk.at(play.hour), now = SkyInk.light(play.hour);
    final set = _turned(s, now.night);
    final source = Offset.lerp(set.sun, set.moon, now.night)!;
    play.pose.set(TreeShape.age(play.count), wind: play.wind, time: play.time);
    play.hang();
    _still(s, set, ink, now, source);

    c.save();
    if (look.mirror) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    c.save();
    final foot = set.foot, page = look.page;
    Path? edge;
    if (page != null && foot > .5) {
      edge = Path()
        ..moveTo(0, s.height - foot)
        ..quadraticBezierTo(s.width / 2, s.height + foot * .24, s.width, s.height - foot);
      c.drawRect(Offset.zero & s, Paint()..color = page);
      c.clipPath(Path.from(edge)..lineTo(s.width, 0)..lineTo(0, 0)..close());
    } else {
      c.clipRect(Offset.zero & s);
    }
    c.drawPicture(art._sky!);
    _stars(c, s, set, ink, now.night);
    _clouds(c, s, set, ink, now.night);
    c.drawPicture(art._far!);
    _glints(c, s, set, ink, source);
    _rings(c, set, ink);
    c.drawPicture(art._near!);
    _grass(c, s, set, ink);
    if (look.shade > 0) {
      c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(s.width * look.shadeTo, 0), [for (final a in const [.94, .84, .42, 0.0]) look.top.withValues(alpha: a * look.shade)], const [0, .42, .74, 1]));
    }
    _petals(c, set, lying: true);
    _tree(c, set, ink, source);
    _light(c, set);
    _blossoms(c, set, ink);
    if (play.ramadan) _lanterns(c, set);
    _petals(c, set, lying: false);
    c.restore();
    if (edge != null) c.drawPath(edge, _stroke(look.tokens.gilt, look.tokens.stroke.fine));
    c.restore();
  }

  /// While a finger turns the hours, the sun and moon cross the sky.
  TreePlace _turned(Size s, double night) {
    final k = play.turning;
    if (k <= 0) return place;
    final h = SkyInk.wrap(play.hour);
    final t = (h > 4.6 ? h - 5 : h).clamp(-.4, 3.5) / 3.3;
    final sun = Offset(s.width * ui.lerpDouble(.10, .90, t)!, place.base.dy - place.height * (-.06 + .98 * math.sin(math.pi * t.clamp(0, 1))));
    final n = treePart(h, 3.4, 5);
    final moon = Offset(s.width * ui.lerpDouble(.10, .90, n)!, place.horizon * ui.lerpDouble(.52, .10, math.sin(math.pi * n))!);
    return TreePlace(
      base: place.base,
      height: place.height,
      horizon: place.horizon,
      foot: place.foot,
      seal: place.seal,
      sun: Offset.lerp(place.sun, sun, k)!,
      moon: Offset.lerp(place.moon, moon, k)!,
    );
  }

  // ---- the parts that stand still ---------------------------------------

  void _still(Size s, TreePlace set, SkyInk ink, ({double night, double day, double disc}) now, Offset source) {
    final key = (s, set, play.hour, look, (play.pose.age * 200).round());
    if (key == art._stillKey) return;
    art._stillKey = key;
    for (final p in [art._sky, art._far, art._near]) {
      p?.dispose();
    }
    ui.Picture record(void Function(Canvas c) draw) {
      final r = ui.PictureRecorder();
      draw(Canvas(r));
      return r.endRecording();
    }

    art
      .._sky = record((c) => _sky(c, s, set, ink, now))
      .._far = record((c) => _far(c, s, set, ink))
      .._near = record((c) => _near(c, s, set, ink, now.night, source));
  }

  void _sky(Canvas c, Size s, TreePlace set, SkyInk ink, ({double night, double day, double disc}) now) {
    final top = look.top, h = set.horizon;
    Color low(int i) => treeMix(ink.low[i], top, look.dark ? .30 : .06);
    c.drawRect(
      Offset.zero & s,
      Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [top, treeMix(top, low(0), .10), treeMix(top, low(0), .42), low(0), low(1), low(2), low(3)], const [0, .20, .40, .58, .75, .90, 1]),
    );
    final k = _scale(s);
    if (now.night > 0) {
      final at = set.moon, m = 13.0 * k;
      _glow(c, at, 130 * k, treeColor(0xffedbd), .26 * now.night);
      // The moon as it is tonight, by the Hijri day.
      c.drawCircle(at, m, Paint()..color = treeColor(0xffedbd, .10 * now.night));
      final x = math.cos(look.moonDay / 29.53 * 2 * math.pi) * m;
      final half = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: m), -math.pi / 2, math.pi);
      final inner = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: x.abs() * 2, height: m * 2));
      final lit = Path.combine(x > 0 ? PathOperation.difference : PathOperation.union, half, inner);
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(-.42);
      if (look.moonDay > 15) c.scale(-1, 1);
      c.drawPath(lit, Paint()..shader = ui.Gradient.linear(Offset(-m, -m), Offset(m, m), [treeColor(0xfff6dc, now.night), treeColor(0xf0d79a, now.night)]));
      c.restore();
    }
    if (now.day > 0) {
      _glow(c, set.sun, 260 * k, ink.sun, .60 * now.day);
      _glow(c, set.sun, 95 * k, ink.sun, .55 * now.day);
      final disc = now.day * now.disc;
      if (disc > 0) c.drawCircle(set.sun, 17 * k, Paint()..color = treeColor(0xfff8d8, .92 * disc));
    }
  }

  static double _scale(Size s) => s.shortestSide.clamp(300, 700) / 402;

  void _ridge(Canvas c, Size s, double y, double amp, double seed, Color a, Color b, Color rim, double bottom) {
    double f(double x) => y - amp * (.55 + .30 * math.sin(x * .0085 + seed) + .22 * math.sin(x * .021 + seed * 2.3) + .06 * math.sin(x * .06 + seed));
    final line = <Offset>[for (var x = -4.0; x <= s.width + 8; x += 4) Offset(x, f(x))];
    final p = Path()
      ..addPolygon([Offset(-4, bottom), ...line, Offset(s.width + 8, bottom)], true);
    c.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset(0, y - amp), Offset(0, y + 6), [a, b]));
    c.drawPath(Path()..addPolygon(line, false), _stroke(rim, .9));
  }

  Color _land(Color v, [double m = .10]) => treeMix(v, look.top, m);
  double _bank(TreePlace set) => math.max(set.base.dy + set.height * .16, set.horizon + 30);

  void _far(Canvas c, Size s, TreePlace set, SkyInk ink) {
    final h = set.horizon, k = set.height / 300, bank = _bank(set);
    _ridge(c, s, h + 2, 40 * k, 1.2, _land(ink.far[0]), treeMix(ink.far[0], ink.low[2], .55), ink.rim.withValues(alpha: .45), h + 6);
    _ridge(c, s, h + 3, 24 * k, 4.1, _land(ink.far[1]), treeMix(ink.far[1], ink.low[2], .35), ink.rim.withValues(alpha: .40), h + 6);
    // The river, holding the sky's light.
    c.drawRect(
      Rect.fromLTRB(-2, h, s.width + 2, bank + 4),
      Paint()..shader = ui.Gradient.linear(Offset(0, h), Offset(0, bank), [ink.water[0], _land(ink.water[1]), _land(ink.water[2])], const [0, .35, 1]),
    );
  }

  void _near(Canvas c, Size s, TreePlace set, SkyInk ink, double night, Offset source) {
    final h = set.horizon, k = set.height / 300, b = set.base;
    _ridge(c, s, h + 7 * k, 7 * k, 2.4, _land(ink.far[2]), _land(ink.far[2]), ink.rim.withValues(alpha: .35), h + 9 * k);
    final g = Path()
      ..addPolygon([
        Offset(-4, s.height + 4),
        for (var x = -4.0; x <= s.width + 6; x += 3) Offset(x, set.ground(x)),
        Offset(s.width + 6, s.height + 4),
      ], true);
    c.drawPath(g, Paint()..shader = ui.Gradient.linear(Offset(0, b.dy - 4), Offset(0, b.dy + set.height * .42), [_land(ink.ground[0], .06), _land(ink.ground[1])]));
    c.save();
    c.clipPath(g);
    // Light falls across it from the sun's side; the tree's shade lies away.
    _glow(c, Offset(source.dx, b.dy + 6), set.height * .75, ink.sun, .22 - .12 * night);
    final away = b.dx - source.dx;
    final shade = treeMix(ink.ground[1], Colors.black, .35);
    final r = set.height * (.22 + .28 * play.pose.age);
    c.translate(b.dx + away.sign * set.height * .2 * math.min(1, away.abs() / 60), b.dy + set.height * .045);
    c.scale(1, .17);
    c.drawCircle(Offset.zero, r, Paint()..shader = ui.Gradient.radial(Offset.zero, r, [shade.withValues(alpha: .60), shade.withValues(alpha: .42), shade.withValues(alpha: 0)], const [0, .6, 1]));
    c.restore();
  }

  // ---- the air, the water and the grass ---------------------------------

  void _stars(Canvas c, Size s, TreePlace set, SkyInk ink, double night) {
    if (ink.stars <= .01) return;
    final n = math.min(_Sown.stars.length, s.width * set.horizon ~/ 1300);
    final clear = 20 * _scale(s);
    // Four brightnesses of small star, and the few large ones.
    final by = List.generate(8, (_) => <double>[]);
    for (var i = 0; i < n; i++) {
      final (x, y, _, a, big) = _Sown.stars[i];
      final at = Offset(x * s.width, y * set.horizon);
      if (night > 0 && (at - set.moon).distance < clear) continue;
      final live = (big ? .9 : a) * (.7 + .3 * math.sin(play.time * 1.4 + i));
      by[(big ? 4 : 0) + (live * 4).floor().clamp(0, 3)]..add(at.dx)..add(at.dy);
    }
    for (var i = 0; i < 8; i++) {
      if (by[i].isEmpty) continue;
      c.drawRawPoints(ui.PointMode.points, Float32List.fromList(by[i]), _stroke(treeColor(0xffefc9, ink.stars * (i % 4 + .5) / 4), i < 4 ? 1.2 : 2.3));
    }
  }

  void _clouds(Canvas c, Size s, TreePlace set, SkyInk ink, double night) {
    final k = _scale(s), h = set.horizon;
    final n = math.min(_Sown.clouds.length, (s.width / 110).ceil() + 2);
    final mesh = art._mesh..start(look.ratio);
    for (var i = 0; i < n; i++) {
      final (width, high, along, thick) = _Sown.clouds[i];
      final w = width * k, y = h * high;
      final x = (along * (s.width + 160) + play.time * (2 + i % 3)) % (s.width + 200) - 100;
      final a = (.30 - .20 * night) * thick;
      // Long and thin, brightest at its underside.
      final over = ink.low[1].withValues(alpha: a * .5).toARGB32(), under = ink.rim.withValues(alpha: math.min(1, a * 1.6)).toARGB32();
      mesh.lift();
      for (var j = 0; j <= 16; j++) {
        final u = j / 16, arch = math.sin(math.pi * u);
        final up = (5.4 * math.pow(arch, .45) + 1.5 * math.sin(u * 8.5 + i * 1.3) * arch) * math.min(1, arch * 2.2) * k, down = 1.8 * arch * k;
        final cx = x + (u - .5) * w;
        mesh.to(cx, y - up, cx, y + down, over, under);
      }
    }
    mesh.draw(c);
  }

  void _glints(Canvas c, Size s, TreePlace set, SkyInk ink, Offset source) {
    final h = set.horizon, bank = _bank(set);
    final n = math.min(_Sown.glints.length, (s.width * .9).floor());
    final mesh = art._mesh..start(look.ratio);
    final warm = ink.sun, cool = ink.water[2];
    for (var i = 0; i < n; i++) {
      final (gx, v, gl) = _Sown.glints[i];
      final x = gx * s.width, y = h + 1 + v * (bank - h);
      final d = (x - source.dx) / (24 + 80 * v);
      final near = math.exp(-d * d), len = 1.3 + gl * (3 + 8 * v);
      final a = (.10 + .62 * near) * (.6 + .4 * math.sin(play.time * 1.3 + i * 1.7));
      final tone = (i.isEven || near > .4 ? warm : cool).withValues(alpha: a).toARGB32(), half = v > .4 ? .52 : .33;
      mesh
        ..lift()
        ..along(x - len, y, 0, 1, half, tone)
        ..along(x + len, y, 0, 1, half, tone);
    }
    mesh.draw(c);
  }

  void _rings(Canvas c, TreePlace set, SkyInk ink) {
    final k = set.height / 300;
    for (final r in play.rings) {
      final at = set.base + Offset(r.x, r.y) * set.height;
      for (var j = 0; j < 3; j++) {
        final e = r.age / TreePlay.ringLife * 1.5 - j * .18;
        if (e <= 0 || e >= 1) continue;
        c.drawOval(
          Rect.fromCenter(center: at, width: (12 + 140 * e) * k * r.size, height: (3.2 + 34 * e) * k * r.size),
          _stroke(ink.sun.withValues(alpha: .75 * (1 - e) * r.strength), 1.3 * (1 - e * .5)),
        );
      }
    }
  }

  void _grass(Canvas c, Size s, TreePlace set, SkyInk ink) {
    final k = set.height / 300, wind = play.wind;
    final n = math.min(_Sown.grass.length, (s.width * .75).floor());
    final from = _land(ink.leaf[2]);
    final tones = [for (var i = 0; i < 4; i++) treeMix(from, ink.leaf[4], i * .25).withValues(alpha: .85).toARGB32()];
    final mesh = art._mesh..start(look.ratio);
    final white = <double>[], gold = <double>[];
    for (var i = 0; i < n; i++) {
      final (gx, gd, gh, gl, gc) = _Sown.grass[i];
      final x = gx * s.width, deep = gd * .30, y = set.ground(x) + deep * set.height;
      if (y > s.height + 6) continue;
      final tall = (3.2 + gh * 5.5) * k * (1 + deep * 1.6);
      final lean = (gl - .5) * 5 * k + wind * 2.2 * k * math.sin(play.time * 2 + x * .03);
      final tone = tones[(gc * (deep == 0 ? .75 : .32) * 4).floor().clamp(0, 3)];
      // A blade: broad at its foot, bending more towards its tip.
      mesh
        ..lift()
        ..along(x, y + 1, 1, 0, .60 * k, tone)
        ..along(x + lean * .35, y - tall * .55, 1, 0, .50 * k, tone)
        ..along(x + lean, y - tall, 1, 0, .16 * k, tone);
      if (i % 17 == 4) (i.isEven ? gold : white)..add(x + lean)..add(y - tall);
    }
    mesh.draw(c);
    // Small flowers among it.
    for (final (at, ink) in [(gold, 0xffe9b0), (white, 0xffffff)]) {
      c.drawRawPoints(ui.PointMode.points, Float32List.fromList(at), _stroke(treeColor(ink, .9), 3 * k));
    }
  }

  void _petals(Canvas c, TreePlace set, {required bool lying}) {
    for (final p in play.petals) {
      final bed = art._beds[p.shelf.index];
      if (bed == null || lying != (p.lies > 0)) continue;
      final cell = bed.cell, px = bed.px;
      final a = p.lies > 0 ? 1 - treePart(p.age, 26, TreePlay.petalLife) : 1.0;
      if (a <= 0) continue;
      final flat = p.lies > 0 ? .42 : .55 + .45 * math.sin(p.age * 3.2 + p.phase);
      final k = 8 / 300 * p.size * set.height / px;
      c.save();
      c.translate(set.base.dx + p.x * set.height, set.base.dy + p.y * set.height);
      c.rotate(p.turn);
      c.scale(k, k * flat);
      c.drawImageRect(
        bed.image,
        Rect.fromLTWH(5 * cell, 0, cell, cell),
        Rect.fromLTWH(-cell / 2, -cell / 2, cell, cell),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Color.fromRGBO(0, 0, 0, a),
      );
      c.restore();
    }
  }

  // ---- the tree ---------------------------------------------------------

  void _taper(_Mesh to, int i, double flare, Offset b, double h, int Function(double x) bark) {
    final pose = play.pose, n = flare > 0 ? 18 : 7;
    to.lift();
    for (var j = 0; j <= n; j++) {
      final u = j / n, a = pose.facing(i, math.min(u, .97)) - math.pi / 2;
      final w = (ui.lerpDouble(pose.w0[i], pose.w1[i], u)! + flare * pose.w0[i] * math.exp(-u * 8)) / 2 * h;
      final x = b.dx + pose.x(i, u) * h, y = b.dy + pose.y(i, u) * h, dx = math.cos(a) * w, dy = math.sin(a) * w;
      to.to(x + dx, y + dy, x - dx, y - dy, bark(x + dx), bark(x - dx));
    }
  }

  void _tree(Canvas c, TreePlace set, SkyInk ink, Offset source) {
    final pose = play.pose, limbs = pose.shape.limbs;
    final h = set.height, b = set.base, size = pose.size, age = pose.age;
    final crown = -.60 * size;
    // The light also comes from above, so a low sun doesn't leave the crown
    // flat.
    final to = source - (b + Offset(0, crown * h));
    final way = to / math.max(1, to.distance) + const Offset(0, -.75);
    final lit = way / way.distance;

    // The crown's own shade, behind everything.
    final soft = art._soft, room = [for (var i = 0; i < pose.n; i++) if (limbs[i].depth == 3 && pose.g[i] >= .5) i];
    if (room.isNotEmpty) {
      final to = Float32List(room.length * 4), from = Float32List(room.length * 4);
      for (final (o, i) in room.indexed) {
        final r = .135 * size * pose.g[i] * h / 47;
        to[o * 4] = r;
        to[o * 4 + 2] = b.dx + pose.bx[i] * .84 * h - 48 * r;
        to[o * 4 + 3] = b.dy + (pose.by[i] + (crown - pose.by[i]) * .16) * h - 48 * r;
        from[o * 4 + 2] = from[o * 4 + 3] = 96;
      }
      final tone = treeMix(ink.leaf[0], look.top, .15).withValues(alpha: .20).toARGB32();
      c.drawRawAtlas(soft, to, from, Int32List(room.length)..fillRange(0, room.length, tone), BlendMode.modulate, null, Paint()..filterQuality = FilterQuality.low);
    }

    art._sheet(ink, look, SkyInk.wrap(play.hour), .046 * (.62 + .38 * size) * h * look.ratio);
    final (behind, before) = _leaves(b, h, lit);
    _spread(c, 0, behind);

    // The wood: thick limbs as tapered shapes, twigs as lines, the light
    // going from one side of the crown to the other.
    final wide = .34 * size * h * (lit.dx > 0 ? -1 : 1);
    final deep = treeMix(ink.bark[1], ink.bark[2], .4);
    final tones = [
      for (var i = 0; i <= 32; i++)
        (i / 32 < .62 ? treeMix(ink.bark[0], ink.bark[1], treePart(i / 32, .1, .62)) : treeMix(ink.bark[1], deep, treePart(i / 32, .62, 1))).toARGB32(),
    ];
    int bark(double x) => tones[((1 - (x - b.dx) / wide) * 16).round().clamp(0, 32)];
    final wood = art._mesh..start(look.ratio);
    final full = (.42 + .58 * age) * size * h;
    for (var i = pose.n - 1; i >= 0; i--) {
      final g = pose.g[i], d = limbs[i].depth;
      if (g <= 0) continue;
      if (d < 3) {
        _taper(wood, i, d == 0 ? 1.15 : 0, b, h, bark);
        continue;
      }
      // A young twig is as thin as the next one out.
      final half = math.max(.45, const [.0091, .0055, .0036, .0024][d - 3 + (g < .6 ? 1 : 0)] * full) / 2;
      final ax = b.dx + pose.ax[i] * h, ay = b.dy + pose.ay[i] * h, mx = b.dx + pose.mx[i] * h, my = b.dy + pose.my[i] * h, bx = b.dx + pose.bx[i] * h, by = b.dy + pose.by[i] * h;
      wood.lift();
      final last = d == 5 ? 3 : 4;
      for (var j = 0; j <= last; j++) {
        final u = j / last, v = 1 - u;
        final dx = v * (mx - ax) + u * (bx - mx), dy = v * (my - ay) + u * (by - my), len = math.max(1e-6, math.sqrt(dx * dx + dy * dy));
        final x = v * v * ax + 2 * u * v * mx + u * u * bx, y = v * v * ay + 2 * u * v * my + u * u * by, back = j == 0 ? half / len : 0.0;
        wood.along(x - dx * back, y - dy * back, -dy / len, dx / len, half, bark(x));
      }
    }
    // Roots that hold: they run out from the foot and into the ground.
    final u = pose.w0[0] * h;
    for (final (dx, dy, w) in const [(-1.35, .24, .30), (1.25, .28, .28), (-.70, .40, .22), (.62, .42, .24), (1.75, .16, .12), (-1.85, .15, .12)]) {
      wood.lift();
      final tx = b.dx + dx * u, ty = b.dy + dy * u * 1.2;
      for (var j = 0; j <= 10; j++) {
        final t = j / 10, v = 1 - t;
        double bend(double from, double by, double to) => v * v * from + 2 * t * v * by + t * t * to;
        final ax = bend(b.dx + dx.sign * u * .30, b.dx + dx * u * .55, tx), ay = bend(b.dy - u * .9, b.dy - u * .02, ty);
        final cx = bend(b.dx, b.dx + dx * u * .45, tx), cy = bend(b.dy + u * .30, b.dy + u * (.16 + w), ty);
        wood.to(ax, ay, cx, cy, bark(ax), bark(cx));
      }
    }
    wood.draw(c);
    _bark(c, ink, b, h, lit.dx >= 0 ? 1 : -1);
    _spread(c, behind, before);
  }

  /// Light along one side of each limb, grain down the trunk.
  void _bark(Canvas c, SkyInk ink, Offset b, double h, double side) {
    final pose = play.pose;
    final dark = ink.bark[0].withValues(alpha: .75).toARGB32(), light = ink.bark[2].withValues(alpha: .85).toARGB32();
    final fine = math.max(.8, .0022 * pose.size * h) / 2, bold = math.max(.8, .0036 * pose.size * h) / 2;
    final mesh = art._mesh..start(look.ratio);
    for (final rim in const [false, true]) {
      for (var i = 0; i < pose.n; i++) {
        final d = pose.shape.limbs[i].depth;
        if (d > (rim ? 3 : 1) || pose.g[i] <= 0) continue;
        final flare = d == 0 ? 1.15 : 0.0;
        for (final k in rim ? const [.80] : const [.35, -.10, -.55]) {
          final lo = rim ? .04 : .06, hi = rim ? 1.0 : .86 - k.abs() * .4;
          mesh.lift();
          for (var j = 0; j <= 10; j++) {
            final u = lo + (hi - lo) * j / 10, a = pose.facing(i, math.min(u, .97)) + math.pi / 2;
            final w = (ui.lerpDouble(pose.w0[i], pose.w1[i], u)! + flare * pose.w0[i] * math.exp(-u * 8)) / 2;
            final cos = math.cos(a), sin = math.sin(a);
            final z = w * (k + (rim ? 0 : .10 * math.sin(u * 13 + k * 7))) * side * (cos >= 0 ? 1 : -1);
            // A line of light thins out at both its ends.
            final half = (rim ? bold : fine) * (j == 0 || j == 10 ? .35 : 1);
            mesh.along(b.dx + (pose.x(i, u) + cos * z) * h, b.dy + (pose.y(i, u) + sin * z) * h, cos, sin, half, rim ? light : dark);
          }
        }
      }
    }
    mesh.draw(c);
  }

  /// Leaves live on the youngest wood, so they move outwards as the tree
  /// ages. Fills the sheet's places, darkest first, and returns how many
  /// hang behind the wood and how many before it.
  (int, int) _leaves(Offset b, double h, Offset lit) {
    final pose = play.pose, limbs = pose.shape.limbs, age = pose.age, size = pose.size;
    final wind = play.wind, time = play.time, crown = -.60 * size;
    if (art._place.isEmpty) {
      final most = limbs.fold(0, (n, l) => n + l.leaves.length) + 3 * 600;
      art
        .._place = Float32List(most * 4)
        .._cell = Uint8List(most)
        .._at = Float32List(most * 4)
        .._from = Float32List(most * 4);
    }
    final place = art._place, cells = art._cell;
    final counts = Int32List(33);
    var n = 0;
    for (var i = 0; i < pose.n; i++) {
      final g = pose.g[i], d = limbs[i].depth;
      if (g <= .12) continue;
      final born = TreeShape.births[math.min(5, d + 2)];
      final keep = d == 0
          ? 1 - treePart(age, .05, .16)
          : d >= 4
          ? 1.0
          : 1 - treeEase(treePart(age, born + .02, born + .34));
      if (keep <= .02) continue;
      final shiver = pose.bend(i) * 1.6, swing = pose.swing(i) * .05;
      for (final (u, side, turn, big, tone) in limbs[i].leaves) {
        final len = .046 * big * treeEase(treePart(g, u * .75, u * .75 + .25)) * keep * (.62 + .38 * size) * (d < 3 ? 1.15 : 1);
        if (len < .004) continue;
        final x = pose.x(i, u), y = pose.y(i, u);
        final a = pose.facing(i, math.min(u, .97)) +
            math.pi / 2 +
            side * turn +
            wind * .16 * math.sin(time * 3.1 + tone * 9 + x * 6) +
            shiver +
            (swing == 0 ? 0 : swing * math.sin(time * 17 + tone * 20));
        final v = (.44 + .40 * (x * lit.dx + (y - crown) * lit.dy) / (.5 * size) + (tone - .5) * .62).clamp(0.0, .999);
        final cell = ((tone > .62 ? 5 : 0) + (v * 5).floor()) * 3 + (tone * 2.99).floor();
        final scale = len * h / art._leafPx;
        place[n * 4] = b.dx + x * h;
        place[n * 4 + 1] = b.dy + y * h;
        place[n * 4 + 2] = math.cos(a) * scale;
        place[n * 4 + 3] = math.sin(a) * scale;
        cells[n++] = cell;
        counts[cell]++;
      }
    }
    final next = Int32List(33);
    var sum = 0, behind = 0;
    for (var i = 0; i < 33; i++) {
      next[i] = sum;
      sum += counts[i];
      if (i == 14) behind = sum;
    }
    for (var i = 0; i < n; i++) {
      _set(next[cells[i]]++, cells[i], place[i * 4], place[i * 4 + 1], place[i * 4 + 2], place[i * 4 + 3]);
    }
    return (behind, n - behind);
  }

  /// Puts leaf [cell], its stem at ([x], [y]), into place [n].
  void _set(int n, int cell, double x, double y, double cos, double sin) {
    final cw = art._leafW, ch = art._leafH, ax = cw / 2, ay = ch - 3;
    final at = art._at, from = art._from, o = n * 4;
    at[o] = cos;
    at[o + 1] = sin;
    at[o + 2] = x - cos * ax + sin * ay;
    at[o + 3] = y - sin * ax - cos * ay;
    final left = cell % TreeArt._columns * cw, top = cell ~/ TreeArt._columns * ch;
    from[o] = left;
    from[o + 1] = top;
    from[o + 2] = left + cw;
    from[o + 3] = top + ch;
  }

  void _spread(Canvas c, int start, int count) {
    if (count == 0) return;
    c.drawRawAtlas(
      art._leaves!,
      Float32List.sublistView(art._at, start * 4, (start + count) * 4),
      Float32List.sublistView(art._from, start * 4, (start + count) * 4),
      null,
      null,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  /// A thread of light: from the seal, through the root, up to its twig.
  void _light(Canvas c, TreePlace set) {
    final slot = play.thread, t = play.threadAt;
    if (slot == null || t <= 0 || t >= 1) return;
    final seal = set.seal, b = set.base, h = set.height;
    final path = Path();
    var first = true;
    if (seal != null) {
      final low = math.max(seal.dy, b.dy) + h * .06;
      path
        ..moveTo(seal.dx, seal.dy)
        ..cubicTo(seal.dx + (b.dx - seal.dx) * .25, low, seal.dx + (b.dx - seal.dx) * .7, low, b.dx, b.dy);
      first = false;
    }
    for (final p in play.pose.way(slot)) {
      final at = b + p * h;
      first ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
      first = false;
    }
    final m = path.computeMetrics().first;
    final head = m.length * treePart(t, 0, .82), tail = m.length * treeEase(treePart(t, .34, 1));
    if (head - tail < 1) return;
    final fade = 1 - treePart(t, .86, 1), k = (h / 300).clamp(.8, 1.8);
    final piece = m.extractPath(tail, head);
    for (final (w, a) in const [(13.0, .10), (8.5, .18), (5.0, .32), (2.0, .95)]) {
      c.drawPath(piece, _stroke(treeColor(w == 2 ? 0xffefc0 : 0xffd877, a * fade), w * k));
    }
    final tip = m.getTangentForOffset(head)!.position;
    _glow(c, tip, 17 * k, treeColor(0xfff0c0), .85 * fade);
    c.drawCircle(tip, 2.2 * k, Paint()..color = treeColor(0xfffbe6, fade));
  }

  // ---- the blossoms -----------------------------------------------------

  static double radius(double age, double height, int cards) =>
      height *
      ui.lerpDouble(.050, .033, treeEase(age))! *
      // A tree in full flower has smaller ones, so its leaves still show.
      ui.lerpDouble(1, .70, treePart(cards.toDouble(), 150, 540))!;

  /// Each flower has its own size and looks its own way, as on a tree.
  static (double size, double tilt, double lean) _own(int k) {
    double f(double m) => (k * m + .37) % 1;
    return (.74 + .44 * f(.381966), f(.7548), (f(.5698) - .5) * 2.4);
  }

  void _sprig(int n, Offset at, double size, double face, int k) {
    final s = size * 1.75 / art._leafPx;
    for (final (i, a) in const [-.95, .80, 2.5].indexed) {
      final turn = face + a + (k % 5 - 2) * .16;
      _set(n + i, 30 + i, at.dx, at.dy, math.cos(turn) * s, math.sin(turn) * s);
    }
  }

  void _blossoms(Canvas c, TreePlace set, SkyInk ink) {
    final pose = play.pose, sent = play.sent, count = play.count;
    final r = radius(pose.age, set.height, sent.length), h = SkyInk.wrap(play.hour);
    final light = SkyInk.light(play.hour);
    final dusk = math.max(light.night, h < 4 ? treePart(h, 2.4, 3.2) : h > 4.99 ? 1.0 : h < .8 ? 1 - h / .8 : 0.0);
    final glow = .10 + .30 * dusk;
    final first = play.oldest, n = math.min(sent.length, count.ceil());
    final lit = play.lit, waiting = count == sent.length ? sent.length : -1;
    Offset at(double x, double y) => set.base + Offset(x, y) * set.height;

    final room = n - first;
    if (art._bloomAt.length < room * 4) {
      final most = (room * 1.5).ceil() + 16;
      art
        .._bloomAt = Float32List(most * 4)
        .._bloomFrom = Float32List(most * 4)
        .._haloAt = Float32List(most * 4)
        .._haloFrom = Float32List(most * 4)
        .._haloInk = Int32List(most);
    }
    // Each occasion's flowers are on a sheet of their own.
    bool settled(int k) => k != lit && count - k >= 1;
    final used = Int32List(CardShelf.values.length);
    for (var k = first; k < sent.length; k++) {
      used[sent[k].index]++;
    }
    art._bed(look, r * 1.18 * look.ratio, used);
    used.fillRange(0, used.length, 0);
    for (var k = first; k < n; k++) {
      if (settled(k)) used[sent[k].index]++;
    }
    final next = Int32List(used.length);
    for (var i = 1; i < next.length; i++) {
      next[i] = next[i - 1] + used[i - 1];
    }
    final spread = room > 220 ? 1.9 : 2.5;
    var leaf = 0, open = 0;
    for (var k = first; k < n; k++) {
      if (!settled(k)) continue;
      final shelf = sent[k].index, bed = art._beds[shelf]!, cell = bed.cell;
      final (x, y, face) = pose.blossom(k);
      final (size, tilt, lean) = _own(k);
      final p = at(x, y), rr = r * size, o = next[shelf]++ * 4;
      _sprig(leaf, p, rr, face + math.pi / 2, k);
      leaf += 3;
      final s = rr / bed.px, cos = math.cos(lean) * s, sin = math.sin(lean) * s;
      art._bloomAt[o] = cos;
      art._bloomAt[o + 1] = sin;
      art._bloomAt[o + 2] = p.dx - (cos - sin) * cell / 2;
      art._bloomAt[o + 3] = p.dy - (sin + cos) * cell / 2;
      final left = (tilt * 4.99).floor() * cell;
      art._bloomFrom[o] = left;
      art._bloomFrom[o + 1] = 0;
      art._bloomFrom[o + 2] = left + cell;
      art._bloomFrom[o + 3] = cell;
      final e = rr * spread / 47;
      art._haloAt[o] = e;
      art._haloAt[o + 1] = 0;
      art._haloAt[o + 2] = p.dx - 48 * e;
      art._haloAt[o + 3] = p.dy - 48 * e;
      art._haloFrom[o] = 0;
      art._haloFrom[o + 1] = 0;
      art._haloFrom[o + 2] = 96;
      art._haloFrom[o + 3] = 96;
      art._haloInk[o ~/ 4] = treeColor(petalInk(sent[k])[1], glow).toARGB32();
      open++;
    }
    if (waiting >= 0) {
      final (x, y, face) = pose.blossom(waiting);
      _sprig(leaf, at(x, y), r * .7, face + math.pi / 2, 1);
      leaf += 3;
    }
    _spread(c, 0, leaf);
    if (open > 0) {
      final paint = Paint()..filterQuality = FilterQuality.low;
      c.drawRawAtlas(art._soft, Float32List.sublistView(art._haloAt, 0, open * 4), Float32List.sublistView(art._haloFrom, 0, open * 4), Int32List.sublistView(art._haloInk, 0, open), BlendMode.modulate, null, paint);
      for (var i = 0; i < used.length; i++) {
        final to = next[i] * 4, from = to - used[i] * 4;
        if (to > from) c.drawRawAtlas(art._beds[i]!.image, Float32List.sublistView(art._bloomAt, from, to), Float32List.sublistView(art._bloomFrom, from, to), null, null, null, paint);
      }
    }
    // The next one, waiting as a bud.
    if (waiting >= 0) {
      final (x, y, face) = pose.blossom(waiting);
      final k = lit == waiting ? play.litAt : 0.0;
      paintBlossom(c, at(x, y), r * (.95 + .75 * k), const [0x8fae72, 0xe8dca6, 0xfffbe6], open: .10 + .05 * k, face: face + math.pi / 2, glow: (.22 + .9 * k).clamp(0, 1));
    }
    // The ones opening now, and the one picked, over the rest.
    for (var k = first; k < n; k++) {
      final part = (count - k).clamp(0.0, 1.0), chosen = k == lit ? play.litAt : 0.0;
      if (part <= 0 || (k != lit && part >= 1)) continue;
      final (x, y, face) = pose.blossom(k);
      final (size, tilt, lean) = _own(k);
      final p = at(x, y), rr = math.max(0.0, r * (size + (1.62 - size) * chosen));
      _sprig(0, p, rr * treeEase(treePart(part, 0, .6)), face + math.pi / 2, k);
      _spread(c, 0, 3);
      paintBlossom(c, p, rr, petalInk(sent[k]), open: part, turn: (tilt * 4.99).floor() * 1.7 + sent[k].index, face: face + math.pi / 2, tilt: ui.lerpDouble(TreeArt._tilts[(tilt * 4.99).floor()], 1, chosen)!, lean: lean * (1 - chosen), glow: (glow + .5 * chosen).clamp(0, 1));
    }
  }

  void _lanterns(Canvas c, TreePlace set) {
    final k = set.height * .034, pose = play.pose;
    for (final (i, l) in play.lanterns.indexed) {
      final x = pose.x(l.limb, .7), y = pose.y(l.limb, .7), drop = k * (1.3 + (i % 3) * .7);
      l
        ..x = x
        ..y = y + (drop + k) / set.height;
      c.save();
      c.translate(set.base.dx + x * set.height, set.base.dy + y * set.height);
      c.rotate(l.turn + (play.still ? 0 : .04 * math.sin(play.time * 1.3 + i)));
      c.drawLine(Offset.zero, Offset(0, drop), _stroke(treeColor(0xe9c777, .9), 1));
      c.translate(0, drop);
      _glow(c, Offset(0, k), k * (4.4 + 3 * l.lit), treeColor(0xffcf73), .55 + .35 * l.lit);
      final body = Path()
        ..addPolygon([Offset(-k * .34, k * .36), Offset(k * .34, k * .36), Offset(k * .58, k * .95), Offset(k * .30, k * 1.72), Offset(-k * .30, k * 1.72), Offset(-k * .58, k * .95)], true);
      c.drawPath(body, Paint()..shader = ui.Gradient.radial(Offset(0, k), k * .9, [treeColor(0xfffbe0), treeColor(0xffcb5e), treeColor(0xc97a22)], const [0, .45, 1]));
      final gold = _stroke(treeColor(0x6b451b), k * .075);
      c.drawPath(body, gold);
      c.drawLine(Offset(-k * .58, k * .95), Offset(k * .58, k * .95), gold);
      c.drawLine(Offset(0, k * .36), Offset(0, k * 1.72), gold);
      final cap = Path()
        ..moveTo(-k * .44, k * .38)
        ..quadraticBezierTo(-k * .30, k * .06, 0, 0)
        ..quadraticBezierTo(k * .30, k * .06, k * .44, k * .38)
        ..close();
      c.drawPath(cap, Paint()..shader = ui.Gradient.linear(Offset(-k * .4, 0), Offset(k * .4, 0), [treeColor(0xf6dc94), treeColor(0xb98a3a)]));
      c.drawRect(Rect.fromLTWH(-k * .34, k * 1.70, k * .68, k * .14), Paint()..color = treeColor(0xd9b05c));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(TreePainter old) =>
      old.play != play || old.look != look || old.place != place;
}
