import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/window_class.dart';
import 'package:huda/core/theme/huda_engraving.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_app_bars.dart';
import 'package:huda/presentation/widgets/design/huda_cover.dart';
import 'package:huda/presentation/widgets/design/huda_dialog.dart';

Future<T?> showHudaSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  double maxDialogWidth = 560,
  bool sideSheet = false,
  bool expand = false,
  bool hug = false,
  bool tall = false,
  WidgetBuilder? footer,
  Widget Function(BuildContext context, Widget frame)? backdrop,
}) {
  final tokens = context.tokens;
  final size = MediaQuery.sizeOf(context);
  final rtl = Directionality.of(context) == TextDirection.rtl;
  final fold = FoldInfo.of(context);
  final split = fold.avoided;
  final vertical = split && fold.splitsHorizontally;
  final horizontal = split && !fold.splitsHorizontally;
  final anchor = Offset(
    rtl ? 0 : size.width,
    horizontal ? size.height : size.height / 2,
  );

  var side = EdgeInsets.zero;
  if (vertical) {
    side = rtl
        ? EdgeInsets.only(right: size.width - fold.start)
        : EdgeInsets.only(left: fold.end);
  } else if (horizontal) {
    side = EdgeInsets.only(top: fold.end);
  }
  final sideSize = side.deflateSize(size);
  Widget onSide(BuildContext context, Widget child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(size: sideSize),
    child: child,
  );

  if (sideSheet &&
      context.windowClass.width >= WindowWidthClass.expanded &&
      !split) {
    final barrier = MaterialLocalizations.of(context).modalBarrierDismissLabel;
    final curve = tokens.motion.standard;
    final themes = InheritedTheme.capture(
      from: context,
      to: Navigator.of(context, rootNavigator: true).context,
    );
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: barrier,
      barrierColor: tokens.chrome.withValues(alpha: 0.55),
      transitionDuration: tokens.motion.of(context, tokens.motion.medium),
      pageBuilder: (context, _, _) => themes.wrap(
        Builder(
          builder: (context) => Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SizedBox(
              width: 400,
              height: double.infinity,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                shape: switch (Theme.of(context).dialogTheme.shape) {
                  final HudaSurfaceBorder dialog => dialog.copyWith(
                    borderRadius: BorderRadiusDirectional.horizontal(
                      start: Radius.circular(context.tokens.radius.xl),
                    ),
                    reach: 80,
                  ),
                  _ => RoundedRectangleBorder(
                    borderRadius: BorderRadiusDirectional.horizontal(
                      start: Radius.circular(context.tokens.radius.xl),
                    ),
                  ),
                },
                clipBehavior: Clip.antiAlias,
                child: _AboveKeyboard(
                  child: SafeArea(
                    left: !rtl,
                    right: rtl,
                    bottom: false,
                    child: HudaSheetFrame(
                      title: title,
                      dialog: true,
                      reachesBottom: true,
                      expand: expand,
                      footer: footer?.call(context),
                      backdrop: backdrop,
                      child: builder(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: curve);
        return SlideTransition(
          position: Tween(
            begin: Offset(rtl ? -1 : 1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  final scrim = tokens.chrome.withValues(alpha: 0.55);
  const motion = HudaMotion();
  final instant = motion.of(context, motion.long) == Duration.zero;
  final style = instant ? AnimationStyle.noAnimation : null;

  if (context.windowClass.isCompact) {
    final column = SideChrome.sideOf(context);
    final statusBar = MediaQueryData.fromView(View.of(context)).viewPadding.top;
    final top = column == null
        ? statusBar
        : math.max(statusBar, SideChrome.freeTop(context, column));
    return Navigator.of(context).push(HudaSheetRoute<T>(
      context: context,
      barrierColor: scrim,
      sheetAnimationStyle: style,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: math.max(0, size.height - top - 8),
      ),
      anchorPoint: anchor,
      builder: (context) => onSide(
        context,
        _AboveKeyboard(
          heightFactor: expand || tall ? 0.9 : 0.75,
          top: top,
          child: Builder(
            builder: (context) => HudaSheetFrame(
              title: title,
              dialog: false,
              dragHandle: true,
              expand: expand,
              footer: footer?.call(context),
              backdrop: backdrop,
              child: builder(context),
            ),
          ),
        ),
      ),
    ));
  }
  return showDialog<T>(
    context: context,
    anchorPoint: anchor,
    barrierColor: scrim,
    animationStyle: style,
    builder: (context) => onSide(
      context,
      Padding(
        padding: SideChrome.clearance(context),
        child: Builder(
          builder: (context) => Dialog(
            insetPadding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxDialogWidth),
              child: HudaSheetFrame(
                title: title,
                dialog: true,
                expand: expand,
                hug: hug,
                footer: footer?.call(context),
                backdrop: backdrop,
                child: builder(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class HudaSheetFrame extends StatelessWidget {
  const HudaSheetFrame({
    super.key,
    required this.title,
    required this.child,
    required this.dialog,
    this.reachesBottom,
    this.dragHandle = false,
    this.expand = false,
    this.hug = false,
    this.footer,
    this.backdrop,
  });

  final String title;

  final Widget Function(BuildContext context, Widget frame)? backdrop;

  final Widget? footer;

  final bool expand;

  final bool hug;
  final Widget child;
  final bool dialog;

  final bool dragHandle;

  final bool? reachesBottom;

  @override
  Widget build(BuildContext context) =>
      HudaSurfaceScope(child: Builder(builder: _frame));

  Widget _frame(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final edge = reachesBottom ?? !dialog;
    final insets = MediaQuery.paddingOf(context);
    final surface = Theme.of(context).brightness;
    if (expand) {
      final body = Semantics(
        label: title,
        explicitChildNodes: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: dialog && !edge ? 760 : double.infinity,
          ),
          child: SizedBox(
            height: hug && dialog ? null : double.infinity,
            child: Column(
              mainAxisSize: hug && dialog ? MainAxisSize.min : MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dragHandle)
                  const _SheetHandle(),
                Flexible(
                  fit: hug && dialog ? FlexFit.loose : FlexFit.tight,
                  child: edge
                      ? child
                      : MediaQuery.removePadding(
                          context: context,
                          removeBottom: true,
                          child: child,
                        ),
                ),
              ],
            ),
          ),
        ),
      );
      Widget sheet = body;
      if (backdrop case final backdrop?) {
        sheet = ClipPath(
          clipper: ShapeBorderClipper(
            shape: _shape(context),
            textDirection: Directionality.of(context),
          ),
          child: backdrop(context, body),
        );
      }
      if (!edge) return sheet;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: HudaSystemUi.over(top: surface, bottom: surface),
        child: sheet,
      );
    }
    final frame = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dragHandle)
          Padding(
            padding: EdgeInsets.only(left: insets.left, right: insets.right),
            child: const _SheetHandle(),
          ),
        Padding(
          padding:
              EdgeInsetsDirectional.fromSTEB(
                space.xl,
                dialog ? space.md : 0,
                dialog ? space.xs : space.xl,
                space.xs,
              ).add(
                edge
                    ? EdgeInsets.only(left: insets.left, right: insets.right)
                    : EdgeInsets.zero,
              ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: 1,
                  child: _Inked(
                    color: Theme.of(context).textTheme.titleLarge?.color ??
                        Theme.of(context).colorScheme.onSurface,
                    builder: (color) => Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: color),
                    ),
                  ),
                ),
              ),
              if (dialog)
                _Inked(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  builder: (color) => IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                    color: color,
                    icon: Icon(
                      Icons.close_rounded,
                      semanticLabel:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              space.xl + (edge ? insets.left : 0),
              space.xs,
              space.xl + (edge ? insets.right : 0),
              footer != null
                  ? space.md
                  : space.xl + (edge ? insets.bottom : 0),
            ),
            child: child,
          ),
        ),
        if (footer case final footer?)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                space.xl + (edge ? insets.left : 0),
                space.sm,
                space.xl + (edge ? insets.right : 0),
                (dialog ? space.md : space.sm) + (edge ? insets.bottom : 0),
              ),
              child: footer,
            ),
          ),
      ],
    );
    Widget sheet = frame;
    if (backdrop case final backdrop?) {
      sheet = ClipPath(
        clipper: ShapeBorderClipper(
          shape: _shape(context),
          textDirection: Directionality.of(context),
        ),
        child: backdrop(context, frame),
      );
    }
    if (!edge) return sheet;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HudaSystemUi.over(top: surface, bottom: surface),
      child: sheet,
    );
  }

  ShapeBorder _shape(BuildContext context) {
    final theme = Theme.of(context);
    final radius = Radius.circular(context.tokens.radius.xl);
    if (!dialog) {
      return theme.bottomSheetTheme.shape ??
          RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: radius),
          );
    }
    if (reachesBottom ?? false) {
      return RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(start: radius),
      );
    }
    return theme.dialogTheme.shape ??
        RoundedRectangleBorder(borderRadius: BorderRadius.all(radius));
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void close() => Navigator.maybePop(context);
    return SizedBox(
      height: kMinInteractiveDimension,
      child: Center(
        child: Semantics(
          container: true,
          button: true,
          label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
          onTap: close,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: close,
            child: SizedBox.square(
              dimension: kMinInteractiveDimension,
              child: Center(
                child: _Inked(
                  color:
                      theme.bottomSheetTheme.dragHandleColor ??
                      theme.colorScheme.onSurfaceVariant,
                  alpha: 0.5,
                  builder: (color) => Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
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

class _AboveKeyboard extends StatelessWidget {
  const _AboveKeyboard({
    required this.child,
    this.heightFactor,
    this.top = 0,
  });

  final Widget child;
  final double? heightFactor;

  final double top;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final factor = heightFactor;
    Widget content = MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: child,
    );
    if (factor != null) {
      final above = MediaQuery.sizeOf(context).height - keyboard - top;
      content = ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.max(0, above * factor),
        ),
        child: content,
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: content,
    );
  }
}

class HudaSheetInk extends InheritedWidget {
  const HudaSheetInk({super.key, required this.color, required super.child});

  final Color? color;

  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HudaSheetInk>()?.color;

  @override
  bool updateShouldNotify(HudaSheetInk oldWidget) => oldWidget.color != color;
}

class _Inked extends StatelessWidget {
  const _Inked({required this.color, required this.builder, this.alpha = 1});

  final Color color;
  final double alpha;
  final Widget Function(Color color) builder;

  @override
  Widget build(BuildContext context) {
    final ink = HudaSheetInk.maybeOf(context);
    final motion = context.tokens.motion;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: ink?.withValues(alpha: alpha) ?? color),
      duration: motion.of(context, motion.short),
      builder: (context, color, _) => builder(color ?? this.color),
    );
  }
}
