import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

enum FoldPosture {
  none,

  flat,

  halfOpened,
}

@immutable
class FoldInfo {
  const FoldInfo._(this.posture, this.bounds, this.separatorAxis);

  static const none = FoldInfo._(FoldPosture.none, Rect.zero, null);

  factory FoldInfo.of(BuildContext context) => FoldInfo.fromFeatures(
    MediaQuery.displayFeaturesOf(context),
    MediaQuery.sizeOf(context),
  );

  factory FoldInfo.fromFeatures(List<DisplayFeature> features, Size window) {
    final windowRect = Offset.zero & window;
    for (final feature in features) {
      if (feature.type != DisplayFeatureType.fold &&
          feature.type != DisplayFeatureType.hinge) {
        continue;
      }
      final bounds = feature.bounds;
      if (!bounds.overlaps(windowRect)) continue;
      final Axis axis;
      if (bounds.height >= window.height - 1 && bounds.width < window.width) {
        axis = Axis.vertical;
      } else if (bounds.width >= window.width - 1) {
        axis = Axis.horizontal;
      } else {
        continue;
      }
      return FoldInfo._(
        feature.state == DisplayFeatureState.postureHalfOpened
            ? FoldPosture.halfOpened
            : FoldPosture.flat,
        bounds,
        axis,
      );
    }
    return none;
  }

  final FoldPosture posture;
  final Rect bounds;
  final Axis? separatorAxis;

  bool get hasFold => posture != FoldPosture.none;
  bool get isHalfOpened => posture == FoldPosture.halfOpened;

  bool get isBook => isHalfOpened && separatorAxis == Axis.vertical;

  bool get isTabletop => isHalfOpened && separatorAxis == Axis.horizontal;

  bool get splitsHorizontally => separatorAxis == Axis.vertical;

  bool get avoided => isHalfOpened || bounds.shortestSide > 0;

  double get start => separatorAxis == Axis.vertical ? bounds.left : bounds.top;
  double get end =>
      separatorAxis == Axis.vertical ? bounds.right : bounds.bottom;

  @override
  bool operator ==(Object other) =>
      other is FoldInfo &&
      other.posture == posture &&
      other.bounds == bounds &&
      other.separatorAxis == separatorAxis;

  @override
  int get hashCode => Object.hash(posture, bounds, separatorAxis);

  @override
  String toString() => hasFold
      ? 'FoldInfo(${posture.name}, ${separatorAxis!.name}, $bounds)'
      : 'FoldInfo.none';
}

extension FoldContext on BuildContext {
  FoldInfo get fold => FoldInfo.of(this);
}
