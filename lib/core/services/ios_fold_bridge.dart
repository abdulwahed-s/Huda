import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/core/utils/platform_utils.dart';

class IOSFoldDisplayFeatures extends StatefulWidget {
  const IOSFoldDisplayFeatures({super.key, required this.child, this.enabled});

  final Widget child;

  final bool? enabled;

  static const channel = MethodChannel('com.aw.huda/fold');

  static List<DisplayFeature> parse(Object? payload) {
    if (payload is! Map) return const [];
    final hinge = payload['hinge'];
    final posture = switch (hinge is Map ? hinge['status'] : null) {
      'partiallyOpen' => DisplayFeatureState.postureHalfOpened,
      'fullyOpen' => DisplayFeatureState.postureFlat,
      _ => DisplayFeatureState.unknown,
    };
    final regions = payload['regions'];
    if (regions is! List) return const [];
    final features = <DisplayFeature>[];
    for (final region in regions) {
      if (region is! Map) continue;
      final active = region['active'] == true;
      final flatFold =
          !active &&
          region['kind'] == 'division' &&
          posture == DisplayFeatureState.postureFlat;
      if (!active && !flatFold) continue;
      final type = switch (region['kind']) {
        'division' => DisplayFeatureType.fold,
        'occlusion' => DisplayFeatureType.cutout,
        _ => null,
      };
      final bounds = _bounds(region);
      if (type == null || bounds == null) continue;
      final flat =
          type == DisplayFeatureType.fold &&
          posture == DisplayFeatureState.postureFlat;
      features.add(
        DisplayFeature(
          bounds: flat ? _crease(bounds) : bounds,
          type: type,
          state: type == DisplayFeatureType.fold
              ? posture
              : DisplayFeatureState.unknown,
        ),
      );
    }
    return features;
  }

  static Rect _crease(Rect band) => band.height >= band.width
      ? Rect.fromLTWH(band.center.dx, band.top, 0, band.height)
      : Rect.fromLTWH(band.left, band.center.dy, band.width, 0);

  static Rect? _bounds(Map region) {
    final [left, top, width, height] = [
      for (final key in const ['left', 'top', 'width', 'height'])
        switch (region[key]) {
          final num value when value.isFinite => value.toDouble(),
          _ => double.nan,
        },
    ];
    if ([left, top, width, height].any((value) => value.isNaN)) return null;
    if (width < 0 || height < 0) return null;
    return Rect.fromLTWH(left, top, width, height);
  }

  @override
  State<IOSFoldDisplayFeatures> createState() => _IOSFoldDisplayFeaturesState();
}

class _IOSFoldDisplayFeaturesState extends State<IOSFoldDisplayFeatures> {
  List<DisplayFeature> _features = const [];
  late final bool _enabled = widget.enabled ?? PlatformUtils.isIOS;

  @override
  void initState() {
    super.initState();
    if (_enabled) _listen();
  }

  void _listen() {
    IOSFoldDisplayFeatures.channel.setMethodCallHandler((call) async {
      if (call.method == 'stateChanged') _apply(call.arguments);
    });
    unawaited(
      IOSFoldDisplayFeatures.channel
          .invokeMethod<Object?>('getState')
          .then(_apply)
          .catchError((Object error) {
            debugPrint('iOS fold bridge unavailable: $error');
          }),
    );
  }

  void _apply(Object? payload) {
    final features = IOSFoldDisplayFeatures.parse(payload);
    if (!mounted || listEquals(features, _features)) return;
    setState(() => _features = features);
  }

  @override
  void dispose() {
    if (_enabled) {
      IOSFoldDisplayFeatures.channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final data = MediaQuery.of(context);
    return MediaQuery(
      data: data.copyWith(
        displayFeatures: [...data.displayFeatures, ..._features],
      ),
      child: widget.child,
    );
  }
}
