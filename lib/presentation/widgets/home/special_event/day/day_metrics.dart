import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

/// Where a day's view stands.
enum DayPlace {
  /// Classic: the landing band itself.
  band,

  /// A themed Home: between its hero and its page.
  strip,

  /// The head of the day's own sheet. No envelope stands on its foot.
  sheet,
}

/// How tall a day is for its window, and where its greeting stands.
class DayMetrics {
  DayMetrics._(
    this.place, {
    required this.width,
    required this.band,
    required this.inset,
    required this.compact,
    required this.low,
    required this.scaler,
    required this.title,
    required this.wish,
    required this.titleStyle,
    required this.wishStyle,
    required TextDirection direction,
    required double height,
  }) {
    textWidth = compact
        ? (big ? width - inset * 2 : width * .52 - inset)
        : math.min(width * .40, 420);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: textWidth);
      for (final line in painter.computeLineMetrics()) {
        reach = math.max(reach, line.width);
      }
      final tall = painter.height;
      painter.dispose();
      return tall;
    }

    textHeight = measure(title, titleStyle) + gap + measure(wish, wishStyle);
    // What the view keeps under the greeting, and its height without one.
    final (ground, least) = switch (place) {
      DayPlace.sheet => (
        low
            ? 52.0
            : big
            ? 76.0
            : 116.0,
        low
            ? 96.0
            : height < 700
            ? 176.0
            : compact
            ? 240.0
            : 290.0,
      ),
      DayPlace.strip when low => (86.0, 138.0),
      DayPlace.band when low => (74.0, 138.0),
      DayPlace.strip => compact ? (160.0, 238.0) : (170.0, 258.0),
      DayPlace.band => compact ? (142.0, 206.0) : (138.0, 222.0),
    };
    extra = math.max(least, textHeight + ground);
  }

  static DayMetrics? _last;
  static Object? _key;

  /// The opening asks for the same measures sixty times a second.
  factory DayMetrics.of(
    BuildContext context,
    HomeOccasion day,
    DayPlace place, {
    required double width,
    required double band,
    required double inset,
  }) {
    final size = MediaQuery.sizeOf(context);
    final l = AppLocalizations.of(context)!;
    final type = Theme.of(context).textTheme;
    final ink = context.tokens.onChrome;
    final direction = Directionality.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.7);
    final compact = width < 600, low = size.height < 480;
    final title = day.title(l), wish = day.wish(l);
    final titleStyle = type.headlineMedium!.copyWith(
      fontSize:
          (compact
              ? 30.0
              : low
              ? 28
              : 36) +
          (arabic ? 2 : 0),
      height: 1.2,
      fontWeight: FontWeight.bold,
      color: ink,
    );
    final wishStyle = type.bodyLarge!.copyWith(
      fontSize: compact ? 16 : 17,
      height: 1.36,
      color: ink,
    );
    final key = (
      (place, width, band, inset, size.height, direction),
      (title, wish, titleStyle, wishStyle, scaler),
    );
    if (key == _key) return _last!;
    _key = key;
    return _last = DayMetrics._(
      place,
      width: width,
      band: band,
      inset: inset,
      compact: compact,
      low: low,
      scaler: scaler,
      title: title,
      wish: wish,
      titleStyle: titleStyle,
      wishStyle: wishStyle,
      direction: direction,
      height: size.height,
    );
  }

  final DayPlace place;

  /// The window's width, and the height of the band above the day.
  final double width, band;

  /// From the start edge to the greeting, on the page's own line.
  final double inset;
  final bool compact, low;
  final TextScaler scaler;
  final String title, wish;
  final TextStyle titleStyle, wishStyle;
  late final double textWidth, textHeight;

  /// The longest line of the greeting.
  double reach = 0;

  /// How far the day lowers the band's foot.
  late final double extra;

  bool get big => scaler.scale(1) > 1.3;
  bool get strip => place != DayPlace.band;

  /// Between the title and the wish.
  static const gap = 4.0;

  /// Room for the foot's curve.
  static const curve = 28.0;
  double get height => band + extra + curve;
}
