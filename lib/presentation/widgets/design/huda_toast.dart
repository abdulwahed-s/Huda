import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';

enum HudaToastKind { done, working, failed }

class HudaToast extends StatelessWidget {
  const HudaToast({
    super.key,
    required this.message,
    this.kind = HudaToastKind.done,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final HudaToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  static const _maxWidth = 560.0;
  static const _padding = EdgeInsetsDirectional.fromSTEB(10, 8, 12, 8);
  static const _lampSize = 34.0;
  static const _gap = 12.0;
  static const _actionGap = 8.0;

  static TextStyle? _messageStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.bodyMedium?.copyWith(color: context.tokens.onChrome);

  static TextStyle? _actionStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge;

  /// The pill's width with its message on one line, up to [_maxWidth].
  ///
  /// A [SnackBar] takes every touch across its whole width, so it must be as
  /// wide as the pill and no wider, or it blocks the buttons beside it.
  static double widthOf(
    BuildContext context, {
    required String message,
    String? actionLabel,
  }) {
    final bold = MediaQuery.boldTextOf(context)
        ? const TextStyle(fontWeight: FontWeight.bold)
        : null;
    double measure(String text, TextStyle? style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style).merge(bold),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width.ceilToDouble() + 1;
    }

    var width =
        _padding.horizontal +
        _lampSize +
        _gap +
        measure(message, _messageStyle(context));
    if (actionLabel != null) {
      // The button's padding grows with the text; a little room to spare
      // only leaves the pill centered in it.
      width +=
          _actionGap +
          math.max(64, measure(actionLabel, _actionStyle(context)) + 32);
    }
    return width.clamp(0, _maxWidth).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;
    final lamp = switch (kind) {
      HudaToastKind.working => HudaLamp(
        size: 34,
        child: HudaLampSpinner(size: 16, color: tokens.gilt),
      ),
      HudaToastKind.done => HudaLamp(
        size: 34,
        child: HudaKhatamMark(color: tokens.gilt, size: 16),
      ),
      HudaToastKind.failed => HudaLamp(
        size: 34,
        ring: error.withValues(alpha: 0.7),
        child: HudaKhatamMark(
          color: Color.lerp(error, Colors.white, 0.35)!,
          size: 16,
        ),
      ),
    };
    final actionLabel = this.actionLabel;
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth, minHeight: 56),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            gradient: tokens.chromeGradient,
            shape: const StadiumBorder(),
            shadows: [
              BoxShadow(
                color: tokens.chrome.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: _padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(child: lamp),
                const SizedBox(width: _gap),
                Flexible(child: Text(message, style: _messageStyle(context))),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(width: _actionGap),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.onChrome,
                      overlayColor: tokens.onChrome,
                      textStyle: _actionStyle(context)?.copyWith(
                        decoration: TextDecoration.underline,
                        decorationColor: tokens.onChromeMuted,
                      ),
                    ),
                    child: Text(actionLabel),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showHudaToast(
  BuildContext context, {
  required String message,
  HudaToastKind kind = HudaToastKind.done,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.of(context);
  final fold = FoldInfo.of(context);
  final screen = MediaQuery.sizeOf(context).width;
  final toastWidth = HudaToast.widthOf(
    context,
    message: message,
    actionLabel: onAction == null ? null : actionLabel,
  );
  EdgeInsets? margin;
  if (fold.avoided && fold.splitsHorizontally) {
    // Centered on one side of the fold, still no wider than the pill.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final left = rtl ? 0.0 : fold.end;
    final right = rtl ? fold.start : screen;
    final side = math.max(16.0, (right - left - toastWidth) / 2);
    margin = EdgeInsets.fromLTRB(left + side, 0, screen - right + side, 12);
  }
  const motion = HudaMotion();
  final instant = motion.of(context, motion.medium) == Duration.zero;
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: margin,
        // The height off the bottom comes from the theme, so a page with
        // buttons there can lift the toast above them.
        width: margin == null ? math.min(toastWidth, screen - 32) : null,
        hitTestBehavior: HitTestBehavior.deferToChild,
        duration: duration,
        content: Center(
          child: HudaToast(
            message: message,
            kind: kind,
            actionLabel: actionLabel,
            onAction: onAction == null
                ? null
                : () {
                    messenger.hideCurrentSnackBar(
                      reason: SnackBarClosedReason.action,
                    );
                    onAction();
                  },
          ),
        ),
      ),
      snackBarAnimationStyle: instant
          ? AnimationStyle.noAnimation
          : AnimationStyle(duration: motion.medium),
    );
}
