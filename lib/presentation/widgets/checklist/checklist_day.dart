import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/data/repository/checklist_repository.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/checklist/checklist_identity.dart';
import 'package:huda/presentation/widgets/checklist/checklist_streak.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/hijri_calendar/calendar_format.dart';

bool checklistIsToday(DateTime date) {
  final now = DateTime.now();
  return date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;
}

class ChecklistStar extends StatefulWidget {
  const ChecklistStar({
    super.key,
    required this.progress,
    required this.complete,
    required this.size,
    this.semanticsLabel,
  });

  final double progress;
  final bool complete;
  final double size;
  final String? semanticsLabel;

  @override
  State<ChecklistStar> createState() => _ChecklistStarState();
}

class _ChecklistStarState extends State<ChecklistStar>
    with TickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(vsync: this);
  late final AnimationController _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final AnimationController _glint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  double _from = 0;
  double _to = 0;
  bool _started = false;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  double get _shown =>
      _from + (_to - _from) * Curves.easeOutCubic.transform(_fill.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _to = widget.progress;
    if (_still) {
      _fill.value = 1;
      _heart.value = widget.complete ? 1 : 0;
      return;
    }
    _fill.duration = const Duration(milliseconds: 900);
    _fill.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && widget.complete) _heart.forward();
    });
  }

  @override
  void didUpdateWidget(ChecklistStar old) {
    super.didUpdateWidget(old);
    if (old.progress == widget.progress && old.complete == widget.complete) {
      return;
    }
    final celebrate = widget.complete && !old.complete;
    if (!widget.complete) {
      _heart.value = 0;
      _glint.value = 0;
      _burst.value = 0;
    }
    _from = _shown;
    _to = widget.progress;
    if (_still) {
      _fill.value = 1;
      _heart.value = widget.complete ? 1 : 0;
      return;
    }
    _fill.duration = const Duration(milliseconds: 500);
    _fill.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || !celebrate || !widget.complete) return;
      _burst.forward(from: 0);
      _heart.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted && widget.complete) _glint.forward(from: 0);
      });
    });
  }

  @override
  void dispose() {
    _fill.dispose();
    _heart.dispose();
    _glint.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inlay = ChecklistInlay.of(context);
    final direction = Directionality.of(context);
    return Semantics(
      image: true,
      label: widget.semanticsLabel,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_fill, _heart, _glint, _burst]),
            builder: (context, _) {
              final t = _burst.value;
              final swell = t > 0 && t < 0.45
                  ? 1 + 0.07 * math.sin(math.pi * t / 0.45)
                  : 1.0;
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: ChecklistBurstPainter(
                      inlay: inlay,
                      t: t,
                      behind: true,
                      textDirection: direction,
                    ),
                  ),
                  Transform.scale(
                    scale: swell,
                    child: CustomPaint(
                      painter: ChecklistStarPainter(
                        inlay: inlay,
                        progress: _shown,
                        heart: _heart.value,
                        glint: _glint.value,
                        textDirection: direction,
                      ),
                    ),
                  ),
                  CustomPaint(
                    painter: ChecklistBurstPainter(
                      inlay: inlay,
                      t: t,
                      behind: false,
                      textDirection: direction,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class ChecklistDateRow extends StatelessWidget {
  const ChecklistDateRow({
    super.key,
    required this.date,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime date;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final format = CalendarFormat.of(context);
    final theme = Theme.of(context);
    final space = context.tokens.space;
    final hijri = hijriDateFromDateTime(date);
    final today = checklistIsToday(date);
    final dateStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      children: [
        IconButton(
          key: const ValueKey('checklist-previous'),
          tooltip: l10n.checklistPreviousDay,
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        SizedBox(width: space.xs),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                if (today)
                  HudaEyebrow(l10n.today)
                else
                  ExcludeSemantics(
                    child: Opacity(opacity: 0, child: HudaEyebrow(l10n.today)),
                  ),
                Text(
                  format.weekday(date),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    Text('${format.hijriDate(hijri)} · ', style: dateStyle),
                    Text(format.gregorianDate(date), style: dateStyle),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: space.xs),
        IconButton(
          key: const ValueKey('checklist-next'),
          tooltip: l10n.checklistNextDay,
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class ChecklistDayCard extends StatelessWidget {
  const ChecklistDayCard({
    super.key,
    required this.date,
    required this.done,
    required this.total,
    required this.streak,
    this.large = false,
  });

  final DateTime date;
  final int done;
  final int total;

  final int streak;

  final bool large;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final space = tokens.space;
    final inlay = ChecklistInlay.of(context);
    final today = checklistIsToday(date);
    final complete = total > 0 && done >= total;
    final progress = total == 0 ? 0.0 : done / total;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final messages = [
      l10n.congratsMessage1,
      l10n.congratsMessage2,
      l10n.congratsMessage3,
      l10n.congratsMessage4,
      l10n.congratsMessage5,
      l10n.congratsMessage6,
      l10n.congratsMessage7,
      l10n.congratsMessage8,
      l10n.congratsMessage9,
      l10n.congratsMessage10,
      l10n.congratsMessage11,
      l10n.congratsMessage12,
      l10n.congratsMessage13,
    ];
    final headline = complete
        ? l10n.checklistAllDone
        : context.hudaFormat.localize(l10n.checklistDoneOf(done, total));

    Widget text(TextAlign align, CrossAxisAlignment cross) {
      final at = cross == CrossAxisAlignment.center
          ? AlignmentDirectional.topCenter
          : AlignmentDirectional.topStart;
      final headlineStyle = theme.textTheme.headlineSmall;
      final blessingStyle = theme.textTheme.bodyLarge?.copyWith(
        color: tokens.ornament,
      );
      final noteStyle = theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );
      final past = date.isBefore(DateTime.now());

      final todayDetails = Column(
        crossAxisAlignment: cross,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: space.xxs),
          _Slot(
            alignment: at,
            shown: complete && today ? messages.length : -1,
            variants: [
              for (final message in messages)
                Text(message, textAlign: align, style: blessingStyle),
              _RiseIn(
                key: ValueKey('blessing-$complete'),
                child: Text(
                  messages[streak % messages.length],
                  textAlign: align,
                  style: blessingStyle,
                ),
              ),
            ],
          ),
          SizedBox(height: space.sm),
          _Streak(
            streak: streak,
            complete: complete,
            progress: progress,
            active: today,
            align: align,
            alignment: at,
          ),
        ],
      );
      final otherDetails = Padding(
        padding: EdgeInsets.only(top: space.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              !past
                  ? Icons.schedule_rounded
                  : checklistDayIsEditable(date)
                  ? Icons.edit_calendar_rounded
                  : Icons.history_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: space.xs),
            Flexible(
              child: Text(
                !past
                    ? l10n.checklistFutureNote
                    : checklistDayIsEditable(date)
                    ? l10n.checklistYesterdayNote
                    : l10n.checklistPastNote,
                style: noteStyle,
              ),
            ),
          ],
        ),
      );

      return Column(
        crossAxisAlignment: cross,
        mainAxisSize: MainAxisSize.min,
        children: [
          HudaEyebrow(l10n.dailyProgress),
          SizedBox(height: space.xxs),
          _Slot(
            alignment: at,
            shown: complete ? 1 : 0,
            variants: [
              Text(
                context.hudaFormat.localize(l10n.checklistDoneOf(done, total)),
                textAlign: align,
                style: headlineStyle,
              ),
              Text(
                l10n.checklistAllDone,
                textAlign: align,
                style: headlineStyle,
              ),
              Text(
                context.hudaFormat.localize(l10n.checklistDoneOf(total, total)),
                textAlign: align,
                style: headlineStyle,
              ),
            ],
          ),
          _Slot(
            alignment: at,
            shown: today ? 0 : 1,
            variants: [todayDetails, otherDetails],
          ),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: tokens.radius.card,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: tokens.radius.card,
        child: Stack(
          children: [
            Positioned.fill(
              child: Ornament(
                painter: ChecklistInlayFramePainter(inlay: inlay),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                ChecklistInlayFramePainter.clearance() + space.sm,
                ChecklistInlayFramePainter.clearance() + space.sm,
                ChecklistInlayFramePainter.clearance() + space.sm,
                ChecklistInlayFramePainter.clearance() + space.md,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final beside =
                      !large && width >= 270 * math.max(1, scale * 0.85);
                  final star = large
                      ? (width * 0.62).clamp(112.0, 232.0)
                      : (width * 0.3).clamp(88.0, 168.0);
                  final starWidget = ChecklistStar(
                    key: ValueKey(
                      'star-${date.year}-${date.month}-${date.day}',
                    ),
                    progress: progress,
                    complete: complete,
                    size: star,
                    semanticsLabel: headline,
                  );
                  if (!beside) {
                    return Column(
                      children: [
                        starWidget,
                        SizedBox(height: space.md),
                        text(TextAlign.center, CrossAxisAlignment.center),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      starWidget,
                      SizedBox(width: space.lg),
                      Expanded(
                        child: text(TextAlign.start, CrossAxisAlignment.start),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The run under the day's headline: this week's stars over the lattice of
/// weeks and months, and the words for it (or the merge's caption while one
/// lands).
class _Streak extends StatefulWidget {
  const _Streak({
    required this.streak,
    required this.complete,
    required this.progress,
    required this.active,
    required this.align,
    required this.alignment,
  });

  final int streak;
  final bool complete;
  final double progress;
  final bool active;
  final TextAlign align;
  final AlignmentGeometry alignment;

  @override
  State<_Streak> createState() => _StreakState();
}

class _StreakState extends State<_Streak> {
  ChecklistMerge _caption = ChecklistMerge.none;

  void _onCaption(ChecklistMerge caption) {
    if (mounted && caption != _caption) setState(() => _caption = caption);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final label = checklistRunLabel(context.hudaFormat, widget.streak);
    final centered = widget.align == TextAlign.center;
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sealed = style?.copyWith(
      color: tokens.ornament,
      fontWeight: FontWeight.w700,
    );
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          ChecklistStreakRecord(
            streak: widget.streak,
            complete: widget.complete,
            progress: widget.progress,
            active: widget.active,
            centered: centered,
            onCaption: _onCaption,
          ),
          SizedBox(height: tokens.space.xxs),
          _Slot(
            alignment: widget.alignment,
            shown: switch (_caption) {
              ChecklistMerge.none => 0,
              ChecklistMerge.week => 3,
              ChecklistMerge.month => 4,
            },
            variants: [
              for (final text in [
                label,
                l10n.checklistStreakStart,
                checklistRunLabel(context.hudaFormat, widget.streak + 1),
              ])
                Text(text, textAlign: widget.align, style: style),
              for (final merge in [ChecklistMerge.week, ChecklistMerge.month])
                Text(
                  checklistMergeCaption(l10n, merge)!,
                  textAlign: widget.align,
                  style: sealed,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RiseIn extends StatefulWidget {
  const _RiseIn({super.key, required this.child});

  final Widget child;

  @override
  State<_RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<_RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curve,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.4),
        end: Offset.zero,
      ).animate(_curve),
      child: widget.child,
    ),
  );
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.variants,
    required this.shown,
    this.alignment = AlignmentDirectional.topStart,
  });

  final List<Widget> variants;
  final int shown;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final duration = tokens.motion.of(context, tokens.motion.medium);
    return Stack(
      alignment: alignment,
      children: [
        for (var i = 0; i < variants.length; i++)
          IgnorePointer(
            ignoring: i != shown,
            child: ExcludeSemantics(
              excluding: i != shown,
              child: AnimatedOpacity(
                opacity: i == shown ? 1 : 0,
                duration: duration,
                curve: tokens.motion.standard,
                child: variants[i],
              ),
            ),
          ),
      ],
    );
  }
}
