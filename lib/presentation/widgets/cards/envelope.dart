import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_shelves.dart';

import 'cards_identity.dart' show jasmine;

part 'envelope_crafts.dart';
part 'envelope_dress.dart';

// The one envelope every card surface shares, and the card rising out of
// it. Its [EnvelopeDress] says which moment it is for. The house paper
// takes tokens only; the others keep their own printed colours.

Color _mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;

/// The envelope's papers and gilt, from the theme.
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

  /// [onChrome] lifts the house paper off a chrome ground; [night] lowers
  /// the pale papers a little on dark pages.
  factory EnvelopeInk.of(HudaTokens t, {bool onChrome = false, bool night = false, EnvelopeDress dress = EnvelopeDress.jumuah}) {
    if (dress != EnvelopeDress.jumuah) return _dressed(dress, night: night);
    final body = onChrome ? _mix(t.chromeEnd, Colors.white, .10) : t.chromeEnd;
    // Gold's own saturation is 0.6; a quieter metal (silver) stays quieter,
    // or it would turn blue.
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

  /// The envelope [cardId] goes in, for the page it is on.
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

/// Draws the envelope in [rect]. [flap] is 0 sealed, 1 fully open. The back
/// (its inside and the open flap) goes behind the card, the front (the
/// pocket, and the flap while it is still closing over it) before it.
class EnvelopeArt {
  EnvelopeArt(this.ink, this.rect, this.flap);
  final EnvelopeInk ink;
  final Rect rect;
  final double flap;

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

  /// The flap from the hinge to its tip, in the dress's own cut, [inset]
  /// all round.
  Path _flap(double length, [double inset = 0]) =>
      _cut(rect.left + inset * 1.9, rect.right - inset * 1.9, rect.top + inset * .55, rect.top + length - inset * 1.35);

  /// Jasmines in a half-drop repeat, clipped to [area].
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
    final r = RRect.fromRectAndRadius(rect, Radius.circular(corner));
    c.drawRRect(r.shift(Offset(0, s * .85)), _soft(ink.shadow.withValues(alpha: .20), s));
    c.drawRRect(r.shift(Offset(0, s * .22)), _soft(ink.shadow.withValues(alpha: .22), s * .3));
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
    final inside = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(corner)));
    _lining(c, inside);
    // The mouth sits in its own shade.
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
    if (flap > .5) _open(c);
  }

  /// The flap's inside: its paper edge, then the lining.
  void _open(Canvas c) {
    _onFlapPlane(c, () {
      final f = _flap(reach);
      c.drawPath(f, _wash(f.getBounds(), [ink.body, ink.lift]));
      if (!tiny) {
        final lining = _flap(reach, w * .022);
        _lining(c, lining, up: reach);
        c.drawPath(lining, _line(ink.gold.withValues(alpha: .7), edge * .6));
      } else {
        c.drawPath(f, _wash(f.getBounds(), [ink.body, ink.deep]));
      }
      c.drawPath(f, _line(ink.gold));
      final shade = math.sin(math.pi * flap);
      c.drawPath(f, Paint()..color = ink.shadow.withValues(alpha: .4 * shade));
    });
  }

  /// The front: its two sides fall to a soft notch in the middle.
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
    final neck = reach * .78, fold = math.max(h * .455, h - neck - w * .035);
    final s = w * .05;
    final pocket = _pocket();
    c.drawPath(pocket, _wash(rect, [ink.lift, ink.body, _mix(ink.body, ink.deep, .72)], const [0, .42, 1]));
    _paper(c, pocket);
    c.drawPath(pocket, _line(ink.gold));

    // The bottom fold lies over the two sides.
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
      // A second, finer rule inside the fold.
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
      if (flap > .5) _string(c);
    } else if (!_unstudded.contains(dress) && (flap > .5 || tiny)) {
      _stud(c, Offset(cx, rect.top + fold + h * .055));
    }
    if (flap <= .5) _closed(c);
  }

  static const _unstudded = {EnvelopeDress.eid, EnvelopeDress.dear, EnvelopeDress.heavy, EnvelopeDress.sky};

  /// The small gilt stud the flap closes on.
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

  /// Where the pocket's button sits, and its size. With a name written
  /// below [floor] it stays above that, and gets smaller when the space up
  /// to the pocket's edge is.
  (Offset, double) held(double? floor) {
    final r = (w * .042).clamp(3.2, 20.0);
    final y = rect.top + reach + r * 1.7;
    if (floor == null || y + r * 1.15 <= floor) return (Offset(cx, y), r);
    final small = ((floor - rect.top - reach * .78) / 1.25).clamp(0.0, r);
    return (Offset(cx, floor - small * 1.15), small);
  }

  /// Where the tassel hangs from, and its size: shorter over a name whose
  /// top is at [floor].
  (Offset, double) hung(double? floor) {
    final at = Offset(cx, rect.top + reach - w * .012), s = (w * .15).clamp(9.0, 58.0);
    return (at, floor == null ? s : ((floor - at.dy) / 1.16).clamp(0.0, s));
  }

  void _closed(Canvas c, {double? floor, bool rtl = false}) {
    // The flap's shade on the pocket reaches further as it lifts.
    final lift = math.sin(math.pi * flap);
    final f = _flap(reach);
    if (!tiny) {
      c.save();
      c.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(corner)));
      c.drawPath(
        f.shift(Offset(0, w * (.010 + .05 * lift))),
        _soft(ink.shadow.withValues(alpha: .55 - .25 * lift), w * (.012 + .03 * lift)),
      );
      c.restore();
    }
    _onFlapPlane(c, () {
      c.drawPath(f, _wash(f.getBounds(), [_mix(ink.lift, ink.body, .2), ink.body, _mix(ink.body, ink.deep, .35)]));
      if (fine) {
        _paper(c, f, flapSide: true);
        c.drawPath(_flap(reach, w * (dress == EnvelopeDress.life ? .024 : .016)), _line(ink.gold.withValues(alpha: .5), edge * .5));
        _lace(c);
        _trim(c);
      }
      c.drawPath(f, _line(ink.gold));
      _closure(c, lift, floor: floor);
      if (lift > .001) {
        c.drawPath(f, Paint()..color = Colors.white.withValues(alpha: .10 * lift));
      }
    });
    _string(c, floor: floor, rtl: rtl);
  }
}

/// A moment as an envelope as big as its place, its lower part kept plain
/// for the name. [open] lowers its mouth and lifts the flap into the room
/// that leaves, so it opens without growing. [part] paints only what is
/// behind the cards coming out of it, or only what is before them.
class MomentEnvelope extends CustomPainter {
  const MomentEnvelope(this.ink, {this.rtl = false, this.open = 0, this.part, this.name = 0});
  final EnvelopeInk ink;
  final double open;
  final MomentPart? part;

  /// The name starts at the right; ornament keeps to the other side.
  final bool rtl;

  /// How far up from its foot the name reaches; no closure lies on it.
  final double name;

  /// Its body in [size]: the whole of it shut, lower once open.
  static Rect body(Size size, double open) {
    final k = Curves.easeInOutCubic.transform(((open - .12) / .6).clamp(0.0, 1.0));
    var low = size.height;
    // The flap stands .62 of the body, or .42 of its width, above it.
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

/// A card resting on its open envelope: the maker's last frame, for
/// pictures of a card anywhere else. [spread] is the envelope's width over
/// the card's.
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

/// The folded card's outside: its own paper, a gilt rule and a jasmine.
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

/// Where everything is at [t], for a card at [card].
///
/// Inside, the card is folded in half, so whatever its shape it is smaller
/// than its envelope. It rises to where its upper half belongs, then its
/// lower half opens down in front of the pocket. That is why nothing ever
/// has to be drawn over the words.
class ArrivalPose {
  const ArrivalPose(this.t, this.card, {this.spread = side});

  /// The envelope's width over the card's: as wide as its place allows.
  final double spread;

  /// It settles at a slight angle where there is room for one.
  double get tilt => -.06 * ((spread - side) / .3).clamp(0.0, 1.0) * rest;
  final double t;
  final Rect card;

  static double _p(double t, double a, double b, Curve c) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  double get flap => _p(t, .03, .34, Curves.easeInOutCubic);
  double get part => _p(t, .22, .60, Curves.easeInOutCubic);
  /// 1 folded shut, 0 open flat.
  double get fold => 1 - _p(t, .50, .93, Curves.easeInOutCubic);
  double get rest => _p(t, .74, 1, Curves.easeInOutCubic);

  static const side = 1.05;
  double get _w => card.width * spread;
  double get _h => math.max(card.height / 2 * 1.05 + card.width * .012, _w * .60);

  /// How far the resting envelope shows under the card.
  static double peek(Size card) => card.height * .10;

  /// Waiting, it sits low enough for its flap to open within the card's
  /// own place, never over what is above it.
  double get _low {
    final reach = math.min(_h * .62, _w * .42);
    return math.max(0, reach + _h / 2 - card.height / 2);
  }

  /// How far the open flap stands above its hinge.
  double get _up => flap <= .5 ? 0 : math.min(_h * .62, _w * .42) * -math.cos(math.pi * flap);

  /// How far the envelope reaches above and below a [card] on its way.
  static (double above, double below) _reach(Size card, double spread) {
    var above = 0.0, below = 0.0;
    for (var i = 0; i <= 25; i++) {
      final p = ArrivalPose(i / 25, Offset.zero & card, spread: spread), e = p.envelope;
      above = math.max(above, p._up - e.top);
      below = math.max(below, e.bottom + math.sin(p.tilt.abs()) * e.width / 2 - card.height);
    }
    return (above, below);
  }

  /// The card and envelope that fit [box] through the whole arrival, for a
  /// card of [size]: the envelope as wide as looks right, the card smaller
  /// only when even a close one would run over. [top] is the card's own.
  static ({Size size, double spread, double top}) fit(Size size, Size box) {
    const air = 4.0;
    var spread = (box.width / size.width / 1.03).clamp(side, 1.34), card = size;
    while (true) {
      final (above, below) = _reach(card, spread);
      final fits = above + card.height + below + air * 2 <= box.height;
      // At rest the flap stays behind the card where it can.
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

/// Paints the arrival around [card]. Used live by a [SnapshotWidget]: the
/// real card is rasterised once and moved as paper.
class ArrivalPainter extends SnapshotPainter {
  ArrivalPainter({
    required this.arrival,
    required this.ink,
    required this.paper,
    required this.radius,
    this.ready = true,
    this.spread = ArrivalPose.side,
  }) {
    arrival.addListener(notifyListeners);
  }
  final Animation<double> arrival;
  final EnvelopeInk ink;
  final CardPaper paper;
  final double radius;
  final bool ready;
  final double spread;

  /// The envelope, turned a little about its middle.
  void _turned(Canvas c, ArrivalPose p, void Function(EnvelopeArt e) draw) {
    final r = p.envelope;
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.rotate(p.tilt);
    c.translate(-r.center.dx, -r.center.dy);
    draw(EnvelopeArt(ink, r, p.flap));
    c.restore();
  }

  @override
  void dispose() {
    arrival.removeListener(notifyListeners);
    super.dispose();
  }

  void _cardShadow(Canvas c, Rect r, [double k = 1]) {
    final s = (r.width * .018).clamp(1.0, 9.0);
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

  /// Not moving: sealed while the card is prepared, or at rest under it.
  @override
  void paint(PaintingContext context, Offset offset, Size size, PaintingContextCallback painter) {
    final card = offset & size;
    final c = context.canvas;
    if (!ready || arrival.value <= 0) {
      _turned(c, ArrivalPose(0, card, spread: spread), (e) => e..shadow(c)..back(c)..front(c));
      return;
    }
    _turned(c, ArrivalPose(1, card, spread: spread), (e) => e..shadow(c)..back(c)..front(c));
    _cardShadow(c, card);
    painter(context, offset);
  }

  @override
  void paintSnapshot(PaintingContext context, Offset offset, Size size, ui.Image image, Size sourceSize, double pixelRatio) {
    final c = context.canvas;
    final card = offset & size;
    final p = ArrivalPose(arrival.value, card, spread: spread);
    final folded = p.folded;
    _turned(c, p, (e) => e..shadow(c)..back(c));
    final half = image.height / 2;
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), half);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final clip = RRect.fromRectAndCorners(folded, topLeft: Radius.circular(radius), topRight: Radius.circular(radius));
    final angle = math.pi * p.fold;
    final turn = math.sin(angle);
    // The upper half: hidden under the fold until it opens.
    void upper() {
      c.save();
      c.clipRRect(clip);
      c.drawImageRect(image, src, folded, paint);
      if (angle > math.pi / 2) {
        c.drawRect(folded, Paint()..color = const Color(0xff1a1410).withValues(alpha: .26 * (1 - turn * .55)));
      } else {
        c.drawRect(folded, Paint()..color = const Color(0xff1a1410).withValues(alpha: .07 * turn));
      }
      c.restore();
    }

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
        // Its outside, upright while folded up.
        c.save();
        c.translate(0, r.top + r.bottom);
        c.scale(1, -1);
        paintCardBack(c, r, paper, radius);
        c.restore();
        c.drawRRect(RRect.fromRectAndCorners(r, bottomLeft: Radius.circular(radius), bottomRight: Radius.circular(radius)), Paint()..color = Colors.white.withValues(alpha: .14 * turn));
      } else {
        c.clipRRect(RRect.fromRectAndCorners(r, bottomLeft: Radius.circular(radius), bottomRight: Radius.circular(radius)));
        c.drawImageRect(image, src.shift(Offset(0, half)), r, paint);
        c.drawRect(r, Paint()..color = const Color(0xff1a1410).withValues(alpha: .20 * turn));
      }
      c.restore();
    }

    final open = p.fold < 1;
    if (!open) {
      _cardShadow(c, folded, p.part);
      leaf();
      _turned(c, p, (e) => e.front(c));
    } else {
      // From here the card is out: it opens over the pocket.
      _turned(c, p, (e) => e.front(c));
      if (angle < math.pi / 2) {
        // What the opening half throws on the envelope under it.
        final drop = Rect.fromLTRB(card.left, folded.bottom - 4, card.right, folded.bottom + card.height / 2 * math.cos(angle) + card.width * .06 * turn);
        c.drawRRect(
          RRect.fromRectAndRadius(drop.shift(Offset(0, card.width * .02 * turn)), Radius.circular(radius)),
          Paint()
            ..color = ink.shadow.withValues(alpha: .26 + .1 * turn)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, (card.width * (.018 + .03 * turn)).clamp(1, 22)),
        );
      }
      if (angle <= .0005) {
        // Open flat: one sheet, no crease.
        _cardShadow(c, card);
        c.save();
        c.clipRRect(RRect.fromRectAndRadius(card, Radius.circular(radius)));
        c.drawImageRect(image, Offset.zero & Size(image.width.toDouble(), image.height.toDouble()), card, paint);
        c.restore();
        return;
      }
      _cardShadow(c, folded, angle > math.pi / 2 ? 1 : .6);
      upper();
      leaf();
    }
  }

  @override
  bool shouldRepaint(ArrivalPainter old) =>
      old.ready != ready || old.spread != spread || old.ink != ink || old.arrival != arrival;
}

/// The card and its envelope. [size] is the card's own size.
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
  State<CardArrivalStage> createState() => _CardArrivalStageState();
}

class _CardArrivalStageState extends State<CardArrivalStage> {
  final _snap = SnapshotController();
  ArrivalPainter? _painter;

  @override
  void initState() {
    super.initState();
    widget.arrival.addListener(_tick);
    _tick();
  }

  void _tick() {
    final v = widget.arrival.value;
    _snap.allowSnapshotting = widget.ready && v > 0 && v < 1;
  }

  @override
  void didUpdateWidget(CardArrivalStage old) {
    super.didUpdateWidget(old);
    if (old.arrival != widget.arrival) {
      old.arrival.removeListener(_tick);
      widget.arrival.addListener(_tick);
    }
    _tick();
  }

  @override
  void dispose() {
    widget.arrival.removeListener(_tick);
    _painter?.dispose();
    _snap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _painter;
    _painter = ArrivalPainter(
      arrival: widget.arrival,
      ink: EnvelopeInk.of(context.tokens, night: Theme.of(context).brightness == Brightness.dark, dress: widget.dress),
      paper: widget.paper,
      radius: widget.radius,
      ready: widget.ready,
      spread: widget.spread,
    );
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    return SizedBox.fromSize(
      size: widget.size,
      child: SnapshotWidget(
        controller: _snap,
        mode: SnapshotMode.forced,
        painter: _painter!,
        child: widget.child,
      ),
    );
  }
}

/// The mark: the same envelope, with a written card standing in it. For
/// Home's button, headers and empty states. [open] runs 0 sealed to 1.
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
