import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_still.dart';
import 'package:huda/data/models/cards/card_shelves.dart';

import 'cards_identity.dart' show jasmine;

part 'envelope_crafts.dart';
part 'envelope_dress.dart';

Color _mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;

@immutable
class EnvelopeInk {
  const EnvelopeInk({
    required this.deep,
    required this.body,
    required this.lift,
    required this.gold,
    required this.goldDark,
    required this.wax,
    required this.ivory,
    required this.shadow,
    required this.onPaper,
    required this.onPaperQuiet,
    this.dress = EnvelopeDress.jumuah,
  });

  factory EnvelopeInk.of(HudaTokens t, {bool onChrome = false, bool night = false, EnvelopeDress dress = EnvelopeDress.jumuah}) {
    if (dress != EnvelopeDress.jumuah) return _dressed(dress, night: night);
    final body = onChrome ? _mix(t.chromeEnd, Colors.white, .10) : t.chromeEnd;
    final gilt = HSLColor.fromColor(t.gilt);
    Color metal(double saturation, double lightness) => gilt
        .withSaturation((saturation * gilt.saturation / .6).clamp(0.0, .7))
        .withLightness(lightness)
        .toColor();
    return EnvelopeInk(
      deep: _mix(t.chrome, Colors.black, .42),
      body: body,
      lift: _mix(body, Colors.white, .20),
      gold: t.gilt,
      goldDark: metal(.62, .29),
      wax: metal(.60, .58),
      ivory: _mix(t.gilt, Colors.white, .86),
      shadow: _mix(t.chrome, Colors.black, .7),
      onPaper: t.onChrome,
      onPaperQuiet: _mix(t.gilt, Colors.white, .30),
    );
  }

  factory EnvelopeInk.card(BuildContext context, String cardId, {bool onChrome = false}) => EnvelopeInk.of(
    context.tokens,
    onChrome: onChrome,
    night: Theme.of(context).brightness == Brightness.dark,
    dress: EnvelopeDress.of(cardId),
  );

  final Color deep, body, lift, gold, goldDark, wax, ivory, shadow, onPaper, onPaperQuiet;
  final EnvelopeDress dress;

  @override
  bool operator ==(Object other) =>
      other is EnvelopeInk && other.dress == dress && other.body == body && other.gold == gold;
  @override
  int get hashCode => Object.hash(dress, body, gold);
}

class EnvelopePlates {
  EnvelopePlates(this.ink, this.size, this.ratio);
  final EnvelopeInk ink;
  final Size size;
  final double ratio;
  final _images = <String, ui.Image>{};

  bool fits(EnvelopeInk ink, Size size, double ratio) =>
      this.ink == ink && this.size == size && this.ratio == ratio;

  @visibleForTesting
  int get length => _images.length;

  @visibleForTesting
  static bool whole = false;

  static final _impeller = ui.ImageFilter.isShaderFilterSupported;

  static void tinted(Canvas c, ui.Image image, Rect from, Rect to, Color over, Paint paint) {
    if (over.a < .002) return c.drawImageRect(image, from, to, paint);
    if (whole || !_impeller) {
      c.drawImageRect(image, from, to, paint..colorFilter = ColorFilter.mode(over, BlendMode.srcATop));
      paint.colorFilter = null;
      return;
    }
    c.save();
    c.translate(to.left, to.top);
    c.scale(to.width / from.width, to.height / from.height);
    c.drawAtlas(image, [RSTransform(1, 0, 0, 0)], [from], [over], BlendMode.dstATop, null, paint);
    c.restore();
  }

  void lay(Canvas c, String part, Rect area, void Function(Canvas c) draw, {Rect? under, Color over = const Color(0x00000000)}) {
    final image = _images[part] ??= _make(area, draw);
    final all = area.topLeft & Size(image.width / ratio, image.height / ratio);
    final paint = Paint()..filterQuality = FilterQuality.low;
    void piece(Rect to) {
      if (to.width <= 0 || to.height <= 0) return;
      final at = to.shift(-area.topLeft);
      tinted(c, image, Rect.fromLTRB(at.left * ratio, at.top * ratio, at.right * ratio, at.bottom * ratio), to, over, paint);
    }

    double inwards(double at, double from, bool up) {
      final pixel = (at - from) * ratio;
      return from + (up ? pixel.ceil() : pixel.floor()) / ratio;
    }

    final hole = under == null
        ? null
        : Rect.fromLTRB(
            inwards(math.max(under.left, all.left), all.left, true),
            inwards(math.max(under.top, all.top), all.top, true),
            inwards(math.min(under.right, all.right), all.left, false),
            inwards(math.min(under.bottom, all.bottom), all.top, false),
          );
    if (whole || hole == null || hole.width < 8 || hole.height < 8) return piece(all);
    paint.isAntiAlias = false;
    final x = [all.left, hole.left, hole.right, all.right], y = [all.top, hole.top, hole.bottom, all.bottom];
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        if (i != 1 || j != 1) piece(Rect.fromLTRB(x[i], y[j], x[i + 1], y[j + 1]));
      }
    }
  }

  void shadow(Canvas c, Rect card, double rim, double strength, void Function(Canvas c, Rect card) draw, {required double radius, Rect? under}) {
    if (strength < .002) return;
    rim = rim.ceilToDouble();
    final inner = whole ? rim : math.min(rim, radius.ceilToDouble() + 2);
    final small = Offset.zero & Size.square(rim * 2 + 8), area = small.inflate(rim);
    final image = _images['cast $rim'] ??= _make(area, (c) => draw(c, small));
    final end = area.width * ratio, cut = (rim + inner) * ratio;
    final from = [0.0, cut, end - cut, end], down = [0.0, cut, end - rim * 2 * ratio, end];
    final x = [card.left - rim, card.left + inner, card.right - inner, card.right + rim];
    final y = [card.top - rim, math.min(card.top + inner, card.center.dy), math.max(card.bottom - rim, card.center.dy), card.bottom + rim];
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..color = Colors.black.withValues(alpha: strength);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        final to = Rect.fromLTRB(x[i], y[j], x[i + 1], y[j + 1]);
        if (i == 1 && j == 1 || !whole && under != null && under.expandToInclude(to) == under) continue;
        c.drawImageRect(image, Rect.fromLTRB(from[i], down[j], from[i + 1], down[j + 1]), to, paint);
      }
    }
  }

  ui.Image _make(Rect area, void Function(Canvas c) draw) {
    final r = ui.PictureRecorder();
    draw(
      Canvas(r)
        ..scale(ratio)
        ..translate(-area.left, -area.top),
    );
    final picture = r.endRecording();
    try {
      return picture.toImageSync((area.width * ratio).ceil(), (area.height * ratio).ceil());
    } finally {
      picture.dispose();
    }
  }

  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }
}

class EnvelopeArt {
  EnvelopeArt(this.ink, this.rect, this.flap, {this.plates, this.card, this.fold = double.infinity});
  final EnvelopeInk ink;
  final Rect rect;
  final double flap;

  final EnvelopePlates? plates;

  final Rect? card;
  final double fold;

  @visibleForTesting
  static bool whole = false;

  void _part(Canvas c, String name, Rect area, void Function(Canvas c) draw, {Rect? under}) =>
      plates == null ? draw(c) : plates!.lay(c, name, area, draw, under: under);

  double get w => rect.width;
  double get h => rect.height;
  double get cx => rect.center.dx;
  double get reach => math.min(h * (tiny ? .56 : .62), w * .42);
  double get edge => (w * .0062).clamp(.75, 2.0);
  double get corner => (w * .02).clamp(1.6, 7.0);
  bool get fine => w >= 96;
  bool get tiny => w < 64;

  Paint _line(Color c, [double? s]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = s ?? edge
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  Paint _wash(Rect r, List<Color> colors, [List<double>? stops]) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
      stops: stops,
    ).createShader(r);

  Paint _soft(Color c, double sigma) => Paint()
    ..color = c
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);

  Path _flap(double length, [double inset = 0]) =>
      _cut(rect.left + inset * 1.9, rect.right - inset * 1.9, rect.top + inset * .55, rect.top + length - inset * 1.35);

  void _lattice(Canvas c, Path area, Color color, double step) {
    c.save();
    c.clipPath(area);
    final b = area.getBounds();
    final flower = Path(), buds = Path();
    final rows = (b.height / (step * .5)).ceil() + 1;
    for (var row = -1; row < rows; row++) {
      final y = b.top + row * step * .5;
      final shift = row.isOdd ? step / 2 : 0.0;
      final n = (b.width / step / 2).ceil() + 1;
      for (var i = -n; i <= n; i++) {
        final x = cx + i * step + shift;
        flower.addPath(jasmine(Offset(x, y), step * .2), Offset.zero);
        buds.addOval(Rect.fromCircle(center: Offset(x + step / 2, y), radius: step * .026));
      }
    }
    c.drawPath(flower, _line(color, (step * .03).clamp(.5, 1.1)));
    c.drawPath(buds, Paint()..color = color);
    c.restore();
  }

  void shadow(Canvas c) {
    final s = (w * .03).clamp(1.5, 12.0);
    _part(c, 'shadow', rect.inflate(s * 4), (c) {
      final r = RRect.fromRectAndRadius(rect, Radius.circular(corner));
      c.drawRRect(r.shift(Offset(0, s * .85)), _soft(ink.shadow.withValues(alpha: .20), s));
      c.drawRRect(r.shift(Offset(0, s * .22)), _soft(ink.shadow.withValues(alpha: .22), s * .3));
    }, under: rect.deflate(corner + 1));
  }

  void _onFlapPlane(Canvas c, VoidCallback draw) {
    final m = Matrix4.identity()
      ..translateByDouble(cx, rect.top, 0, 1)
      ..multiply(Matrix4.identity()..setEntry(3, 2, 1 / (w * 2.3)))
      ..rotateX(-math.pi * flap)
      ..translateByDouble(-cx, -rect.top, 0, 1);
    c.save();
    c.transform(m.storage);
    draw();
    c.restore();
  }

  void back(Canvas c) {
    _behind(c);
    if (flap > .5) _open(c);
  }

  void _behind(Canvas c) {
    final card = this.card?.intersect(rect), pocket = _filled;
    _part(c, 'back', rect.inflate(edge * 2), _inside, under: card != null && card.width * card.height > pocket.width * pocket.height ? card : pocket);
  }

  void _inside(Canvas c) {
    final inside = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(corner)));
    if (flap <= 0 && plates == null && !whole) {
      c.drawPath(inside, Paint()..color = ink.deep);
      c.drawPath(inside, _line(ink.gold));
      return;
    }
    _lining(c, inside);
    c.save();
    c.clipPath(inside);
    c.drawRect(
      Rect.fromLTWH(rect.left, rect.top, w, h * .5),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ink.shadow.withValues(alpha: .42), ink.shadow.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(rect.left, rect.top, w, h * .5)),
    );
    c.restore();
    c.drawPath(inside, _line(ink.gold));
  }

  void _open(Canvas c) {
    final card = flap < 1 ? null : this.card;
    final behind = card == null ? null : Rect.fromLTRB(card.left, rect.top * 2 - math.min(card.bottom, fold - 2), card.right, rect.top * 2 - card.top);
    _onFlapPlane(c, () {
      final f = _flap(reach);
      _part(c, 'open', f.getBounds().inflate(edge * 2), (c) {
        c.drawPath(f, _wash(f.getBounds(), [ink.body, ink.lift]));
        if (!tiny) {
          final lining = _flap(reach, w * .022);
          _lining(c, lining, up: reach);
          c.drawPath(lining, _line(ink.gold.withValues(alpha: .7), edge * .6));
        } else {
          c.drawPath(f, _wash(f.getBounds(), [ink.body, ink.deep]));
        }
        c.drawPath(f, _line(ink.gold));
      }, under: behind);
      final shade = math.sin(math.pi * flap);
      if (shade > .001) c.drawPath(f, Paint()..color = ink.shadow.withValues(alpha: .4 * shade));
    });
  }

  Rect get _filled => Rect.fromLTRB(rect.left + edge * 2, rect.top + reach * .78 + edge * 2, rect.right - edge * 2, rect.bottom - corner - edge);

  Path _pocket() {
    final neck = reach * .78, s = w * .05;
    return Path()
      ..moveTo(rect.left, rect.top + corner * .4)
      ..lineTo(cx - s, rect.top + neck - s * neck / (w / 2))
      ..quadraticBezierTo(cx, rect.top + neck, cx + s, rect.top + neck - s * neck / (w / 2))
      ..lineTo(rect.right, rect.top + corner * .4)
      ..lineTo(rect.right, rect.bottom - corner)
      ..quadraticBezierTo(rect.right, rect.bottom, rect.right - corner, rect.bottom)
      ..lineTo(rect.left + corner, rect.bottom)
      ..quadraticBezierTo(rect.left, rect.bottom, rect.left, rect.bottom - corner)
      ..close();
  }

  void front(Canvas c) {
    _before(c);
    if (flap <= .5) _closed(c);
  }

  void _before(Canvas c) {
    _part(c, flap > .5 ? 'front, open' : 'front', rect.inflate(edge * 2), _pocketFront, under: card);
    if (dress == EnvelopeDress.kind && !tiny && flap > .5) _string(c);
  }

  static const layers = 3;
  void layer(Canvas c, int i) {
    final open = flap > .5;
    switch (i) {
      case 0:
        shadow(c);
        _behind(c);
      case 1:
        open ? _open(c) : _before(c);
      default:
        open ? _before(c) : _closed(c);
    }
  }

  void _pocketFront(Canvas c) {
    final neck = reach * .78, fold = math.max(h * .455, h - neck - w * .035);
    final s = w * .05;
    final pocket = _pocket();
    c.drawPath(pocket, _wash(rect, [ink.lift, ink.body, _mix(ink.body, ink.deep, .72)], const [0, .42, 1]));
    _paper(c, pocket);
    c.drawPath(pocket, _line(ink.gold));

    final rise = (rect.bottom - fold - rect.top) / (w / 2 - s);
    final lower = Path()
      ..moveTo(rect.left + corner * .5, rect.bottom - corner * .3)
      ..lineTo(cx - s, rect.top + fold + s * rise * .55)
      ..quadraticBezierTo(cx, rect.top + fold - s * rise * .28, cx + s, rect.top + fold + s * rise * .55)
      ..lineTo(rect.right - corner * .5, rect.bottom - corner * .3)
      ..close();
    c.save();
    c.clipPath(pocket);
    if (!tiny) c.drawPath(lower.shift(Offset(0, -w * .004)), _soft(ink.shadow.withValues(alpha: .5), w * .012));
    c.drawPath(lower, _wash(lower.getBounds(), [_mix(ink.body, ink.lift, .55), ink.body, _mix(ink.body, ink.deep, .55)]));
    _paper(c, lower);
    c.drawPath(lower, _line(ink.gold, edge * .9));
    if (fine) {
      c.save();
      c.clipPath(lower);
      c.drawPath(lower.shift(Offset(0, w * .021)), _line(ink.gold.withValues(alpha: .5), edge * .5));
      c.restore();
    }
    if (dress == EnvelopeDress.eid) {
      _spray(c, -1);
      _spray(c, 1);
    }
    _across(c);
    c.restore();
    c.drawPath(pocket, _line(ink.gold));
    if (dress == EnvelopeDress.kind && !tiny) {
      _pocketButton(c);
    } else if (!_unstudded.contains(dress) && (flap > .5 || tiny)) {
      _stud(c, Offset(cx, rect.top + fold + h * .055));
    }
  }

  static const _unstudded = {EnvelopeDress.eid, EnvelopeDress.dear, EnvelopeDress.heavy, EnvelopeDress.sky};

  void _stud(Canvas c, Offset at) {
    final r = tiny ? w * .072 : w * .02;
    c.drawCircle(at, r, Paint()..color = ink.gold);
    c.drawCircle(at, r * .6, Paint()..color = ink.goldDark);
    c.drawCircle(at - Offset(r * .18, r * .18), r * .26, Paint()..color = ink.ivory);
  }

  void _pocketButton(Canvas c, {double? floor}) {
    final (at, r) = held(floor);
    if (r > .5) _button(c, at, r);
  }

  (Offset, double) held(double? floor) {
    final r = (w * .042).clamp(3.2, 20.0);
    final y = rect.top + reach + r * 1.7;
    if (floor == null || y + r * 1.15 <= floor) return (Offset(cx, y), r);
    final small = ((floor - rect.top - reach * .78) / 1.25).clamp(0.0, r);
    return (Offset(cx, floor - small * 1.15), small);
  }

  (Offset, double) hung(double? floor) {
    final at = Offset(cx, rect.top + reach - w * .012), s = (w * .15).clamp(9.0, 58.0);
    return (at, floor == null ? s : ((floor - at.dy) / 1.16).clamp(0.0, s));
  }

  void _closed(Canvas c, {double? floor, bool rtl = false}) {
    final lift = math.sin(math.pi * flap);
    final f = _flap(reach);
    if (!tiny) {
      c.save();
      plates == null || EnvelopePlates.whole
          ? c.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(corner)))
          : c.clipRect(Rect.fromLTRB(rect.left, rect.top + corner * .5, rect.right, rect.bottom));
      c.drawPath(
        f.shift(Offset(0, w * (.010 + .05 * lift))),
        _soft(ink.shadow.withValues(alpha: .55 - .25 * lift), w * (.012 + .03 * lift)),
      );
      c.restore();
    }
    _onFlapPlane(c, () {
      final b = f.getBounds();
      _part(c, 'closed', Rect.fromLTRB(b.left - w * .04, b.top - w * .04, b.right + w * .04, b.bottom + w * .34), (c) {
        c.drawPath(f, _wash(b, [_mix(ink.lift, ink.body, .2), ink.body, _mix(ink.body, ink.deep, .35)]));
        if (fine) {
          _paper(c, f, flapSide: true);
          c.drawPath(_flap(reach, w * (dress == EnvelopeDress.life ? .024 : .016)), _line(ink.gold.withValues(alpha: .5), edge * .5));
          _lace(c);
          _trim(c);
        }
        c.drawPath(f, _line(ink.gold));
        _closure(c, lift, floor: floor);
      });
      if (lift > .001) {
        c.drawPath(f, Paint()..color = Colors.white.withValues(alpha: .10 * lift));
      }
    });
    _string(c, floor: floor, rtl: rtl);
  }
}

class MomentEnvelope extends CustomPainter {
  const MomentEnvelope(this.ink, {this.rtl = false, this.open = 0, this.part, this.name = 0});
  final EnvelopeInk ink;
  final double open;
  final MomentPart? part;

  final bool rtl;

  final double name;

  static Rect body(Size size, double open) {
    final k = Curves.easeInOutCubic.transform(((open - .12) / .6).clamp(0.0, 1.0));
    var low = size.height;
    if (low + math.min(low * .62, size.width * .42) > size.height) {
      low = math.max(size.height / 1.62, size.height - size.width * .42);
    }
    final h = size.height + (low - size.height) * k;
    return Rect.fromLTWH(0, size.height - h, size.width, h);
  }

  @override
  void paint(Canvas c, Size size) {
    final e = EnvelopeArt(ink, body(size, open), open);
    final sheet = Path()..addRRect(RRect.fromRectAndRadius(e.rect, Radius.circular(e.corner)));
    if (part != MomentPart.front && open > 0) e.back(c);
    if (part == MomentPart.back) return;
    if (open <= 0) {
      c.save();
      c.clipPath(sheet);
      _paper(c, e, sheet);
      e._closed(c, floor: _floor(e), rtl: rtl);
      c.restore();
      c.drawPath(sheet, e._line(ink.gold));
      return;
    }
    final pocket = e._pocket();
    c.save();
    c.clipPath(pocket);
    _paper(c, e, pocket);
    c.restore();
    c.drawPath(pocket, e._line(ink.gold));
    if (open <= .5) {
      e._closed(c, floor: _floor(e), rtl: rtl);
    } else {
      e._string(c, floor: _floor(e), rtl: rtl);
    }
  }

  double? _floor(EnvelopeArt e) => name > 0 ? e.rect.bottom - name : null;

  void _paper(Canvas c, EnvelopeArt e, Path area) {
    c.drawPath(area, e._wash(e.rect, [ink.lift, ink.body, _mix(ink.body, ink.deep, .72)], const [0, .42, 1]));
    e._paper(c, area);
    if (ink.dress == EnvelopeDress.eid) e._spray(c, rtl ? -1 : 1);
    e._across(c);
    if (ink.dress == EnvelopeDress.kind && !e.tiny) e._pocketButton(c, floor: _floor(e));
  }

  @override
  bool shouldRepaint(MomentEnvelope old) => old.ink != ink || old.rtl != rtl || old.name != name || old.open != open || old.part != part;
}

enum MomentPart { back, front }

class EnvelopeUnder extends CustomPainter {
  const EnvelopeUnder(this.ink, {this.spread = 1.36, this.drop = .10, this.tilt = -.07, this.radius = 6, this.open = 1});
  final EnvelopeInk ink;
  final double spread, drop, tilt, radius, open;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width * spread, h = w * .60;
    final rect = Rect.fromLTWH(-w / 2, -h, w, h);
    final e = EnvelopeArt(ink, rect, open);
    c.save();
    c.translate(size.width / 2, size.height * (1 + drop));
    c.translate(0, -h / 2);
    c.rotate(tilt);
    c.translate(0, h / 2);
    e..shadow(c)..back(c)..front(c);
    c.restore();
    final s = (size.width * .03).clamp(1.0, 9.0);
    final card = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    c.drawRRect(card.shift(Offset(0, s * .7)), e._soft(ink.shadow.withValues(alpha: .34), s));
    c.drawRRect(card.shift(Offset(0, s * .1)), e._soft(ink.shadow.withValues(alpha: .30), s * .22));
  }

  @override
  bool shouldRepaint(EnvelopeUnder old) =>
      old.ink != ink || old.spread != spread || old.drop != drop || old.tilt != tilt || old.open != open;
}

@immutable
class CardPaper {
  const CardPaper({required this.ground, required this.edge, required this.gold});
  final Color ground, edge, gold;
}

void paintCardBack(Canvas c, Rect r, CardPaper p, double radius) {
  final u = r.width;
  c.drawRRect(
    RRect.fromRectAndCorners(r, topLeft: Radius.circular(radius), topRight: Radius.circular(radius)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_mix(p.ground, Colors.white, .10), p.ground, _mix(p.ground, p.edge, .25)],
      ).createShader(r),
  );
  Paint line(double w, double a) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = p.gold.withValues(alpha: a);
  c.drawRRect(RRect.fromRectAndRadius(r.deflate(u * .035), Radius.circular(radius)), line(math.max(.7, u * .0042), .85));
  c.drawRRect(RRect.fromRectAndRadius(r.deflate(u * .047), Radius.circular(radius * .8)), line(math.max(.5, u * .002), .6));
  final at = r.center;
  c.drawPath(jasmine(at, u * .062), Paint()..color = p.gold);
  c.drawCircle(at, u * .009, Paint()..color = p.ground);
  for (final s in [-1.0, 1.0]) {
    c.drawLine(at + Offset(s * u * .095, 0), at + Offset(s * u * .20, 0), line(math.max(.6, u * .003), .8));
    c.drawCircle(at + Offset(s * u * .215, 0), u * .006, Paint()..color = p.gold);
  }
}

class ArrivalPose {
  const ArrivalPose(this.t, this.card, {this.spread = side});

  final double spread;

  double get tilt => -.06 * ((spread - side) / .3).clamp(0.0, 1.0) * rest;
  final double t;
  final Rect card;

  static double _p(double t, double a, double b, Curve c) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  double get flap => _p(t, .03, .34, Curves.easeInOutCubic);
  double get part => _p(t, .22, .60, Curves.easeInOutCubic);
  double get fold => 1 - _p(t, .50, .93, Curves.easeInOutCubic);
  double get rest => _p(t, .74, 1, Curves.easeInOutCubic);

  static const side = 1.05;
  double get _w => card.width * spread;
  double get _h => math.max(card.height / 2 * 1.05 + card.width * .012, _w * .60);

  static double peek(Size card) => card.height * .10;

  double get _low {
    final reach = math.min(_h * .62, _w * .42);
    return math.max(0, reach + _h / 2 - card.height / 2);
  }

  double get _up => flap <= .5 ? 0 : math.min(_h * .62, _w * .42) * -math.cos(math.pi * flap);

  static (double above, double below) _reach(Size card, double spread) {
    var above = 0.0, below = 0.0;
    for (var i = 0; i <= 25; i++) {
      final p = ArrivalPose(i / 25, Offset.zero & card, spread: spread), e = p.envelope;
      above = math.max(above, p._up - e.top);
      below = math.max(below, e.bottom + math.sin(p.tilt.abs()) * e.width / 2 - card.height);
    }
    return (above, below);
  }

  static ({Size size, double spread, double top}) fit(Size size, Size box) {
    const air = 4.0;
    var spread = (box.width / size.width / 1.03).clamp(side, 1.34), card = size;
    while (true) {
      final (above, below) = _reach(card, spread);
      final fits = above + card.height + below + air * 2 <= box.height;
      final rest = ArrivalPose(1, Offset.zero & card, spread: spread);
      if (spread > side && (!fits || rest._up > rest.envelope.top)) {
        spread = math.max(side, spread - .03);
      } else if (fits || card.width < 40) {
        final spare = math.max(0.0, box.height - above - card.height - below);
        return (size: card, spread: spread, top: above + spare / 2);
      } else {
        card = card * .98;
      }
    }
  }

  Rect get folded => Rect.fromLTWH(
    card.left,
    card.center.dy - card.height / 4 + _low * (1 - part) - card.height / 4 * part,
    card.width,
    card.height / 2,
  );

  Rect get envelope {
    final waiting = Rect.fromCenter(center: card.center + Offset(0, _low), width: _w, height: _h);
    final under = Rect.fromLTWH(card.center.dx - _w / 2, card.center.dy + 1, _w, _h);
    final parted = Rect.lerp(waiting, under, part)!;
    final end = under.translate(0, card.bottom + peek(card.size) - under.bottom);
    return Rect.lerp(parted, end, rest)!;
  }
}

class ArrivalPainter extends SnapshotPainter {
  ArrivalPainter({
    required this.arrival,
    required this.ink,
    required this.paper,
    required this.radius,
    this.ready = true,
    this.spread = ArrivalPose.side,
    this.plates,
    this.apart = false,
  }) {
    arrival.addListener(notifyListeners);
  }

  final bool apart;

  final EnvelopePlates Function(Size envelope)? plates;
  final Animation<double> arrival;
  final EnvelopeInk ink;
  final CardPaper paper;
  final double radius;
  final bool ready;
  final double spread;

  void _turned(Canvas c, ArrivalPose p, void Function(EnvelopeArt e) draw, [EnvelopePlates? plates, Rect? card]) {
    final r = p.envelope;
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.rotate(p.tilt);
    c.translate(-r.center.dx, -r.center.dy);
    draw(EnvelopeArt(ink, r, p.flap, plates: plates, card: card, fold: p.folded.bottom - math.sin(p.tilt.abs()) * p.card.longestSide));
    c.restore();
  }

  @override
  void dispose() {
    arrival.removeListener(notifyListeners);
    super.dispose();
  }

  void cardBack(Canvas c, Rect r, EnvelopePlates? plates, {Rect? under, Color over = const Color(0x00000000)}) {
    void draw(Canvas c) => paintCardBack(c, r, paper, radius);
    if (plates != null) return plates.lay(c, 'card', r.inflate(1), draw, under: under, over: over);
    draw(c);
    if (over.a > 0) c.drawRRect(RRect.fromRectAndCorners(r, bottomLeft: Radius.circular(radius), bottomRight: Radius.circular(radius)), Paint()..color = over);
  }

  void ahead(Canvas c, Rect card, EnvelopePlates plates) {
    _cardShadow(c, card, 1, plates);
    cardBack(c, Rect.fromLTWH(card.left, card.top, card.width, card.height / 2), plates);
  }

  void _cardShadow(Canvas c, Rect r, [double k = 1, EnvelopePlates? plates, Rect? under]) {
    final s = (r.width * .018).clamp(1.0, 9.0), rim = s * 3.8 + radius;
    if (plates != null && r.width > rim * 2 + 2) {
      return plates.shadow(c, r, rim, k, (c, small) => _shadow(c, small, s), radius: radius, under: under);
    }
    _shadow(c, r, s, k);
  }

  void _shadow(Canvas c, Rect r, double s, [double k = 1]) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    c.drawRRect(
      rr.shift(Offset(0, s * .8)),
      Paint()
        ..color = ink.shadow.withValues(alpha: .26 * k)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s),
    );
    c.drawRRect(
      rr.shift(Offset(0, s * .12)),
      Paint()
        ..color = ink.shadow.withValues(alpha: .24 * k)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .22),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset, Size size, PaintingContextCallback painter) {
    final card = offset & size;
    final c = context.canvas;
    if (!apart) resting(c, card);
    if (ready && arrival.value > 0) painter(context, offset);
  }

  void resting(Canvas c, Rect card, {bool parts = false, int? layer}) {
    final open = ready && arrival.value > 0, p = ArrivalPose(open ? 1 : 0, card, spread: spread);
    final from = parts ? plates?.call(p.envelope.size) : null;
    for (var i = layer ?? 0; i <= (layer ?? EnvelopeArt.layers - 1); i++) {
      _turned(c, p, (e) => e.layer(c, i), from);
    }
    if (open && (layer ?? EnvelopeArt.layers - 1) == EnvelopeArt.layers - 1) _cardShadow(c, card, 1, from);
  }

  Rect? _hides(ArrivalPose p, double angle) {
    final card = p.card, unfolded = angle < math.pi / 2, turn = unfolded ? math.sin(angle) : 0.0;
    final aside = radius + 1 + card.width * .1 * turn + math.sin(p.tilt.abs()) * (card.height + card.width);
    final low = p.folded.bottom + (unfolded ? card.height / 2 * math.cos(angle) * (1 - .12 * turn) : 0);
    final hides = Rect.fromLTRB(card.left + aside, p.folded.top + aside, card.right - aside, low - aside);
    return hides.width > 0 && hides.height > 0 ? hides : null;
  }

  @override
  void paintSnapshot(PaintingContext context, Offset offset, Size size, ui.Image image, Size sourceSize, double pixelRatio) {
    final c = context.canvas;
    final card = offset & size;
    final p = ArrivalPose(arrival.value, card, spread: spread);
    final folded = p.folded;
    final parts = plates?.call(p.envelope.size);
    final angle = math.pi * p.fold, turn = math.sin(angle), hides = _hides(p, angle);
    _turned(c, p, (e) => e..shadow(c)..back(c), parts, hides);
    final half = image.height / 2;
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), half);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    const dark = Color(0xff1a1410);
    void upper() => EnvelopePlates.tinted(c, image, src, folded, dark.withValues(alpha: angle > math.pi / 2 ? .26 * (1 - turn * .55) : .07 * turn), paint);

    final open = p.fold < 1, pocket = open ? null : EnvelopeArt(ink, p.envelope, p.flap)._filled;

    void leaf() {
      final hinge = folded.bottom;
      final m = Matrix4.identity()
        ..translateByDouble(card.center.dx, hinge, 0, 1)
        ..multiply(Matrix4.identity()..setEntry(3, 2, 1 / (card.width * 8)))
        ..rotateX(-angle)
        ..translateByDouble(-card.center.dx, -hinge, 0, 1);
      final r = Rect.fromLTWH(card.left, hinge, card.width, card.height / 2);
      c.save();
      c.transform(m.storage);
      if (angle > math.pi / 2) {
        c.save();
        c.translate(0, r.top + r.bottom);
        c.scale(1, -1);
        cardBack(c, r, parts, under: pocket?.shift(Offset(0, card.height / 2)), over: Colors.white.withValues(alpha: .14 * turn));
        c.restore();
      } else {
        EnvelopePlates.tinted(c, image, src.shift(Offset(0, half)), r, dark.withValues(alpha: .20 * turn), paint);
      }
      c.restore();
    }

    if (!open) {
      _cardShadow(c, folded, p.part, parts, pocket);
      leaf();
      _turned(c, p, (e) => e.front(c), parts);
    } else {
      _turned(c, p, (e) => e.front(c), parts, hides);
      if (angle < math.pi / 2) {
        final drop = Rect.fromLTRB(card.left, folded.bottom - 4, card.right, folded.bottom + card.height / 2 * math.cos(angle) + card.width * .06 * turn);
        c.drawRRect(
          RRect.fromRectAndRadius(drop.shift(Offset(0, card.width * .02 * turn)), Radius.circular(radius)),
          Paint()
            ..color = ink.shadow.withValues(alpha: .26 + .1 * turn)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, (card.width * (.018 + .03 * turn)).clamp(1, 22)),
        );
      }
      if (angle <= .0005) {
        _cardShadow(c, card, 1, parts);
        c.drawImageRect(image, Offset.zero & Size(image.width.toDouble(), image.height.toDouble()), card, paint);
        return;
      }
      _cardShadow(c, folded, angle > math.pi / 2 ? 1 : .6, parts);
      upper();
      leaf();
    }
  }

  Rect around(Size size) {
    final card = Offset.zero & size, open = ready && arrival.value > 0;
    final p = ArrivalPose(open ? 1 : 0, card, spread: spread), r = p.envelope;
    final turned = r.inflate(math.sin(p.tilt.abs()) * r.longestSide / 2 + (r.width * .03).clamp(1.5, 12.0) * 5);
    final all = open ? turned.expandToInclude(card.inflate((card.width * .018).clamp(1.0, 9.0) * 5)) : turned;
    return Rect.fromLTRB(all.left.floorToDouble(), all.top.floorToDouble(), all.right.ceilToDouble(), all.bottom.ceilToDouble());
  }

  @override
  bool shouldRepaint(ArrivalPainter old) =>
      old.ready != ready || old.spread != spread || old.ink != ink || old.arrival != arrival || old.apart != apart;
}

class _Resting extends CustomPainter {
  _Resting(this.art, this.layer, {this.parts = false, this.card}) : open = art.ready && art.arrival.value > 0;
  final ArrivalPainter art;
  final int layer;

  final Rect? card;

  final bool parts;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) => art.resting(canvas, card ?? Offset.zero & size, parts: parts, layer: layer);

  @override
  bool shouldRepaint(_Resting old) =>
      old.open != open || old.parts != parts || old.card != card || old.art.spread != art.spread || old.art.ink != art.ink || old.art.radius != art.radius;
}

class CardArrivalStage extends StatefulWidget {
  const CardArrivalStage({
    super.key,
    required this.arrival,
    required this.size,
    required this.paper,
    required this.child,
    this.ready = true,
    this.radius = 6,
    this.spread = ArrivalPose.side,
    this.dress = EnvelopeDress.jumuah,
  });
  final EnvelopeDress dress;
  final double spread;
  final Animation<double> arrival;
  final Size size;
  final CardPaper paper;
  final Widget child;
  final bool ready;
  final double radius;
  @override
  State<CardArrivalStage> createState() => CardArrivalStageState();
}

class CardArrivalStageState extends State<CardArrivalStage> {
  final _card = GlobalKey();
  final _parts = <void Function()>[];
  final _snap = SnapshotController();
  ArrivalPainter? _painter;
  EnvelopePlates? _plates;
  Timer? _ahead, _still;

  int _drawn = EnvelopeArt.layers;

  EnvelopePlates _platesOf(EnvelopeInk ink, Size envelope, double ratio) {
    final size = Size(envelope.width.roundToDouble(), envelope.height.roundToDouble());
    if (_plates?.fits(ink, size, ratio) ?? false) return _plates!;
    _plates?.dispose();
    return _plates = EnvelopePlates(ink, size, ratio);
  }

  Future<void> ahead() async {
    _ahead?.cancel();
    while (_parts.isNotEmpty) {
      _parts.removeAt(0)();
      await RenderHudaAhead.drawn();
      if (!mounted) return;
    }
    final card = _card.currentContext?.findRenderObject();
    if (card is RenderHudaAhead) await card.take();
  }

  void _prepare(EnvelopeInk ink, double ratio, ArrivalPainter painter) {
    _ahead?.cancel();
    final card = Offset.zero & widget.size, waiting = widget.arrival.value <= 0;
    if (card.isEmpty) return;
    void draw(void Function(Canvas c) draw) {
      if (_snap.allowSnapshotting) return;
      final r = ui.PictureRecorder();
      draw(Canvas(r));
      r.endRecording().dispose();
    }

    _parts
      ..clear()
      ..addAll([
        for (final t in const [0.0, .3])
          for (final part in <void Function(EnvelopeArt e, Canvas c)>[
            (e, c) => e.shadow(c),
            (e, c) => e.back(c),
            (e, c) => e.front(c),
          ])
            () => draw((c) {
              final pose = ArrivalPose(t, card, spread: widget.spread);
              part(EnvelopeArt(ink, pose.envelope, pose.flap, plates: _platesOf(ink, pose.envelope.size, ratio)), c);
            }),
        () => draw((c) => painter.ahead(c, card, _platesOf(ink, ArrivalPose(.3, card, spread: widget.spread).envelope.size, ratio))),
      ]);
    void next() {
      if (!mounted || _snap.allowSnapshotting || _parts.isEmpty) return;
      _parts.removeAt(0)();
      _ahead = Timer(const Duration(milliseconds: 24), next);
    }

    _ahead = Timer(Duration(milliseconds: waiting ? 340 : 700), next);
  }

  @override
  void initState() {
    super.initState();
    widget.arrival.addListener(_tick);
    _tick();
  }

  bool _closed = false, _moving = false;

  void _tick() {
    final v = widget.arrival.value;
    final moving = widget.ready && v > 0 && v < 1, closed = v <= 0;
    _snap.allowSnapshotting = moving;
    if (closed == _closed && moving == _moving) return;
    _still?.cancel();
    _still = null;
    _drawn = _moving && !moving && !closed ? 0 : EnvelopeArt.layers;
    if (_drawn == 0) _still = Timer(const Duration(milliseconds: 260), _draw);
    _closed = closed;
    _moving = moving;
    if (_painter != null) setState(() {});
  }

  void _draw() {
    setState(() => _drawn++);
    _still = _drawn < EnvelopeArt.layers ? Timer(const Duration(milliseconds: 36), _draw) : null;
  }

  @override
  void didUpdateWidget(CardArrivalStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.arrival != widget.arrival) {
      oldWidget.arrival.removeListener(_tick);
      widget.arrival.addListener(_tick);
    }
    _tick();
  }

  @override
  void dispose() {
    widget.arrival.removeListener(_tick);
    _ahead?.cancel();
    _still?.cancel();
    _painter?.dispose();
    _plates?.dispose();
    _snap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _painter, ratio = MediaQuery.devicePixelRatioOf(context);
    final ink = EnvelopeInk.of(context.tokens, night: Theme.of(context).brightness == Brightness.dark, dress: widget.dress);
    final painter = _painter = ArrivalPainter(
      arrival: widget.arrival,
      ink: ink,
      plates: (envelope) => _platesOf(ink, envelope, ratio),
      paper: widget.paper,
      radius: widget.radius,
      ready: widget.ready,
      spread: widget.spread,
      apart: true,
    );
    if (old?.ink != ink || old?.spread != widget.spread) _prepare(ink, ratio, painter);
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    final around = painter.around(widget.size), card = -around.topLeft & widget.size;
    return SizedBox.fromSize(
      size: widget.size,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (!_moving)
            Positioned.fromRect(
              key: ValueKey(('resting', ink, _closed || !widget.ready)),
              rect: around,
              child: HudaStill(
                settle: const Duration(milliseconds: 160),
                live: _drawn < EnvelopeArt.layers,
                hidden: _closed || !widget.ready ? null : card.deflate(widget.radius + 2),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = 0; i < EnvelopeArt.layers; i++)
                      i < _drawn
                          ? HudaStill(key: ValueKey(i), settle: Duration.zero, alone: true, child: CustomPaint(painter: _Resting(painter, i, card: card)))
                          : CustomPaint(key: ValueKey(i), painter: _Resting(painter, i, card: card, parts: true)),
                  ],
                ),
              ),
            ),
          SnapshotWidget(
            key: const ValueKey('card'),
            controller: _snap,
            mode: SnapshotMode.forced,
            painter: painter,
            child: TickerMode(enabled: !_closed, child: HudaAhead(key: _card, child: widget.child)),
          ),
        ],
      ),
    );
  }
}

class EnvelopeMark extends CustomPainter {
  const EnvelopeMark(this.ink, {this.card = true, this.open = 1, this.press = 0, this.tilt = 0, this.rtl = false});
  final EnvelopeInk ink;
  final double open, press, tilt;
  final bool rtl, card;

  @override
  void paint(Canvas c, Size size) {
    double p(double a, double b) => Curves.easeInOut.transform(((open - a) / (b - a)).clamp(0.0, 1.0));
    final w = math.min(size.width * .94, size.height * .92), h = w * .66;
    final flap = p(0, .5), rise = p(.3, 1);
    c.save();
    c.translate(size.width / 2, size.height / 2);
    if (rtl) c.scale(-1, 1);
    c.rotate(tilt);
    final r = Rect.fromLTWH(-w / 2, size.height / 2 - h - size.height * .04, w, h);
    final e = EnvelopeArt(ink, r, flap);
    e.back(c);
    final cw = w * .70, ch = w * .64;
    final top = r.top + h * .12 - (h * (w < 64 ? .70 : .56) + press * h * .06) * rise;
    final sheet = Rect.fromLTWH(-cw / 2, top, cw, ch);
    if (card) _sheet(c, e, sheet, r, w, ch, rise, size);
    e.front(c);
    c.restore();
  }

  void _sheet(Canvas c, EnvelopeArt e, Rect card, Rect r, double w, double ch, double rise, Size size) {
    c.save();
    c.clipRect(Rect.fromLTRB(-w, -size.height, w, r.bottom - 1));
    c.translate(0, card.center.dy);
    c.rotate(.10 * rise);
    c.translate(0, -card.center.dy);
    final rr = RRect.fromRectAndRadius(card, Radius.circular(w * .03));
    c.drawRRect(rr, Paint()..color = ink.ivory);
    c.drawRRect(rr, Paint()..style = PaintingStyle.stroke..strokeWidth = e.edge..color = _mix(ink.gold, ink.goldDark, .35));
    final at = Offset(0, card.top + ch * .36);
    c.drawPath(jasmine(at, w * .155), Paint()..color = ink.body);
    c.drawCircle(at, w * .032, Paint()..color = ink.gold);
    c.restore();
  }

  @override
  bool shouldRepaint(EnvelopeMark old) =>
      old.open != open || old.press != press || old.ink != ink || old.rtl != rtl || old.tilt != tilt;
}
