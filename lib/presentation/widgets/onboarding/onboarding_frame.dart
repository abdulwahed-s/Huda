import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_environment.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/notifications/notification_access_controller.dart';
import 'package:huda/presentation/widgets/onboarding/art/illustration.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_stage.dart';
import 'package:huda/presentation/widgets/onboarding/petal.dart';

export 'package:huda/presentation/widgets/onboarding/art/illustration.dart'
    show OnboardingArt;

class OnboardingScope extends InheritedWidget {
  const OnboardingScope({
    super.key,
    required this.environment,
    required this.access,
    required this.finish,
    required this.switchLanguage,
    required this.veil,
    this.ambient,
    required this.sheet,
    required super.child,
  });

  final OnboardingEnvironment environment;
  final NotificationAccessController access;

  final Future<void> Function() finish;

  final Future<void> Function(Locale locale) switchLanguage;

  final Animation<double> veil;
  final Animation<double>? ambient;

  final OnboardingSession sheet;

  static OnboardingScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnboardingScope>()!;

  static OnboardingScope read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OnboardingScope>()!;

  @override
  bool updateShouldNotify(OnboardingScope oldWidget) =>
      oldWidget.environment != environment ||
      oldWidget.access != access ||
      oldWidget.finish != finish ||
      oldWidget.switchLanguage != switchLanguage ||
      oldWidget.veil != veil ||
      oldWidget.ambient != ambient ||
      oldWidget.sheet != sheet;
}

void showOnboardingError(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      // Keep the primary action available for an immediate retry.
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        math.min(104, MediaQuery.sizeOf(context).height * .3),
      ),
      content: Text(AppLocalizations.of(context)!.somethingWentWrong),
    ),
  );
}

class OnboardingSession {
  bool notificationsDeclined = false;

  // On wide displays the artwork lives in a sibling pane. Send the exact
  // draft currently on the page, without persisting a half-made choice.
  final paneArt = ValueNotifier<({OnboardingStep step, OnboardingArt art})?>(
    null,
  );
}

enum OnboardingFrameMode { stacked, pane }

class OnboardingStepSlot extends InheritedWidget {
  const OnboardingStepSlot({
    super.key,
    required this.step,
    required this.mode,
    required super.child,
  });

  final OnboardingStep step;
  final OnboardingFrameMode mode;
  static OnboardingStepSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnboardingStepSlot>();

  @override
  bool updateShouldNotify(OnboardingStepSlot oldWidget) =>
      oldWidget.step != step || oldWidget.mode != mode;
}

@immutable
class OnboardingAction {
  const OnboardingAction(
    this.label, {
    this.onPressed,
    this.busyLabel,
    this.key,
    this.advances = false,
    this.icon,
  });

  final String label;

  final IconData? icon;

  final bool advances;

  final VoidCallback? onPressed;

  final String? busyLabel;
  final Key? key;
}

const IconData onboardingSkipIcon = Icons.skip_next_rounded;

const double onboardingContentWidth = 560;

const double onboardingWideContentWidth = 720;

class OnboardingStepFrame extends StatelessWidget {
  const OnboardingStepFrame({
    super.key,
    this.message,
    required this.children,
    this.primary,
    this.quiet,
    this.veilContent = true,
    this.art = const OnboardingArt(),
  });

  final OnboardingArt art;
  final String? message;
  final List<Widget> children;
  final OnboardingAction? primary;
  final OnboardingAction? quiet;

  final bool veilContent;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final scope = OnboardingScope.of(context);
    final slot = OnboardingStepSlot.maybeOf(context);
    final step = slot?.step ?? context.read<OnboardingCubit>().state.current;
    final mode = slot?.mode ?? OnboardingFrameMode.stacked;
    final reviewing = context.select<OnboardingCubit, bool>(
      (cubit) => cubit.state.reviewing,
    );
    final canGoBack = context.select<OnboardingCubit, bool>(
      (cubit) =>
          cubit.state.canGoBack &&
          !cubit.state.reviewing &&
          !cubit.state.finishing,
    );
    final VoidCallback? back = canGoBack
        ? () => context.read<OnboardingCubit>().back()
        : null;
    final l10n = AppLocalizations.of(context)!;
    final given = this.primary;
    final OnboardingAction? primary;
    final OnboardingAction? quiet;
    if (!reviewing) {
      primary = given;
      quiet = this.quiet;
    } else if (given != null && given.advances) {
      primary = OnboardingAction(
        l10n.done,
        key: given.key,
        busyLabel: given.busyLabel,
        onPressed: given.onPressed,
        advances: true,
      );
      quiet = null;
    } else {
      primary = given;
      quiet = OnboardingAction(
        l10n.done,
        icon: Icons.check_rounded,
        key: const ValueKey('onboarding-review-done'),
        onPressed: () => context.read<OnboardingCubit>().back(),
      );
    }

    Widget words(Widget child, {bool veiled = true}) =>
        veiled ? FadeTransition(opacity: scope.veil, child: child) : child;

    final message = this.message;
    // Give short, centered introductions a comfortable line length.
    // Longer explanations and right-to-left scripts use the full column.
    final compactIntro =
        mode == OnboardingFrameMode.stacked &&
        Directionality.of(context) == TextDirection.ltr &&
        switch (step) {
          OnboardingStep.appearance ||
          OnboardingStep.asr ||
          OnboardingStep.alerts ||
          OnboardingStep.mushaf ||
          OnboardingStep.reminders => true,
          _ => false,
        };
    var index = 0;
    Widget reveal(Widget child) => HudaReveal(index: index++, child: child);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message != null) ...[
          reveal(
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: compactIntro
                      ? media.textScaler.scale(16) * 17.5
                      : onboardingContentWidth,
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    height: 1.4,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: space.sm),
        ],
        for (final child in children) reveal(child),
      ],
    );
    final hasActions = primary != null || quiet != null || back != null;
    final gutter = space.gutter(media.size.width);

    if (mode == OnboardingFrameMode.pane) {
      final scene = (step: step, art: art);
      final pane = scope.sheet.paneArt;
      if (pane.value != scene) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted &&
              context.read<OnboardingCubit>().state.current == step) {
            pane.value = scene;
          }
        });
      }
      return _PaneStep(
        veilContent: veilContent,
        veil: scope.veil,
        heading: OnboardingStepHeading(step: step),
        content: content,
        primary: primary,
        quiet: quiet,
        back: back,
        words: words,
      );
    }

    final surface = theme.colorScheme.surface;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: _StageFill(
                // Download controls and alert descriptions can change
                // height during a tap. Let the panel absorb that space.
                expandStage:
                    step != OnboardingStep.mushaf &&
                    step != OnboardingStep.alerts,
                viewport: constraints.maxHeight,
                surface: surface,
                radius: tokens.radius.xl,
                stage: OnboardingStage(step: step, art: art),
                panel: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        gutter + media.padding.left,
                        step == OnboardingStep.welcome ? space.md : space.lg,
                        gutter + media.padding.right,
                        switch (step) {
                          OnboardingStep.welcome => space.xl,
                          OnboardingStep.focus => space.md,
                          _ => space.sm,
                        },
                      ),
                      child: Center(
                        child: ReadableWidth(
                          maxWidth: onboardingContentWidth,
                          child: words(content, veiled: veilContent),
                        ),
                      ),
                    ),
                    const Positioned(
                      top: -14,
                      left: 0,
                      right: 0,
                      height: 42,
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: PetalBorderPainter()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (hasActions)
          OnboardingActionBar(
            primary: primary,
            quiet: quiet,
            back: back,
            surface: true,
            wrap: words,
          ),
      ],
    );
  }
}

class _PaneStep extends StatefulWidget {
  const _PaneStep({
    required this.heading,
    required this.content,
    required this.primary,
    required this.quiet,
    required this.back,
    required this.words,
    required this.veilContent,
    required this.veil,
  });

  final Widget heading;
  final Widget content;
  final OnboardingAction? primary;
  final OnboardingAction? quiet;
  final VoidCallback? back;
  final Widget Function(Widget child, {bool veiled}) words;
  final bool veilContent;
  final Animation<double> veil;

  @override
  State<_PaneStep> createState() => _PaneStepState();
}

class _PaneStepState extends State<_PaneStep> {
  static const double _maxBlockHeight = 640;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final media = MediaQuery.of(context);
    final gutter = space.gutter(media.size.width);
    final hasActions =
        widget.primary != null || widget.quiet != null || widget.back != null;
    Widget veiled(Widget child) => widget.veilContent
        ? child
        : FadeTransition(opacity: widget.veil, child: child);
    return LayoutBuilder(
      builder: (context, outer) {
        final maxWidth = outer.maxWidth >= 860
            ? onboardingWideContentWidth
            : onboardingContentWidth;
        final bounded = outer.maxHeight > _maxBlockHeight + 2 * space.xxl;
        final blockHeight = bounded ? _maxBlockHeight : outer.maxHeight;
        final scroll = SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            gutter + (bounded ? 0 : media.padding.left),
            bounded
                ? 0
                : (outer.maxHeight < 480 ? space.lg : space.xxl) +
                      media.padding.top,
            gutter + (bounded ? 0 : media.padding.right),
            space.lg,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ReadableWidth(
              maxWidth: maxWidth,
              child: widget.words(
                veiled: widget.veilContent,
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    veiled(widget.heading),
                    const SizedBox(
                      height: 32,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: PetalBorderPainter(corners: false),
                        ),
                      ),
                    ),
                    widget.content,
                  ],
                ),
              ),
            ),
          ),
        );
        final block = Column(
          children: [
            Expanded(child: scroll),
            if (hasActions)
              MediaQuery.removePadding(
                context: context,
                removeBottom: bounded,
                child: OnboardingActionBar(
                  primary: widget.primary,
                  quiet: widget.quiet,
                  back: widget.back,
                  sheetWidth: maxWidth + 2 * gutter,
                  contentWidth: maxWidth,
                  wrap: widget.words,
                ),
              ),
          ],
        );
        if (!bounded) return block;
        return Center(
          child: SizedBox(height: blockHeight, child: block),
        );
      },
    );
  }
}

enum _FillSlot { stage, panel }

class _StageFill
    extends SlottedMultiChildRenderObjectWidget<_FillSlot, RenderBox> {
  const _StageFill({
    required this.expandStage,
    required this.stage,
    required this.panel,
    required this.viewport,
    required this.surface,
    required this.radius,
  });

  final bool expandStage;
  final Widget stage;
  final Widget panel;
  final double viewport;
  final Color surface;
  final double radius;
  @override
  Iterable<_FillSlot> get slots => _FillSlot.values;

  @override
  Widget? childForSlot(_FillSlot slot) => switch (slot) {
    _FillSlot.stage => stage,
    _FillSlot.panel => panel,
  };

  @override
  _RenderStageFill createRenderObject(BuildContext context) => _RenderStageFill(
    expandStage: expandStage,
    viewport: viewport,
    surface: surface,
    radius: radius,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderStageFill render) {
    render
      ..expandStage = expandStage
      ..viewport = viewport
      ..surface = surface
      ..radius = radius;
  }
}

class _RenderStageFill extends RenderBox
    with SlottedContainerRenderObjectMixin<_FillSlot, RenderBox> {
  _RenderStageFill({
    required bool expandStage,
    required double viewport,
    required Color surface,
    required double radius,
  }) : _expandStage = expandStage,
       _viewport = viewport,
       _surface = surface,
       _radius = radius;

  bool _expandStage;
  set expandStage(bool value) {
    if (value == _expandStage) return;
    _expandStage = value;
    markNeedsLayout();
  }

  double _viewport;
  set viewport(double value) {
    if (value == _viewport) return;
    _viewport = value;
    markNeedsLayout();
  }

  Color _surface;
  set surface(Color value) {
    if (value == _surface) return;
    _surface = value;
    markNeedsPaint();
  }

  double _radius;
  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  double _top = 0;

  RenderBox? get _stage => childForSlot(_FillSlot.stage);
  RenderBox? get _panel => childForSlot(_FillSlot.panel);

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final panel = _panel;
    final stage = _stage;
    var panelHeight = 0.0;
    if (panel != null) {
      panel.layout(
        BoxConstraints(minWidth: width, maxWidth: width),
        parentUsesSize: true,
      );
      panelHeight = panel.size.height;
    }
    var stageHeight = 0.0;
    if (stage != null) {
      stage.layout(
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          minHeight: _expandStage ? math.max(0, _viewport - panelHeight) : 0,
        ),
        parentUsesSize: true,
      );
      stageHeight = stage.size.height;
      (stage.parentData! as BoxParentData).offset = Offset.zero;
    }
    if (panel != null) {
      (panel.parentData! as BoxParentData).offset = Offset(0, stageHeight);
    }
    _top = stageHeight;
    size = constraints.constrain(
      Size(width, math.max(_viewport, stageHeight + panelHeight)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final radius = Radius.circular(_radius);
    context.canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(
          offset.dx,
          offset.dy + _top,
          size.width,
          math.max(size.height - _top, _viewport),
        ),
        topLeft: radius,
        topRight: radius,
      ),
      Paint()..color = _surface,
    );
    for (final child in [_stage, _panel]) {
      if (child == null) continue;
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_panel, _stage]) {
      if (child == null) continue;
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;
  @override
  double computeMaxIntrinsicWidth(double height) => 0;
  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicHeight(double width) => 0;
}

class OnboardingActionBar extends StatelessWidget {
  const OnboardingActionBar({
    super.key,
    this.primary,
    this.quiet,
    this.back,
    this.inline = false,
    this.surface = true,
    this.sheetWidth = double.infinity,
    this.contentWidth = onboardingContentWidth,
    this.wrap,
  });

  final OnboardingAction? primary;
  final OnboardingAction? quiet;

  final VoidCallback? back;
  final bool inline;

  final bool surface;
  final double sheetWidth;

  final double contentWidth;

  final Widget Function(Widget child)? wrap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final gutter = space.gutter(media.size.width);
    final primary = this.primary;
    final quiet = this.quiet;
    final l10n = AppLocalizations.of(context)!;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final lit = primary == null ? null : _LitButton(action: primary);
    Widget quietButton({
      Key? key,
      required String label,
      required IconData icon,
      required VoidCallback? onPressed,
      bool flip = false,
    }) => TextButton.icon(
      key: key,
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: EdgeInsets.symmetric(horizontal: space.sm),
      ),
      icon: flip && rtl
          ? Transform.flip(flipX: true, child: Icon(icon, size: 20))
          : Icon(icon, size: 20),
      label: Text(label, textAlign: TextAlign.center),
    );
    final back = this.back;
    final body = theme.textTheme.labelLarge?.fontSize ?? 15;
    final scale = media.textScaler.scale(body) / body;
    final available = math.min(
      math.min(media.size.width, sheetWidth) - 2 * gutter,
      contentWidth,
    );
    final largeText = scale >= 1.5;
    final backLabeled =
        !largeText &&
        l10n.back.length * body * 0.55 * scale + 56 <= available / 3;
    Widget backControl(VoidCallback? onPressed) => backLabeled
        ? quietButton(
            key: onPressed == null ? null : const ValueKey('onboarding-back'),
            label: l10n.back,
            icon: Icons.arrow_back_rounded,
            onPressed: onPressed,
          )
        : IconButton(
            key: onPressed == null ? null : const ValueKey('onboarding-back'),
            tooltip: l10n.back,
            onPressed: onPressed,
            icon: const Icon(Icons.arrow_back_rounded),
          );
    final backSlot = back == null ? null : backControl(back);
    final soft = quiet == null
        ? null
        : quiet.icon == null
        ? TextButton(
            key: quiet.key,
            onPressed: quiet.onPressed,
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            child: Text(quiet.label, textAlign: TextAlign.center),
          )
        : quietButton(
            key: quiet.key,
            label: quiet.label,
            icon: quiet.icon!,
            onPressed: quiet.onPressed,
            flip: quiet.icon == onboardingSkipIcon,
          );
    final litWidth = (available * .58).clamp(152.0, 320.0);
    Widget buttons = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (soft != null) ...[
          Align(alignment: AlignmentDirectional.centerEnd, child: soft),
          SizedBox(height: space.xxs),
        ],
        Row(
          children: [
            ?backSlot,
            if ((largeText || backSlot == null) && lit != null) ...[
              if (backSlot != null) SizedBox(width: space.sm),
              Expanded(child: lit),
            ] else ...[
              const Spacer(),
              if (lit != null)
                SizedBox(width: math.min(litWidth, available), child: lit),
            ],
          ],
        ),
      ],
    );
    buttons = wrap?.call(buttons) ?? buttons;
    if (inline) return buttons;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: sheetWidth),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (surface)
              Positioned(
                left: 0,
                right: 0,
                top: -space.sm,
                height: space.sm,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          theme.colorScheme.surface.withValues(alpha: 0),
                          theme.colorScheme.surface,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ColoredBox(
              color: surface ? theme.colorScheme.surface : Colors.transparent,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter + media.padding.left,
                  space.xs,
                  gutter + media.padding.right,
                  space.sm + context.bottomInset,
                ),
                child: ReadableWidth(maxWidth: contentWidth, child: buttons),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LitButton extends StatelessWidget {
  const _LitButton({required this.action});

  final OnboardingAction action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final busy = action.busyLabel;
    final duration = tokens.motion.of(context, tokens.motion.short);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the bouquet out of the label at narrow widths and large text.
        final room = constraints.maxWidth / scale;
        final reach = room >= 200
            ? 58.0
            : room >= 160
            ? 36.0
            : 0.0;
        final padding = math.max(14.0, reach);
        final style =
            FilledButton.styleFrom(
              minimumSize: const Size(64, 52),
              shape: RoundedRectangleBorder(borderRadius: tokens.radius.card),
              padding: EdgeInsetsDirectional.fromSTEB(
                padding,
                10,
                room >= 300 ? padding : 18,
                10,
              ),
              textStyle: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontSize: 16),
              disabledBackgroundColor: busy == null ? null : tokens.lit,
              disabledForegroundColor: busy == null ? null : tokens.onChrome,
              animationDuration: duration,
            ).copyWith(
              backgroundBuilder: (context, states, child) {
                if (busy == null && states.contains(WidgetState.disabled)) {
                  return child!;
                }
                return RepaintBoundary(
                  child: CustomPaint(
                    painter: PetalButtonPainter(reach: reach, rtl: rtl),
                    child: child,
                  ),
                );
              },
            );
        final key = action.key ?? ValueKey(action.label);
        final Widget button;
        if (busy != null) {
          button = Semantics(
            key: const ValueKey('busy'),
            liveRegion: true,
            label: busy,
            excludeSemantics: true,
            child: FilledButton(
              clipBehavior: Clip.antiAlias,
              style: style,
              onPressed: null,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HudaLampSpinner(size: 18, color: tokens.gilt),
                  SizedBox(width: tokens.space.xs),
                  Flexible(child: Text(busy, textAlign: TextAlign.center)),
                ],
              ),
            ),
          );
        } else {
          final label = Text(action.label, textAlign: TextAlign.center);
          button = action.advances
              ? FilledButton.icon(
                  key: key,
                  clipBehavior: Clip.antiAlias,
                  onPressed: action.onPressed,
                  style: style,
                  iconAlignment: IconAlignment.end,
                  icon: Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: action.onPressed == null ? null : tokens.gilt,
                  ),
                  label: label,
                )
              : FilledButton(
                  key: key,
                  clipBehavior: Clip.antiAlias,
                  onPressed: action.onPressed,
                  style: style,
                  child: label,
                );
        }
        return AnimatedSwitcher(
          duration: duration,
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.passthrough,
            children: [
              for (final outgoing in previous)
                ExcludeSemantics(child: IgnorePointer(child: outgoing)),
              ?current,
            ],
          ),
          child: button,
        );
      },
    );
  }
}

class OnboardingOption extends StatelessWidget {
  const OnboardingOption({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.preview,
    this.previewWidth = 88,
    this.badge,
    this.detail,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? preview;
  final double previewWidth;
  final String? badge;
  final String? detail;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final space = context.tokens.space;
    final grid = (_OptionColumns.of(context) ?? 1) > 1;
    final preview = this.preview;
    final badge = this.badge;
    final icon = this.icon;
    final detail = this.detail;
    final subtitle = this.subtitle;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
      color: selected ? scheme.primary : scheme.onSurface,
      height: 1.28,
    );
    final label = Text(title, style: titleStyle);
    final seal = PetalSeal(selected, size: preview != null && grid ? 20 : 24);
    final Widget content;
    if (icon != null && grid) {
      content = Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PetalAlertIcon(icon, selected: selected),
                const SizedBox(height: 3),
                Text(title, textAlign: TextAlign.center, style: titleStyle),
              ],
            ),
          ),
          PositionedDirectional(top: 2, end: 2, child: seal),
        ],
      );
    } else {
      final heading = badge == null
          ? label
          : Wrap(
              spacing: space.xs,
              runSpacing: space.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                label,
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.tertiary.withValues(
                      alpha: theme.brightness == Brightness.dark ? .2 : .09,
                    ),
                    borderRadius: BorderRadius.circular(space.xs),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: space.xs,
                      vertical: 2,
                    ),
                    child: Text(
                      badge,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        color: scheme.tertiary,
                      ),
                    ),
                  ),
                ),
              ],
            );
      final text = Column(
        mainAxisAlignment: preview != null && grid
            ? MainAxisAlignment.start
            : MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (preview != null && grid) ...[
            preview,
            SizedBox(height: space.xxs),
          ],
          if (grid)
            Row(
              children: [
                Expanded(child: heading),
                SizedBox(width: space.xxs),
                seal,
              ],
            )
          else
            heading,
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.33,
              ),
            ),
          ],
          if (detail != null) ...[
            if (grid) const Spacer(),
            const Divider(height: 14),
            Text(
              detail,
              style: titleStyle?.copyWith(
                fontSize: 16,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      );
      content = Padding(
        padding: EdgeInsets.symmetric(
          vertical: preview != null && grid ? 4 : 7,
          horizontal: grid ? 7 : 10,
        ),
        child: grid
            ? text
            : Row(
                children: [
                  if (preview != null) ...[
                    SizedBox(width: previewWidth, child: preview),
                    SizedBox(width: space.sm),
                  ],
                  if (icon != null) ...[
                    PetalAlertIcon(icon, selected: selected),
                    SizedBox(width: space.sm),
                  ],
                  Expanded(child: text),
                  SizedBox(width: space.xs),
                  seal,
                ],
              ),
      );
    }
    return PetalChoice(
      selected: selected,
      onTap: onTap,
      minHeight: icon != null && grid ? 90 : 56,
      child: content,
    );
  }
}

class OnboardingOptionGrid extends StatelessWidget {
  const OnboardingOptionGrid({
    super.key,
    required this.children,
    this.minTileWidth = 240,
    this.maxColumns = 2,
    this.columnChoices,
  });

  final List<Widget> children;
  final double minTileWidth;
  final int maxColumns;

  final List<int>? columnChoices;

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit =
            ((constraints.maxWidth + gap) / (minTileWidth * scale + gap))
                .floor()
                .clamp(1, maxColumns);
        final choices = columnChoices;
        final columns = choices == null
            ? fit
            : choices.where((count) => count <= fit).fold(1, math.max);
        if (columns == 1) {
          return _OptionColumns(
            columns: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: gap),
                  children[i],
                ],
              ],
            ),
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += columns) {
          if (i > 0) rows.add(const SizedBox(height: gap));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: gap),
                    Expanded(
                      child: i + j < children.length
                          ? children[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return _OptionColumns(
          columns: columns,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        );
      },
    );
  }
}

class _OptionColumns extends InheritedWidget {
  const _OptionColumns({required this.columns, required super.child});

  final int columns;

  static int? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OptionColumns>()?.columns;

  @override
  bool updateShouldNotify(_OptionColumns oldWidget) =>
      oldWidget.columns != columns;
}

class OnboardingNotice extends StatelessWidget {
  const OnboardingNotice({
    super.key,
    required this.message,
    this.title,
    this.problem = false,
    this.icon,
    this.trailing,
  });

  final String? title;
  final String message;
  final bool problem;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    Color tint(Color color, double light, double night) => Color.alphaBlend(
      color.withValues(alpha: dark ? night : light),
      scheme.surface,
    );
    final title = this.title;
    final trailing = this.trailing;
    final lamp = problem
        ? Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint(scheme.error, 0.12, 0.22),
            ),
            alignment: Alignment.center,
            child: HudaKhatamMark(color: scheme.error, size: 20),
          )
        : HudaLamp(
            size: 40,
            child: Icon(
              icon ?? Icons.check_rounded,
              size: 20,
              color: tokens.gilt,
            ),
          );
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: problem
              ? tint(scheme.error, 0.05, 0.1)
              : tint(scheme.primary, 0.04, 0.08),
          borderRadius: tokens.radius.card,
          border: Border.all(
            color: problem
                ? tint(scheme.error, 0.22, 0.3)
                : scheme.outlineVariant,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(space.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: lamp),
              SizedBox(width: space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Text(title, style: theme.textTheme.titleSmall),
                      SizedBox(height: space.xxs),
                    ],
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (trailing != null) ...[
                      SizedBox(height: space.xs),
                      trailing,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingLink extends StatelessWidget {
  const OnboardingLink({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
  );
}
