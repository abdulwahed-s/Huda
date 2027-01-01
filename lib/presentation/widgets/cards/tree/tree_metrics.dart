import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:huda/core/layout/fold.dart';

import '../envelope.dart';
import 'tree_play.dart';

/// Where everything stands in the header of the Cards page, for a window.
/// Places run from the reading side; the scene mirrors itself in Arabic.
@immutable
class TreeMetrics {
  const TreeMetrics._({required this.height, required this.top, required this.words, required this.card, required this.at, required this.place});

  factory TreeMetrics.of(BuildContext context, {required double gutter, bool fills = false}) {
    final size = MediaQuery.sizeOf(context), top = MediaQuery.paddingOf(context).top;
    final fold = context.fold;
    final split = fold.avoided && fold.splitsHorizontally;
    final roomy = size.width >= 840 || fills && size.width >= 600;
    final mid = size.width >= 600, short = size.height < 480;
    final height = fills
        ? size.height
        : short
        ? math.min(300.0, size.height * .82)
        : roomy
        ? (size.height * .63).clamp(440.0, 680.0)
        : mid
        ? math.min(560.0, size.height * .58)
        : top + (size.height < 700 ? 300 : 356);
    final foot = roomy ? 40.0 : 26.0;
    var x = size.width * (roomy ? .71 : mid ? .66 : .665);
    var card = short || fills
        ? (height * .42).clamp(84.0, 132.0)
        : roomy
        ? 132.0
        : mid
        ? (height * .22).clamp(84.0, 124.0)
        : size.height < 700
        ? 78.0
        : 92.0;
    final below = short || fills ? height * .16 : roomy ? 74.0 : mid ? math.min(70.0, height * .16) : 50.0;
    // A tree in full flower stays clear of the bar and its search field.
    final clear = top + (roomy && !short && !fills ? 62 : mid ? 20 : 8);
    var h = math.min(
      roomy
          ? height * .74
          : mid
          ? height * .66
          : (height - top) * .69,
      (height - foot - below - clear) / TreePlace.crown,
    );
    var room = card * _spread;
    double left;
    if (split) {
      // The tree on the far page of a book, its envelope on the near one.
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final near = rtl ? size.width - fold.end : fold.start;
      final far = near + fold.end - fold.start;
      x = (far + size.width) / 2;
      h = math.min(h, (size.width - far) / TreePlace.span);
      card = math.min(card, near * .4);
      room = card * _spread;
      left = (near - room) / 2;
    } else {
      left = roomy ? x - h * .44 - room : mid ? size.width * .30 - room / 2 : gutter + room * .02 + 6;
    }
    final base = Offset(x, height - foot - below);
    final at = Offset(left + (room - card) / 2, height - foot - card * 1.25 * 1.10 - (roomy ? 14 : 8));
    final sealed = ArrivalPose(0, at & Size(card, card * 1.25), spread: _spread).envelope;
    return TreeMetrics._(
      height: height,
      top: top,
      words: roomy && !split && _fits(context, fills),
      card: Size(card, card * 1.25),
      at: at,
      place: TreePlace(
        base: base,
        height: h,
        horizon: base.dy - h * .13,
        foot: foot,
        sun: Offset(split ? x - h * .62 : size.width * (short ? .345 : mid && !roomy ? .44 : .405), base.dy - h * (roomy ? .26 : .22)),
        moon: Offset(split ? x - h * .60 : size.width * (roomy ? .42 : .37), roomy ? math.max(top + 20, height * .24) : math.max(top + 18, 40)),
        seal: Offset(sealed.center.dx, sealed.top + math.min(sealed.height * .62, sealed.width * .42)),
      ),
    );
  }

  /// Large text moves today's words out of the scene; on a table there is
  /// room for them up to a point.
  static bool _fits(BuildContext context, bool fills) =>
      MediaQuery.textScalerOf(context).scale(10) <= (fills ? 17 : 13.75);

  /// Whether today's words stand in the scene above a table's hinge.
  static bool wordsOnTable(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 600 && _fits(context, true);

  /// The envelope's width over the card's.
  static const _spread = 1.34;
  double get spread => _spread;

  final double height, top;

  /// Whether today's words stand in the scene, or on the page under it.
  final bool words;

  /// The size of today's card and its corner in the scene.
  final Size card;
  final Offset at;
  final TreePlace place;
}
