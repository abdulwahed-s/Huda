import 'dart:math' as math;

import 'package:flutter/widgets.dart';

@immutable
class CombinedTextScaler extends TextScaler {
  const CombinedTextScaler({
    required this.device,
    required this.factor,
    this.maxScale = interfaceMaxScale,
  });

  static const double interfaceMaxScale = 2.0;

  final TextScaler device;

  final double factor;

  final double? maxScale;

  CombinedTextScaler get uncapped =>
      CombinedTextScaler(device: device, factor: factor, maxScale: null);

  @override
  double scale(double fontSize) {
    final scaled = device.scale(fontSize * factor);
    final cap = maxScale;
    return cap == null ? scaled : math.min(scaled, fontSize * cap);
  }

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is CombinedTextScaler &&
      other.device == device &&
      other.factor == factor &&
      other.maxScale == maxScale;

  @override
  int get hashCode => Object.hash(device, factor, maxScale);

  @override
  String toString() =>
      'CombinedTextScaler($device × $factor${maxScale == null ? '' : ', ≤ $maxScale×'})';
}

double migrateTextScaleToRelative(
  double saved, {
  required double deviceScale,
  double min = 0.5,
  double max = 2.0,
}) {
  if (!saved.isFinite || !deviceScale.isFinite || deviceScale <= 0) {
    return 1.0;
  }
  return (saved / deviceScale).clamp(min, max);
}
