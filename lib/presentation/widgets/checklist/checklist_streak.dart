import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/checklist/checklist_identity.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

/// How a streak reads on the day card: this week's stars, then a sebka
/// lattice where every full week is one cell and every four weeks one
/// month cell, crowned in the details (gold by default).
@immutable
class ChecklistRun {
  const ChecklistRun(this.days);

  final int days;

  int get weeks => days ~/ 7;
  int get rem => days % 7;
  int get months => weeks ~/ 4;
  int get looseWeeks => weeks % 4;
}

enum ChecklistMerge { none, week, month }

/// What finishing today did to the run: seven stars became a week, and
/// perhaps four weeks a month.
ChecklistMerge checklistMergeFor(int days) {
  if (days <= 0 || days % 7 != 0) return ChecklistMerge.none;
  return (days ~/ 7) % 4 == 0 ? ChecklistMerge.month : ChecklistMerge.week;
}

/// The streak record: the week's star row over the lattice, and the merge
/// that plays when today completes a week (and a month).
class ChecklistStreakRecord extends StatefulWidget {
  const ChecklistStreakRecord({
    super.key,
    required this.streak,
    required this.complete,
    required this.progress,
    required this.active,
    this.centered = false,
    this.onCaption,
  });

  /// Days in the run, today included once it's complete.
  final int streak;
  final bool complete;

  /// Today's share done, for today's star in the row.
  final double progress;

  /// Only today's card plays merges.
  final bool active;
  final bool centered;

  /// The merge's caption (week or month sealed) while it shows, else none.
  final ValueChanged<ChecklistMerge>? onCaption;

  static const double height = 60;

  @override
  State<ChecklistStreakRecord> createState() => _ChecklistStreakRecordState();
}

class _ChecklistStreakRecordState extends State<ChecklistStreakRecord>
    with TickerProviderStateMixin {
  late final AnimationController _today = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    value: 1,
  );
  late final AnimationController _merge = AnimationController(vsync: this)
    ..addListener(_cues);
  double _todayFrom = 0;
  double _todayTo = 0;
  ChecklistMerge _kind = ChecklistMerge.none;
  List<_Particle> _particles = const [];
  final Set<int> _fired = {};
  int _run = 0;
  bool _started = false;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  double get _todayShown =>
      _todayFrom +
      (_todayTo - _todayFrom) * Curves.easeOutCubic.transform(_today.value);

  double get _elapsed =>
      _merge.value * (_merge.duration?.inMilliseconds ?? 0).toDouble();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _todayFrom = _todayTo = widget.progress;
  }

  @override
  void didUpdateWidget(ChecklistStreakRecord old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) {
      _todayFrom = _todayShown;
      _todayTo = widget.progress;
      if (_still) {
        _today.value = 1;
      } else {
        _today.forward(from: 0);
      }
    }
    final merge = checklistMergeFor(widget.streak);
    final stepped =
        widget.active &&
        old.active &&
        widget.complete &&
        widget.streak == old.streak + 1 &&
        merge != ChecklistMerge.none;
    if (stepped) {
      _announce(merge);
      if (!_still) _play(merge);
    } else if (widget.streak != old.streak || widget.complete != old.complete) {
      _stop();
    }
  }

  void _announce(ChecklistMerge merge) {
    final caption = checklistMergeCaption(AppLocalizations.of(context)!, merge);
    if (caption == null) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      caption,
      Directionality.of(context),
    );
  }

  void _play(ChecklistMerge merge) {
    final run = ++_run;
    _kind = merge;
    _particles = _Particle.burst(widget.streak, merge);
    _fired.clear();
    _merge
      ..duration = Duration(milliseconds: _Timeline.total(merge).round())
      ..forward(from: 0).whenCompleteOrCancel(() {
        if (!mounted || run != _run) return;
        setState(() => _kind = ChecklistMerge.none);
        widget.onCaption?.call(ChecklistMerge.none);
      });
  }

  // Called while the card rebuilds: the parent's caption resets after it.
  void _stop() {
    if (_kind == ChecklistMerge.none) return;
    _run++;
    _merge.stop();
    _kind = ChecklistMerge.none;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onCaption?.call(ChecklistMerge.none);
    });
  }

  void _once(int id, double at, VoidCallback cue) {
    if (_elapsed >= at && _fired.add(id)) cue();
  }

  // Haptics and captions on the timeline's beats.
  void _cues() {
    if (_kind == ChecklistMerge.none || !mounted) return;
    const lead = _Timeline.lead;
    for (var k = 0; k < 7; k++) {
      _once(k, lead + _Timeline.chargeStagger * k + 130, () {
        HudaHaptics.selection(context);
      });
    }
    _once(10, lead + _Timeline.weekImplode, () => HudaHaptics.light(context));
    _once(11, lead + _Timeline.weekReveal, () {
      HudaHaptics.medium(context);
      widget.onCaption?.call(ChecklistMerge.week);
    });
    if (_kind != ChecklistMerge.month) return;
    const m = lead + _Timeline.monthStart;
    for (var j = 0; j < 4; j++) {
      _once(20 + j, m + 90.0 * j + 150, () => HudaHaptics.selection(context));
    }
    _once(30, m + _Timeline.monthImplode, () => HudaHaptics.light(context));
    _once(31, m + _Timeline.monthReveal, () {
      HudaHaptics.medium(context);
      widget.onCaption?.call(ChecklistMerge.month);
    });
    _once(32, m + _Timeline.monthReveal + 110, () {
      HudaHaptics.medium(context);
    });
  }

  @override
  void dispose() {
    _today.dispose();
    _merge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inlay = ChecklistInlay.of(context);
    final direction = Directionality.of(context);
    final counter = theme.textTheme.labelMedium?.copyWith(
      color: inlay.fillet,
      fontWeight: FontWeight.w700,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : _Geo.rowWidth;
        final scale = math.min(1.0, width / _Geo.rowWidth);
        return RepaintBoundary(
          child: SizedBox(
            width: width,
            height: ChecklistStreakRecord.height * scale,
            child: AnimatedBuilder(
              animation: Listenable.merge([_today, _merge]),
              builder: (context, _) => CustomPaint(
                painter: _RecordPainter(
                  inlay: inlay,
                  days: widget.streak,
                  open: !widget.complete,
                  today: _todayShown,
                  merge: _kind,
                  elapsed: _kind == ChecklistMerge.none ? 0 : _elapsed,
                  particles: _particles,
                  centered: widget.centered,
                  textDirection: direction,
                  counterStyle: counter,
                  digits: context.hudaFormat.digitSystem,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The line that rises when a merge lands.
String? checklistMergeCaption(AppLocalizations l10n, ChecklistMerge merge) =>
    switch (merge) {
      ChecklistMerge.none => null,
      ChecklistMerge.week => l10n.checklistWeekSealed,
      ChecklistMerge.month => l10n.checklistMonthSealed,
    };

/// How the run reads in words: "23 days in a row · 3 weeks".
String checklistRunLabel(HudaFormat format, int days) {
  final l10n = format.l10n;
  if (days <= 0) return l10n.checklistStreakStart;
  final run = ChecklistRun(days);
  final months = run.months > 0
      ? format.localize(l10n.checklistStreakMonths(run.months))
      : null;
  final weeks = run.looseWeeks > 0
      ? format.localize(l10n.checklistStreakWeeks(run.looseWeeks))
      : null;
  final record = months != null && weeks != null
      ? l10n.checklistStreakMonthsWeeks(months, weeks)
      : months ?? weeks;
  final count = format.localize(l10n.checklistStreak(days));
  return record == null ? count : '$count${format.separator}$record';
}

/// Beats of the merge, in milliseconds from the moment today completes.
abstract final class _Timeline {
  /// The big star fills, breathes and bursts first.
  static const double lead = 900;

  // Week, from the end of the lead.
  static const double chargeStagger = 60;
  static const double flyStart = 650;
  static const double flyStagger = 45;
  static const double flyLength = 520;
  static const double weekImplode = 1350;
  static const double weekReveal = 1650;
  static const double weekSettle = 2250;
  static const double weekEnd = 3700;

  // Month, from its own start.
  static const double monthStart = 2700;
  static const double monthOrbit = 500;
  static const double monthImplode = 1500;
  static const double monthReveal = 1850;
  static const double monthSettle = 2700;
  static const double monthEnd = 4400;

  static double total(ChecklistMerge merge) => switch (merge) {
    ChecklistMerge.none => 0,
    ChecklistMerge.week => lead + weekEnd,
    ChecklistMerge.month => lead + monthStart + monthEnd,
  };
}

abstract final class _Geo {
  static const double pitch = 22;
  static const double starR = 8.5;
  static const double rowY = 11;
  static const double latY = 44;
  static const double cellH = 28;
  static const double cellW = cellH * 0.72;
  static const double cellPitch = 18;
  static const double counterW = 26;
  static const double rowWidth = pitch * 7;
}

enum _K { month, week, waiting }

class _Cell {
  const _Cell(this.kind, this.index, this.x);

  final _K kind;
  final int index;
  final double x;
}

class _Lattice {
  _Lattice({
    required this.months,
    required this.weeks,
    required this.waiting,
    required double avail,
  }) {
    const w = _Geo.cellW;
    final capacity = ((avail - w) / _Geo.cellPitch).floor() + 1;
    final needed = months + weeks + (waiting ? 1 : 0);
    collapsed = months > 1 && needed > capacity;
    var x = w / 2 + 0.5;
    if (collapsed) {
      cells.add(_Cell(_K.month, 0, x));
      counterX = x + w / 2 + 3;
      x += _Geo.cellPitch + _Geo.counterW;
    } else {
      for (var i = 0; i < months; i++) {
        cells.add(_Cell(_K.month, i, x));
        x += _Geo.cellPitch;
      }
    }
    for (var i = 0; i < weeks; i++) {
      cells.add(_Cell(_K.week, i, x));
      x += _Geo.cellPitch;
    }
    if (waiting) cells.add(_Cell(_K.waiting, 0, x));
    width = cells.isEmpty ? 0 : cells.last.x + w / 2 + 0.5;
  }

  final int months;
  final int weeks;
  final bool waiting;
  final List<_Cell> cells = [];
  late final bool collapsed;
  double? counterX;
  late final double width;

  double xOf(_K kind, int index) {
    for (final cell in cells) {
      if (cell.kind == kind && (cell.index == index || collapsed)) {
        return cell.x;
      }
    }
    return cells.isEmpty ? _Geo.cellW / 2 : cells.last.x + _Geo.cellPitch;
  }
}

class _Particle {
  const _Particle({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.life,
    required this.delay,
    required this.sway,
    required this.phase,
    required this.kind,
    required this.month,
  });

  final double angle;
  final double speed;
  final double spin;
  final double size;
  final double life;
  final double delay;
  final double sway;
  final double phase;

  /// 0 deep lozenge, 1 gilt lozenge, 2 mote, 3 petal.
  final int kind;
  final bool month;

  static List<_Particle> burst(int seed, ChecklistMerge merge) {
    final random = math.Random(seed * 31 + merge.index);
    double r(double a, double b) => a + random.nextDouble() * (b - a);
    return [
      for (var i = 0; i < 30; i++)
        _Particle(
          angle: i / 30 * math.pi * 2 + r(-0.18, 0.18),
          speed: r(45, 118),
          spin: r(-9, 9),
          size: r(2.6, 5.2),
          life: r(650, 1050),
          delay: r(0, 60),
          sway: 0,
          phase: r(0, math.pi * 2),
          kind: i % 3,
          month: false,
        ),
      if (merge == ChecklistMerge.month)
        for (var i = 0; i < 40; i++)
          _Particle(
            angle: i / 40 * math.pi * 2 + r(-0.2, 0.2),
            speed: r(34, 104),
            spin: r(-6, 6),
            size: r(2.8, 6),
            life: r(1100, 1650),
            delay: r(0, 140),
            sway: r(1.5, 4),
            phase: r(0, math.pi * 2),
            kind: i % 4 == 0 ? 1 : (i % 4 == 1 ? 2 : 3),
            month: true,
          ),
    ];
  }
}

double _seg(double t, double a, double b) =>
    b <= a ? (t >= b ? 1 : 0) : ((t - a) / (b - a)).clamp(0.0, 1.0);

double _lerp(double a, double b, double t) => a + (b - a) * t;

const Curve _pop = ElasticOutCurve(0.55);

class _RecordPainter extends CustomPainter {
  const _RecordPainter({
    required this.inlay,
    required this.days,
    required this.open,
    required this.today,
    this.merge = ChecklistMerge.none,
    this.elapsed = 0,
    this.particles = const [],
    this.centered = false,
    this.textDirection = TextDirection.ltr,
    this.counterStyle,
    this.digits = DigitSystem.western,
  });

  final ChecklistInlay inlay;
  final int days;
  final bool open;
  final double today;
  final ChecklistMerge merge;
  final double elapsed;
  final List<_Particle> particles;
  final bool centered;
  final TextDirection textDirection;
  final TextStyle? counterStyle;

  /// The Numerals setting, for the "×9" months counter.
  final DigitSystem digits;

  bool get _rtl => textDirection == TextDirection.rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(1.0, size.width / _Geo.rowWidth);
    final width = size.width / scale;
    canvas.save();
    canvas.scale(scale);
    final frame = _Frame(this, canvas, width);
    if (merge == ChecklistMerge.none) {
      frame.still();
    } else {
      frame.merging();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RecordPainter old) =>
      old.days != days ||
      old.open != open ||
      old.today != today ||
      old.merge != merge ||
      old.elapsed != elapsed ||
      old.centered != centered ||
      old.textDirection != textDirection ||
      old.digits != digits ||
      old.inlay.deep != inlay.deep ||
      old.inlay.crown != inlay.crown ||
      old.inlay.fillet != inlay.fillet;
}

/// One paint of the record.
class _Frame {
  _Frame(this.p, this.canvas, this.width);

  final _RecordPainter p;
  final Canvas canvas;
  final double width;

  ChecklistInlay get inlay => p.inlay;

  double _ox(double latWidth) =>
      p.centered ? (width - math.max(_Geo.rowWidth, latWidth)) / 2 : 0;

  /// Logical x (from the start edge) to canvas x.
  double _x(double x) => p._rtl ? width - x : x;

  Offset _at(double ox, double x, double y) => Offset(_x(ox + x), y);

  double _starX(double ox, int k) => ox + _Geo.pitch * (k + 0.5);

  // ---- static -------------------------------------------------------------

  void still() {
    final run = ChecklistRun(p.days);
    final lat = _Lattice(
      months: run.months,
      weeks: run.looseWeeks,
      waiting: true,
      avail: width,
    );
    final ox = _ox(lat.width);
    _row(ox, filled: run.rem, open: p.open);
    _latticeLine(lat, ox);
    _cells(lat, ox);
  }

  void _row(double ox, {required int filled, required bool open}) {
    for (var k = 0; k < 7; k++) {
      final c = Offset(_x(_starX(ox, k)), _Geo.rowY);
      if (k < filled) {
        _star(c, progress: 1, heart: 1);
      } else if (open && k == filled) {
        _star(c, progress: p.today, heart: p.today >= 1 ? 1 : 0);
      } else {
        _star(c, progress: 0, heart: 0, alpha: 0.5);
      }
    }
  }

  // ---- merge --------------------------------------------------------------

  void merging() {
    final e = p.elapsed - _Timeline.lead;
    final month = p.merge == ChecklistMerge.month;
    final post = ChecklistRun(p.days);
    final pre = _Lattice(
      months: month ? post.months - 1 : post.months,
      weeks: month ? 3 : post.looseWeeks - 1,
      waiting: true,
      avail: width,
    );
    final mid = month
        ? _Lattice(
            months: post.months - 1,
            weeks: 4,
            waiting: false,
            avail: width,
          )
        : null;
    final end = _Lattice(
      months: post.months,
      weeks: post.looseWeeks,
      waiting: true,
      avail: width,
    );
    final preOx = _ox(pre.width);
    final endOx = _ox(end.width);
    final target = _at(preOx, pre.xOf(_K.waiting, 0), _Geo.latY);

    if (e < 0) {
      // Lead: the seventh star fills with the big one.
      _row(preOx, filled: 6, open: true);
      _latticeLine(pre, preOx);
      _cells(pre, preOx);
      return;
    }

    if (!month) {
      _weekMerge(e, pre, end, preOx, endOx, target, landing: end);
    } else {
      final between = mid!;
      final midOx = _ox(between.width);
      final m = e - _Timeline.monthStart;
      if (m < 0) {
        _weekMerge(e, pre, between, preOx, midOx, target, landing: null);
      } else {
        _monthMerge(m, between, end, midOx, endOx);
      }
    }
  }

  void _weekMerge(
    double e,
    _Lattice pre,
    _Lattice after,
    double preOx,
    double afterOx,
    Offset target, {
    required _Lattice? landing,
  }) {
    final settle = Curves.easeInOutCubic.transform(
      _seg(e, _Timeline.weekSettle, _Timeline.weekSettle + 450),
    );
    final implode = _seg(e, _Timeline.weekImplode, _Timeline.weekReveal);
    final reveal = e - _Timeline.weekReveal;
    final inhale =
        implode * (reveal < 0 ? 1 : 0) +
        (reveal >= 0 ? 1 - _pop.transform(_seg(reveal, 0, 600)) : 0);

    // Lattice under everything; brightens toward the implosion.
    final glow =
        math.max(
          _seg(e, _Timeline.flyStart, _Timeline.weekImplode) * 0.4 +
              implode * 0.6,
          0.0,
        ) *
        (1 - _seg(e, _Timeline.weekReveal, _Timeline.weekSettle + 300));
    final crossfade = pre.collapsed != after.collapsed;
    if (crossfade) {
      _latticeLine(pre, preOx, alpha: 1 - settle, glow: glow, at: target);
      _cells(
        pre,
        preOx,
        alpha: 1 - settle,
        skipWaiting: true,
        inhale: inhale,
        from: target,
      );
      _latticeLine(after, afterOx, alpha: settle);
      _cells(
        after,
        afterOx,
        alpha: settle,
        skipWaiting: true,
        skipWeek: after.weeks - 1,
        inhale: 0,
        from: target,
      );
    } else {
      final ox = _lerp(preOx, afterOx, settle);
      _latticeLine(pre, ox, glow: glow, at: target);
      _cells(pre, ox, skipWaiting: true, inhale: inhale, from: target);
    }
    final land = Offset(
      _x(
        _lerp(preOx, afterOx, settle) +
            _lerp(
              pre.xOf(_K.waiting, 0),
              after.xOf(_K.week, after.weeks - 1),
              settle,
            ),
      ),
      _Geo.latY,
    );

    // The empty row returns after the stars have left.
    for (var k = 0; k < 7; k++) {
      final a = _seg(e, 2300 + 40.0 * k, 2600 + 40.0 * k) * 0.5;
      if (a > 0) {
        final ox = _ox(after.width);
        _star(
          Offset(_x(_starX(_lerp(preOx, ox, settle), k)), _Geo.rowY),
          progress: 0,
          heart: 0,
          alpha: a,
        );
      }
    }
    // New waiting cell, only when nothing else follows.
    if (landing != null) {
      final a = _seg(e, 2500, 2900);
      if (a > 0) {
        _cell(
          _at(afterOx, landing.xOf(_K.waiting, 0), _Geo.latY),
          _K.waiting,
          alpha: a,
        );
      }
    }

    // Before the reveal: the waiting cell charges as stars arrive.
    if (reveal < 0) {
      var arrived = 0;
      for (var k = 0; k < 7; k++) {
        final end =
            _Timeline.flyStart + _Timeline.flyStagger * k + _Timeline.flyLength;
        if (e >= end) arrived++;
      }
      _cell(target, _K.waiting, alpha: 0.45 + 0.55 * arrived / 7);
      _charge(target, arrived / 7, implode, rays: 7, reach: 24);
      // Arrival sparks.
      for (var k = 0; k < 7; k++) {
        final end =
            _Timeline.flyStart + _Timeline.flyStagger * k + _Timeline.flyLength;
        final s = _seg(e, end, end + 180);
        if (s > 0 && s < 1) _ring(target, 3 + 9 * s, 1.2 * (1 - s), 1 - s);
      }
    }

    // The seven stars: charge, rise, fly in.
    final ox0 = preOx;
    final first = Offset(_x(_starX(ox0, 0)), _Geo.rowY);
    final thread = _seg(e, 0, 520);
    if (thread > 0 && e < _Timeline.flyStart + 200) {
      final last = Offset(_x(_starX(ox0, 6)), _Geo.rowY);
      final to = Offset.lerp(first, last, thread)!;
      final fade = 1 - _seg(e, _Timeline.flyStart, _Timeline.flyStart + 200);
      canvas.drawLine(
        first,
        to,
        Paint()
          ..strokeWidth = 1.2
          ..color = inlay.fillet.withValues(alpha: 0.7 * fade),
      );
    }
    for (var k = 0; k < 7; k++) {
      final home = Offset(_x(_starX(ox0, k)), _Geo.rowY);
      final c0 = _Timeline.chargeStagger * k;
      final pulse = _seg(e, c0, c0 + 260);
      final charged = pulse <= 0
          ? 1.0
          : pulse < 1
          ? 1 + 0.35 * math.sin(math.pi * pulse) + 0.12 * pulse
          : 1.12;
      final start = _Timeline.flyStart + _Timeline.flyStagger * k;
      final u = _seg(e, start, start + _Timeline.flyLength);
      if (u >= 1) continue;
      final halo = _seg(e, c0, c0 + 200);
      if (u <= 0) {
        if (halo > 0) _halo(home, _Geo.starR * 2.1, 0.45 * halo);
        _star(home, progress: 1, heart: 1, scale: charged);
        continue;
      }
      final eased = Curves.easeInCubic.transform(u);
      final lift = Curves.easeOutCubic.transform(_seg(u, 0, 0.25)) * 6;
      final control = Offset(
        (home.dx + target.dx) / 2 + (k - 3) * 6,
        -16 - (k.isEven ? 4 : 0),
      );
      Offset along(double v) {
        final a = Offset.lerp(home - Offset(0, lift), control, v)!;
        final b = Offset.lerp(control, target, v)!;
        return Offset.lerp(a, b, v)!;
      }

      for (var j = 5; j >= 1; j--) {
        final v = eased - 0.045 * j;
        if (v <= 0) continue;
        _mote(
          along(v),
          2.4 * (1 - j / 6),
          inlay.fillet.withValues(alpha: 0.55 * (1 - j / 6)),
        );
      }
      final spin = (p._rtl ? -1 : 1) * eased * math.pi * 2.4;
      _halo(
        along(eased),
        _Geo.starR * 1.8 * (1.1 - eased * 0.6),
        0.4 * (1 - eased * 0.5),
      );
      _star(
        along(eased),
        progress: 1,
        heart: 1,
        scale: _lerp(1.12, 0.3, eased),
        rotation: spin,
      );
    }

    if (reveal < 0) return;
    _reveal(target, reveal, big: false);
    // The new week cell pops, then glides home if the layout shifted.
    final pop = _pop.transform(_seg(reveal, 0, 600));
    _cell(land, _K.week, scale: pop);
    final glint = _seg(e, _Timeline.weekSettle, _Timeline.weekSettle + 450);
    if (glint > 0 && glint < 1) _glint(land, glint, 1);
    _sparkles(land, e - _Timeline.weekSettle, 3, seed: 1);
    _particlesAt(target, reveal, month: false);
  }

  void _monthMerge(
    double m,
    _Lattice mid,
    _Lattice end,
    double midOx,
    double endOx,
  ) {
    final weeks = [
      for (var j = 0; j < 4; j++) _at(midOx, mid.xOf(_K.week, j), _Geo.latY),
    ];
    final center = Offset(
      weeks.map((o) => o.dx).reduce((a, b) => a + b) / 4,
      _Geo.latY,
    );
    final orbit = _seg(m, _Timeline.monthOrbit, _Timeline.monthImplode);
    final implode = _seg(m, _Timeline.monthImplode, _Timeline.monthReveal);
    final reveal = m - _Timeline.monthReveal;
    final settle = Curves.easeInOutCubic.transform(
      _seg(m, _Timeline.monthSettle, _Timeline.monthSettle + 500),
    );
    final hush = (orbit * 0.35 + implode * 0.25) * (1 - _seg(reveal, 0, 500));

    // Row stays empty and dims with the hush.
    for (var k = 0; k < 7; k++) {
      final ox = _lerp(midOx, endOx, settle);
      _star(
        Offset(_x(_starX(ox, k)), _Geo.rowY),
        progress: 0,
        heart: 0,
        alpha: 0.5 * (1 - hush),
      );
    }

    // Months already earned stay put (crossfading if the layout collapses).
    final crossfade = mid.collapsed != end.collapsed;
    final monthsBefore = mid.months;
    if (crossfade) {
      _latticeLine(mid, midOx, alpha: (1 - settle) * (1 - hush));
      _cells(mid, midOx, alpha: (1 - settle) * (1 - hush), onlyMonths: true);
      _latticeLine(end, endOx, alpha: settle);
      _cells(
        end,
        endOx,
        alpha: settle,
        onlyMonths: true,
        skipMonth: end.collapsed ? -1 : end.months - 1,
      );
    } else {
      final ox = _lerp(midOx, endOx, settle);
      final lineAlpha = 1 - hush - (1 - settle) * orbit * 0.6;
      _latticeLine(settle > 0 ? end : mid, ox, alpha: lineAlpha.clamp(0, 1));
      _cells(
        mid,
        ox,
        alpha: 1 - hush,
        onlyMonths: true,
        counter: !end.collapsed,
      );
    }
    if (end.collapsed && mid.collapsed) {
      _counter(
        end,
        _lerp(midOx, endOx, settle),
        monthsBefore,
        end.months,
        _seg(m, _Timeline.monthSettle + 300, _Timeline.monthSettle + 700),
      );
    }

    if (reveal < 0) {
      // Awaken, then orbit and spiral into one.
      final ring = Curves.easeInOutCubic.transform(_seg(orbit, 0, 0.3));
      final spiral = Curves.easeInCubic.transform(_seg(orbit, 0.3, 1));
      final dir = p._rtl ? -1.0 : 1.0;
      if (orbit > 0) {
        // The month's frame appears and turns around the gathering.
        final frame = _seg(orbit, 0, 0.5) * (1 - implode);
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(dir * orbit * math.pi * 0.75);
        canvas.translate(-center.dx, -center.dy);
        _outline(
          center,
          _Geo.cellH * 1.55,
          inlay.fillet.withValues(alpha: 0.55 * frame),
        );
        canvas.restore();
      }
      for (var j = 0; j < 4; j++) {
        final a0 = 90.0 * j;
        final pulse = _seg(m, a0, a0 + 300);
        final wake = pulse > 0 && pulse < 1
            ? 1 + 0.25 * math.sin(math.pi * pulse)
            : 1.0;
        final angle =
            -math.pi / 2 +
            j * math.pi / 2 +
            dir * spiral * math.pi * 5 +
            dir * ring * math.pi * 0.25;
        final radius = 16 * (1 - spiral);
        final onRing =
            center + Offset(math.cos(angle), math.sin(angle)) * radius;
        final pos = Offset.lerp(weeks[j], onRing, ring)!;
        if (spiral > 0) {
          for (var t = 4; t >= 1; t--) {
            final back = spiral - 0.05 * t;
            if (back <= 0) continue;
            final ba =
                -math.pi / 2 +
                j * math.pi / 2 +
                dir * Curves.easeInCubic.transform(back) * math.pi * 5 +
                dir * math.pi * 0.25;
            final br = 16 * (1 - Curves.easeInCubic.transform(back));
            _mote(
              center + Offset(math.cos(ba), math.sin(ba)) * br,
              2.6 * (1 - t / 5),
              inlay.fillet.withValues(alpha: 0.5 * (1 - t / 5)),
            );
          }
        }
        final halo = _seg(m, a0, a0 + 200);
        if (halo > 0) _halo(pos, _Geo.cellH * 0.8, 0.4 * halo);
        _cell(
          pos,
          _K.week,
          scale: wake * _lerp(1, 0.45, spiral),
          rotation: dir * spiral * math.pi * 3,
        );
      }
      // The gathered light trembles just before it opens.
      final tremble =
          Offset(math.sin(m * 0.09) * 1.3, math.cos(m * 0.113) * 1.1) *
          Curves.easeInCubic.transform(implode);
      _charge(center + tremble, orbit, implode, rays: 8, reach: 36);
      return;
    }

    // Reveal: the month cell blooms at the centre, then takes its place.
    _reveal(center, reveal, big: true);
    final home = _at(endOx, end.xOf(_K.month, end.months - 1), _Geo.latY);
    final pos = Offset.lerp(center, home, settle)!;
    final grow = _pop.transform(_seg(reveal, 0, 700));
    final bloom = [
      for (var i = 0; i < 4; i++)
        Curves.easeOutBack.transform(
          _seg(reveal, 100 + 80.0 * i, 350 + 80.0 * i),
        ),
    ];
    _cell(pos, _K.month, scale: grow * _lerp(1.4, 1, settle), petals: bloom);
    final glint = _seg(
      m,
      _Timeline.monthSettle + 500,
      _Timeline.monthSettle + 950,
    );
    if (glint > 0 && glint < 1) _glint(pos, glint, 1);
    _sparkles(pos, reveal - 300, 5, seed: 2);
    _particlesAt(center, reveal, month: true);

    final waiting = _seg(
      m,
      _Timeline.monthSettle + 500,
      _Timeline.monthSettle + 900,
    );
    if (waiting > 0) {
      _cell(
        _at(endOx, end.xOf(_K.waiting, 0), _Geo.latY),
        _K.waiting,
        alpha: waiting,
      );
    }
  }

  // ---- effects ------------------------------------------------------------

  /// Gathering light at a point: core, glow and turning rays.
  void _charge(
    Offset c,
    double fill,
    double implode, {
    required int rays,
    required double reach,
  }) {
    if (fill <= 0 && implode <= 0) return;
    final core = _lerp(
      2 + fill * 6,
      1.4,
      Curves.easeInCubic.transform(implode),
    );
    _halo(c, 8 + fill * 10 + implode * 14, 0.25 + 0.35 * fill + 0.3 * implode);
    canvas.drawCircle(c, core, Paint()..color = inlay.glint);
    canvas.drawCircle(
      c,
      core * 0.6,
      Paint()..color = inlay.fillet.withValues(alpha: 0.9),
    );
    if (implode <= 0) return;
    final turn = implode * math.pi / 3 * (p._rtl ? -1 : 1);
    final length = 6 + reach * Curves.easeOutCubic.transform(implode);
    for (var i = 0; i < rays; i++) {
      final a = turn + i * math.pi * 2 / rays;
      final long = i.isEven || rays < 8 ? length : length * 0.6;
      _ray(c, a, long, 1.8, implode);
    }
  }

  /// Flash, shockwaves and fading rays at the moment of reveal.
  void _reveal(Offset c, double r, {required bool big}) {
    final reach = big ? 72.0 : 56.0;
    _beam(c, r, big: big);
    final f = _seg(r, 0, big ? 420 : 350);
    if (f < 1) {
      final radius = 6 + reach * Curves.easeOutCubic.transform(f);
      final a = math.pow(1 - f, 1.5).toDouble();
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              inlay.glint.withValues(alpha: 0.95 * a),
              inlay.fillet.withValues(alpha: 0.55 * a),
              inlay.fillet.withValues(alpha: 0),
            ],
            stops: const [0, 0.35, 1],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }
    for (final (delay, size) in [
      (0.0, 1.0),
      (90.0, 0.7),
      if (big) (200.0, 1.25),
    ]) {
      final s = _seg(r, delay, delay + (big ? 650 : 500));
      if (s <= 0 || s >= 1) continue;
      final eased = Curves.easeOutCubic.transform(s);
      _ring(
        c,
        8 + reach * size * eased,
        (big ? 3 : 2.4) * (1 - s) + 0.4,
        1 - s,
      );
    }
    final fade = 1 - _seg(r, 0, 260);
    if (fade > 0) {
      final rays = big ? 8 : 7;
      for (var i = 0; i < rays; i++) {
        _ray(
          c,
          i * math.pi * 2 / rays,
          (big ? 42 : 30) * (1 + (1 - fade)),
          2,
          fade,
        );
      }
    }
  }

  /// A column of light rising from the reveal, as a pull lands.
  void _beam(Offset c, double r, {required bool big}) {
    final life = big ? 1100.0 : 800.0;
    final t = _seg(r, 0, life);
    if (t <= 0 || t >= 1) return;
    final rise = Curves.easeOutCubic.transform(_seg(t, 0, 0.35));
    final a =
        math.sin(math.pi * math.min(1, t * 1.6)) *
        math.pow(1 - t, 0.6).toDouble();
    final height = (big ? 110.0 : 70.0) * rise;
    for (final (width, strength) in [
      (big ? 26.0 : 16.0, 0.35),
      (big ? 9.0 : 6.0, 0.8),
    ]) {
      final rect = Rect.fromLTWH(
        c.dx - width / 2,
        c.dy - height,
        width,
        height + 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(width / 2)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              inlay.glint.withValues(alpha: strength * a),
              inlay.fillet.withValues(alpha: 0.6 * strength * a),
              inlay.fillet.withValues(alpha: 0),
            ],
            stops: const [0, 0.35, 1],
          ).createShader(rect),
      );
    }
  }

  void _particlesAt(Offset origin, double r, {required bool month}) {
    for (final particle in p.particles) {
      if (particle.month != month) continue;
      final age = r - particle.delay;
      if (age <= 0 || age >= particle.life) continue;
      final t = age / 1000;
      final life = particle.life / 1000;
      final drag = 1 - 0.4 * (t / life);
      final pos =
          origin +
          Offset(math.cos(particle.angle), math.sin(particle.angle)) *
              particle.speed *
              t *
              drag +
          Offset(
            math.sin(t * 6 + particle.phase) * particle.sway,
            0.5 * 64 * t * t,
          );
      final a = math.pow(1 - age / particle.life, 1.2).toDouble();
      final angle = particle.angle + particle.spin * t;
      switch (particle.kind) {
        case 0:
          _lozenge(
            pos,
            angle,
            particle.size * 1.6,
            particle.size * 0.8,
            inlay.deep.withValues(alpha: a),
          );
        case 1:
          _lozenge(
            pos,
            angle,
            particle.size * 1.6,
            particle.size * 0.8,
            inlay.fillet.withValues(alpha: a),
          );
        case 2:
          _mote(pos, particle.size * 0.45, inlay.fillet.withValues(alpha: a));
        default:
          _petal(pos, angle, particle.size, inlay.fillet.withValues(alpha: a));
      }
    }
  }

  void _sparkles(Offset c, double t, int count, {required int seed}) {
    if (t <= 0) return;
    final random = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final at = i * 140.0 + random.nextDouble() * 60;
      final s = _seg(t, at, at + 520);
      if (s <= 0 || s >= 1) continue;
      final angle = random.nextDouble() * math.pi * 2;
      final distance = 10 + random.nextDouble() * 10;
      final pos = c + Offset(math.cos(angle), math.sin(angle)) * distance;
      final size = (2.5 + random.nextDouble() * 2.5) * math.sin(math.pi * s);
      _gleam(pos, size, inlay.fillet.withValues(alpha: math.sin(math.pi * s)));
    }
  }

  void _glint(Offset c, double t, double scale) {
    final path = _cellPath(c, _Geo.cellH * scale);
    final bounds = path.getBounds();
    final x = _lerp(
      bounds.left - 10,
      bounds.right + 10,
      p._rtl
          ? 1 - Curves.easeInOut.transform(t)
          : Curves.easeInOut.transform(t),
    );
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          colors: [
            inlay.glint.withValues(alpha: 0),
            inlay.glint,
            inlay.glint.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTRB(x - 7, bounds.top, x + 7, bounds.bottom)),
    );
    canvas.restore();
  }

  // ---- marks --------------------------------------------------------------

  void _latticeLine(
    _Lattice lat,
    double ox, {
    double alpha = 1,
    double glow = 0,
    Offset? at,
  }) {
    if (lat.cells.isEmpty || alpha <= 0) return;
    final a = Offset(_x(ox + lat.cells.first.x - _Geo.cellW / 2), _Geo.latY);
    final b = Offset(_x(ox + lat.cells.last.x + _Geo.cellW / 2), _Geo.latY);
    canvas.drawLine(
      a,
      b,
      Paint()
        ..strokeWidth = 0.8
        ..color = inlay.open.withValues(alpha: inlay.open.a * 0.8 * alpha),
    );
    if (glow > 0 && at != null) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = 1.6
          ..shader = RadialGradient(
            colors: [
              inlay.fillet.withValues(alpha: glow * alpha),
              inlay.fillet.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: at, radius: 60)),
      );
    }
  }

  void _cells(
    _Lattice lat,
    double ox, {
    double alpha = 1,
    bool skipWaiting = false,
    int skipWeek = -1,
    int skipMonth = -2,
    bool onlyMonths = false,
    bool counter = true,
    double inhale = 0,
    Offset? from,
  }) {
    if (alpha <= 0) return;
    for (final cell in lat.cells) {
      if (cell.kind == _K.waiting && (skipWaiting || onlyMonths)) continue;
      if (cell.kind == _K.week && (onlyMonths || cell.index == skipWeek)) {
        continue;
      }
      if (cell.kind == _K.month && cell.index == skipMonth) continue;
      final c = _at(ox, cell.x, _Geo.latY);
      var scale = 1.0;
      if (inhale != 0 && from != null) {
        final near = 1 - ((c - from).distance / 60).clamp(0.0, 1.0);
        scale = 1 - 0.1 * inhale * near;
      }
      _cell(c, cell.kind, alpha: alpha, scale: scale);
    }
    if (lat.collapsed && counter) {
      _counter(lat, ox, lat.months, lat.months, 1, alpha: alpha);
    }
  }

  void _counter(
    _Lattice lat,
    double ox,
    int from,
    int to,
    double t, {
    double alpha = 1,
  }) {
    final style = p.counterStyle;
    final at = lat.counterX;
    if (style == null || at == null || alpha <= 0) return;
    void draw(int n, double dy, double a) {
      if (a <= 0) return;
      final painter = TextPainter(
        text: TextSpan(
          text: '×${p.digits.number(n)}',
          style: p.digits.style(style).copyWith(
            color: style.color?.withValues(
              alpha: (style.color?.a ?? 1) * a * alpha,
            ),
          ),
        ),
        textDirection: p.textDirection,
      )..layout();
      final left = p._rtl ? width - (ox + at) - painter.width : ox + at;
      painter
        ..paint(canvas, Offset(left, _Geo.latY - painter.height / 2 + dy))
        ..dispose();
    }

    if (from == to || t >= 1) {
      draw(to, 0, 1);
    } else {
      final e = Curves.easeInOutCubic.transform(t);
      draw(from, -8 * e, 1 - e);
      draw(to, 8 * (1 - e), e);
    }
  }

  Path _cellPath(Offset c, double h) {
    final w = h * 0.72;
    final t = c + Offset(0, -h / 2);
    final r = c + Offset(w / 2, 0);
    final b = c + Offset(0, h / 2);
    final l = c + Offset(-w / 2, 0);
    Offset ctl(Offset a, Offset z) => c + ((a + z) / 2 - c) * 0.44;
    final path = Path()..moveTo(t.dx, t.dy);
    for (final (a, z) in [(t, r), (r, b), (b, l), (l, t)]) {
      final k = ctl(a, z);
      path.quadraticBezierTo(k.dx, k.dy, z.dx, z.dy);
    }
    return path..close();
  }

  void _outline(Offset c, double h, Color color) {
    canvas.drawPath(
      _cellPath(c, h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color,
    );
  }

  void _cell(
    Offset c,
    _K kind, {
    double alpha = 1,
    double scale = 1,
    double rotation = 0,
    List<double>? petals,
  }) {
    if (alpha <= 0 || scale <= 0) return;
    final h = _Geo.cellH * scale;
    if (rotation != 0) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rotation);
      canvas.translate(-c.dx, -c.dy);
    }
    final path = _cellPath(c, h);
    switch (kind) {
      case _K.waiting:
        _dashed(
          path,
          inlay.open.withValues(alpha: inlay.open.a * alpha),
          math.min(1.0, alpha * 1.6) > 0.9 ? 1.0 : 0.8,
        );
      case _K.week:
        canvas
          ..drawPath(
            path,
            Paint()..color = inlay.deep.withValues(alpha: inlay.deep.a * alpha),
          )
          ..drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = inlay.fillet.withValues(alpha: alpha),
          );
        // Seven stars became this: a small heptagram cut into its heart.
        _heptagram(c, h * 0.17, inlay.seal.withValues(alpha: alpha));
      case _K.month:
        canvas
          ..drawPath(
            path,
            Paint()..color = inlay.crown.withValues(alpha: alpha),
          )
          ..drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8
              ..color = inlay.crownEdge.withValues(
                alpha: inlay.crownEdge.a * alpha,
              ),
          );
        // Four weeks, four petals.
        for (var i = 0; i < 4; i++) {
          final grow = petals == null ? 1.0 : petals[i];
          if (grow <= 0) continue;
          final a = i * math.pi / 2 - math.pi / 2;
          final at = c + Offset(math.cos(a), math.sin(a)) * h * 0.1 * grow;
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(a);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: h * 0.12 * grow,
              height: h * 0.065 * grow,
            ),
            Paint()..color = inlay.crownMark.withValues(alpha: alpha),
          );
          canvas.restore();
        }
        canvas.drawCircle(
          c,
          h * 0.045,
          Paint()..color = inlay.crownHeart.withValues(alpha: alpha),
        );
    }
    if (rotation != 0) canvas.restore();
  }

  void _heptagram(Offset c, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 14; i++) {
      final a = -math.pi / 2 + i * math.pi / 7;
      final radius = i.isEven ? r : r * 0.5;
      final point = c + Offset(math.cos(a), math.sin(a)) * radius;
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  void _dashed(Path path, Color color, double width) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 1.8), paint);
        d += 3.6;
      }
    }
  }

  void _star(
    Offset c, {
    required double progress,
    required double heart,
    double alpha = 1,
    double scale = 1,
    double rotation = 0,
  }) {
    if (alpha <= 0 || scale <= 0) return;
    const box = _Geo.starR * 2 + 1;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (rotation != 0) canvas.rotate(rotation);
    if (scale != 1) canvas.scale(scale);
    canvas.translate(-box / 2, -box / 2);
    ChecklistStarPainter(
      inlay: alpha >= 1 ? inlay : _faded(alpha),
      progress: progress,
      heart: heart,
      textDirection: p.textDirection,
      fillets: false,
    ).paint(canvas, const Size.square(box));
    canvas.restore();
  }

  ChecklistInlay _faded(double a) => ChecklistInlay(
    deep: inlay.deep.withValues(alpha: inlay.deep.a * a),
    light: inlay.light.withValues(alpha: inlay.light.a * a),
    fillet: inlay.fillet.withValues(alpha: inlay.fillet.a * a),
    open: inlay.open.withValues(alpha: inlay.open.a * a),
    heart: inlay.heart.withValues(alpha: inlay.heart.a * a),
    seal: inlay.seal.withValues(alpha: inlay.seal.a * a),
    heartSeal: inlay.heartSeal.withValues(alpha: inlay.heartSeal.a * a),
    crown: inlay.crown.withValues(alpha: inlay.crown.a * a),
    crownEdge: inlay.crownEdge.withValues(alpha: inlay.crownEdge.a * a),
    crownMark: inlay.crownMark.withValues(alpha: inlay.crownMark.a * a),
    crownHeart: inlay.crownHeart.withValues(alpha: inlay.crownHeart.a * a),
    glint: inlay.glint.withValues(alpha: inlay.glint.a * a),
  );

  void _halo(Offset c, double radius, double a) {
    if (a <= 0 || radius <= 0) return;
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            inlay.fillet.withValues(alpha: a),
            inlay.fillet.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: radius)),
    );
  }

  void _ring(Offset c, double radius, double stroke, double a) {
    if (a <= 0) return;
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = inlay.fillet.withValues(alpha: a),
    );
  }

  void _ray(Offset c, double angle, double length, double base, double a) {
    if (a <= 0) return;
    final dir = Offset(math.cos(angle), math.sin(angle));
    final normal = Offset(-dir.dy, dir.dx);
    final start = c + dir * 3;
    final tip = c + dir * length;
    final path = Path()
      ..moveTo((start + normal * base / 2).dx, (start + normal * base / 2).dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo((start - normal * base / 2).dx, (start - normal * base / 2).dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [
            inlay.glint.withValues(alpha: a),
            inlay.fillet.withValues(alpha: 0.6 * a),
            inlay.fillet.withValues(alpha: 0),
          ],
          stops: const [0, 0.4, 1],
        ).createShader(Rect.fromCircle(center: c, radius: length)),
    );
  }

  void _mote(Offset c, double r, Color color) {
    if (r <= 0) return;
    canvas.drawCircle(c, r, Paint()..color = color);
  }

  void _lozenge(Offset c, double angle, double length, double w, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    canvas.drawPath(
      Path()
        ..moveTo(-length / 2, 0)
        ..lineTo(0, -w / 2)
        ..lineTo(length / 2, 0)
        ..lineTo(0, w / 2)
        ..close(),
      Paint()..color = color,
    );
    canvas.restore();
  }

  void _petal(Offset c, double angle, double size, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size * 1.5,
        height: size * 0.7,
      ),
      Paint()..color = color,
    );
    canvas.restore();
  }

  void _gleam(Offset c, double size, Color color) {
    if (size <= 0) return;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final r = i.isEven ? size : size * 0.22;
      final point = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }
}
