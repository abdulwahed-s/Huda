import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art.dart' show Tint, grad, haze, mix, motif;
import '../kit.dart';
import '../palette.dart';

part 'iznik.dart';
part 'light.dart';

// The first lantern night and İznik blossoms. The Mushaf style, the Huda AI
// card and the prayer calendar are laid out around these flowers; the share
// styles that took their names are painted anew (see art.dart).

const lantern = [
  Palette('midnight', true, '10243e 04132a fff4de d0dde1 f8d18a 60afa5 096a70 f89d78 ffffca'),
  Palette('dawn', false, 'fff4df f2b6a3 432630 654046 bd8027 6a9582 624058 d96363 ffffee'),
];
const flowers = [
  Palette('porcelain', false, 'fffef6 bcdde1 092e65 294a75 b68124 009d9b 144798 e44634 fffff8'),
  Palette('cobalt', true, '123a80 071b4e fffbe6 d0e8fd f5cb72 26c4c0 82bbf6 ff664b fffff6'),
];
const leaf = [
  Palette('parchment', false, 'fffaed e7d9bd 192b28 4b534b b78529 55735c 233b33 be7041 fffefa'),
  Palette('ink', true, '142926 081715 fff5e4 d0d5c9 f4c573 8eb299 15352c e99167 ffffce'),
];

enum ClassicArt { sprigs, iznik }

class ClassicScene extends CustomPainter {
  ClassicScene(this.d, this.m, this.rtl, {this.long = false, this.ai = false, this.crop = false});
  final ClassicArt d;
  final Palette m;
  final bool rtl, long, ai, crop;

  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.save();
    c.clipRect(r);
    c.drawRect(r, grad(r, [m.edge, m.base, m.base, m.edge]));
    haze(c, Offset(180, s.height * .42), 255, s.height * .7, m.light, m.dark ? 0.035 : .5);
    if (!rtl) {
      c.translate(360, 0);
      c.scale(-1, 1);
    }
    switch (d) {
      case ClassicArt.sprigs:
        night(c, s);
      case ClassicArt.iznik:
        tileFlowers(c, s);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(ClassicScene old) =>
      old.d != d || old.m != m || old.rtl != rtl || old.long != long || old.ai != ai || old.crop != crop;
}

/// The rose between two fine lines that parts the texts, and the ring behind
/// a number.
class ClassicDetail extends CustomPainter {
  ClassicDetail(this.m, {this.divider = false});
  final Palette m;
  final bool divider;

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.shortestSide * .48;
    final g = m.gold;
    if (divider) {
      for (final sign in [-1, 1]) {
        c.drawLine(o + Offset(sign * 12, 0), o + Offset(sign * 40, 0), stroke(g.at(.66), .6));
      }
      rose(c, o, r, 0, m);
      return;
    }
    glow(c, o, r * 1.25, g, .2);
    c.drawCircle(o, r * .79, stroke(g, .75));
    for (var i = 0; i < 5; i++) {
      c.drawCircle(polar(o, r * .95, i * pi * 2 / 5 - pi / 2), r * .058, fill(g));
    }
  }

  @override
  bool shouldRepaint(ClassicDetail old) => old.m != m || old.divider != divider;
}
