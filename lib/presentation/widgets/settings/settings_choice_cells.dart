import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

class SettingsChoiceCell {
  const SettingsChoiceCell({
    this.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.sample,
    this.sampleStyle,
    this.picture,
    this.labelStyle,
    this.description,
  });

  /// The square a [picture] is drawn in.
  static const pictureSize = 46.0;

  final Key? key;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// What the choice looks like, over its [label].
  final String? sample;
  final TextStyle? sampleStyle;

  /// A picture of the choice, before its [label].
  final Widget? picture;

  final TextStyle? labelStyle;

  /// Read aloud after the [label].
  final String? description;
}

/// A few short choices side by side, all the same size. Long words and large
/// text take more rows, never smaller letters.
class SettingsChoiceCells extends StatelessWidget {
  const SettingsChoiceCells(this.cells, {super.key});

  final List<SettingsChoiceCell> cells;

  static const _inset = 2.0;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sampleStyle = text.titleMedium!.copyWith(color: scheme.primary);
    final labelStyle = text.bodySmall!.copyWith(height: 1.25);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    double measure(String word, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    var needed = 0.0;
    for (final cell in cells) {
      final style =
          cell.labelStyle ??
          (cell.picture == null ? labelStyle : text.titleSmall!);
      var width = 0.0;
      for (final word in cell.label.split(' ')) {
        width = math.max(width, measure(word, style));
      }
      if (cell.sample case final sample?) {
        width = math.max(
          width,
          measure(sample, cell.sampleStyle ?? sampleStyle),
        );
      }
      if (cell.picture != null) {
        width += SettingsChoiceCell.pictureSize + space.sm;
      }
      needed = math.max(needed, width.ceilToDouble() + _inset * 2 + 3);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = [cells.length, (cells.length / 2).ceil(), 2, 1]
            .firstWhere(
              (n) =>
                  n == 1 ||
                  (constraints.maxWidth - space.xs * (n - 1)) / n >= needed,
            );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < cells.length; i += columns) ...[
              if (i > 0) SizedBox(height: space.xs),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) SizedBox(width: space.xs),
                      Expanded(
                        child: j < cells.length
                            ? _Cell(
                                key: cells[j].key,
                                cell: cells[j],
                                sampleStyle: sampleStyle,
                                labelStyle: labelStyle,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.cell,
    required this.sampleStyle,
    required this.labelStyle,
  });

  final SettingsChoiceCell cell;
  final TextStyle sampleStyle;
  final TextStyle labelStyle;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = cell.selected;
    final radius = BorderRadius.circular(tokens.radius.md);
    final picture = cell.picture;
    final ink = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    void tap() {
      if (selected) return;
      HudaHaptics.selection(context);
      cell.onTap();
    }

    final label = Text(
      cell.label,
      textAlign: TextAlign.center,
      style:
          (cell.labelStyle ??
                  (picture == null ? labelStyle : theme.textTheme.titleSmall!))
              .copyWith(color: ink),
    );
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: [cell.label, ?cell.description].join(', '),
      onTap: tap,
      excludeSemantics: true,
      child: HudaPressable(
        child: AnimatedContainer(
          duration: tokens.motion.of(context, tokens.motion.short),
          curve: tokens.motion.standard,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.16 : 0.08,
                  )
                : Colors.transparent,
            borderRadius: radius,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? tokens.stroke.fine : tokens.stroke.hairline,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: tap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: SettingsChoiceCells._inset,
                    vertical: space.xs,
                  ),
                  child: picture != null
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            picture,
                            SizedBox(width: space.sm),
                            Flexible(child: label),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (cell.sample case final sample?)
                              Text(
                                sample,
                                maxLines: 1,
                                softWrap: false,
                                textAlign: TextAlign.center,
                                style: cell.sampleStyle ?? sampleStyle,
                              ),
                            label,
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
