import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/theme/huda_tokens.dart';

class ReadableWidth extends StatelessWidget {
  const ReadableWidth({
    super.key,
    required this.child,
    this.maxWidth = measure,
    this.alignment = Alignment.topCenter,
    this.avoidFlatFolds = false,
  });

  static const double measure = 680;

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;
  final bool avoidFlatFolds;

  @override
  Widget build(BuildContext context) {
    final fold = FoldInfo.of(context);
    final avoid = fold.isHalfOpened || (avoidFlatFolds && fold.avoided);
    final capped = Align(
      alignment: alignment,
      widthFactor: 1,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
    if (!fold.splitsHorizontally || !avoid) return capped;
    final window = MediaQuery.sizeOf(context).width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (!width.isFinite) return capped;
        final offset = (window - width) / 2;
        final start = fold.start - offset;
        final end = fold.end - offset;
        if (end <= 0 || start >= width) return capped;
        return Padding(
          padding: rtl
              ? EdgeInsets.only(right: width - start)
              : EdgeInsets.only(left: end),
          child: Align(
            alignment: alignment,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class AdaptivePanes extends StatefulWidget {
  const AdaptivePanes({
    super.key,
    required this.primary,
    this.secondary,
    this.twoPaneMinWidth = 840,
    this.primaryFraction = 0.38,
    this.minPrimaryWidth = 320,
    this.maxPrimaryWidth = 440,
    this.divider,
  });

  final Widget primary;

  final Widget? secondary;

  final double twoPaneMinWidth;
  final double primaryFraction;
  final double minPrimaryWidth;
  final double maxPrimaryWidth;

  final Widget? divider;

  static bool showsTwoPanes(
    double width,
    FoldInfo fold, {
    double twoPaneMinWidth = 840,
  }) => width >= twoPaneMinWidth || (fold.splitsHorizontally && width >= 600);

  @override
  State<AdaptivePanes> createState() => _AdaptivePanesState();
}

class _AdaptivePanesState extends State<AdaptivePanes> {
  final _primaryKey = GlobalKey(debugLabel: 'AdaptivePanes.primary');

  Widget get primary => KeyedSubtree(key: _primaryKey, child: widget.primary);
  Widget? get secondary => widget.secondary;
  double get twoPaneMinWidth => widget.twoPaneMinWidth;
  double get primaryFraction => widget.primaryFraction;
  double get minPrimaryWidth => widget.minPrimaryWidth;
  double get maxPrimaryWidth => widget.maxPrimaryWidth;
  Widget? get divider => widget.divider;

  @override
  Widget build(BuildContext context) {
    final secondary = this.secondary;
    final fold = FoldInfo.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (secondary == null ||
            !AdaptivePanes.showsTwoPanes(
              width,
              fold,
              twoPaneMinWidth: twoPaneMinWidth,
            )) {
          return primary;
        }
        final window = MediaQuery.sizeOf(context);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final Widget gap;
        final double leftWidth;
        final double gapWidth;
        final hairline =
            divider ??
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            );
        if (fold.splitsHorizontally && (width - window.width).abs() < 1) {
          if (fold.end > fold.start) {
            leftWidth = fold.start;
            gapWidth = fold.end - fold.start;
            gap = SizedBox(width: gapWidth);
          } else {
            gapWidth = 1;
            leftWidth = fold.start - 0.5;
            gap = hairline;
          }
        } else {
          final leading = (width * primaryFraction)
              .clamp(
                minPrimaryWidth,
                math.max(minPrimaryWidth, maxPrimaryWidth),
              )
              .toDouble();
          gapWidth = 1;
          leftWidth = rtl ? width - leading - gapWidth : leading;
          gap = hairline;
        }
        final rightWidth = math.max(0.0, width - leftWidth - gapWidth);

        return Row(
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: leftWidth,
              child: _pane(
                context,
                rtl ? _PaneEntrance(child: secondary) : primary,
                leftWidth,
                keepLeft: true,
              ),
            ),
            gap,
            SizedBox(
              width: rightWidth,
              child: _pane(
                context,
                rtl ? primary : _PaneEntrance(child: secondary),
                rightWidth,
                keepLeft: false,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _pane(
    BuildContext context,
    Widget child,
    double width, {
    required bool keepLeft,
  }) {
    final data = MediaQuery.of(context);
    EdgeInsets side(EdgeInsets insets) =>
        keepLeft ? insets.copyWith(right: 0) : insets.copyWith(left: 0);
    return MediaQuery(
      data: data.copyWith(
        size: Size(width, data.size.height),
        padding: side(data.padding),
        viewPadding: side(data.viewPadding),
        viewInsets: side(data.viewInsets),
        displayFeatures: const [],
      ),
      child: child,
    );
  }
}

abstract final class AdaptiveGrid {
  static double tileWidth(BuildContext context, double base) {
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    return (base * (1 + (scale - 1) * 0.5)).clamp(base, base * 1.6);
  }

  static int columns({
    required double width,
    required double minTileWidth,
    double spacing = 0,
    int maxColumns = 6,
    bool preferEven = false,
  }) {
    var count = ((width + spacing) / (minTileWidth + spacing)).floor();
    count = count.clamp(1, maxColumns);
    if (preferEven && count.isOdd && count > 1) count -= 1;
    return count;
  }
}

class SliverWidthBuilder extends AbstractLayoutBuilder<double> {
  const SliverWidthBuilder({super.key, required this.builder});

  @override
  final Widget Function(BuildContext context, double width) builder;

  @override
  RenderAbstractLayoutBuilderMixin<double, RenderSliver> createRenderObject(
    BuildContext context,
  ) => _RenderSliverWidthBuilder();
}

class _RenderSliverWidthBuilder extends RenderProxySliver
    with
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<double, RenderSliver> {
  @override
  double get layoutInfo => constraints.crossAxisExtent;

  @override
  void performLayout() {
    runLayoutCallback();
    super.performLayout();
  }
}

class SliverAdaptiveGrid extends StatelessWidget {
  const SliverAdaptiveGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.minTileWidth,
    this.spacing = 16,
    this.maxColumns = 6,
    this.equalHeights = true,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double minTileWidth;
  final double spacing;
  final int maxColumns;

  final bool equalHeights;

  @override
  Widget build(BuildContext context) {
    final fold = FoldInfo.of(context);
    final foldGap = fold.splitsHorizontally ? fold.end - fold.start : 0.0;
    return SliverWidthBuilder(
      builder: (context, width) {
        final columns = AdaptiveGrid.columns(
          width: width - foldGap,
          minTileWidth: minTileWidth,
          spacing: spacing,
          maxColumns: maxColumns,
          preferEven: fold.hasFold,
        );
        final middle = columns.isEven && fold.splitsHorizontally
            ? columns ~/ 2
            : -1;
        final rows = (itemCount / columns).ceil();
        return SliverList.builder(
          itemCount: rows,
          itemBuilder: (context, row) {
            final cells = <Widget>[];
            for (var column = 0; column < columns; column++) {
              if (column > 0) {
                cells.add(
                  SizedBox(
                    width: column == middle ? spacing + foldGap : spacing,
                  ),
                );
              }
              final index = row * columns + column;
              cells.add(
                Expanded(
                  child: index < itemCount
                      ? itemBuilder(context, index)
                      : const SizedBox.shrink(),
                ),
              );
            }
            return Padding(
              padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : spacing),
              child: equalHeights
                  ? IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: cells,
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: cells,
                    ),
            );
          },
        );
      },
    );
  }
}

class _PaneEntrance extends StatefulWidget {
  const _PaneEntrance({required this.child});

  final Widget child;

  @override
  State<_PaneEntrance> createState() => _PaneEntranceState();
}

class _PaneEntranceState extends State<_PaneEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final motion = const HudaMotion();
      final duration = motion.of(context, motion.medium);
      if (duration == Duration.zero) return;
      _controller
        ..duration = duration
        ..forward(from: 0);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final curve = CurvedAnimation(
      parent: _controller,
      curve: const HudaMotion().emphasized,
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween(
          begin: Offset(rtl ? -0.06 : 0.06, 0),
          end: Offset.zero,
        ).animate(curve),
        child: widget.child,
      ),
    );
  }
}
