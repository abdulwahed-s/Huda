import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_lantern_border.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_countdown.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';

/// Picks a time in a sheet that takes the light of the time being chosen:
/// a sky drawn behind the whole sheet, gliding as the wheels turn.
Future<TimeOfDay?> showHudaTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? title,
  bool daily = false,
  DateTime Function() clock = DateTime.now,
}) {
  return showHudaSheet<TimeOfDay>(
    context: context,
    title: title ?? MaterialLocalizations.of(context).timePickerDialHelpText,
    maxDialogWidth: 420,
    backdrop: (context, frame) =>
        _HudaSky(initialTime: initialTime, child: frame),
    builder: (context) =>
        _TimePickerSheet(initialTime: initialTime, clock: daily ? clock : null),
  );
}

class _TimePickerSheet extends StatefulWidget {
  const _TimePickerSheet({required this.initialTime, this.clock});

  final TimeOfDay initialTime;

  final DateTime Function()? clock;

  @override
  State<_TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<_TimePickerSheet> {
  late TimeOfDay _time = widget.initialTime;

  void _done() => Navigator.of(context).pop(_time);

  void _set(TimeOfDay time) {
    if (time == _time) return;
    setState(() => _time = time);
    _SkyScope.of(context, listen: false)?.show(time);
  }

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final short = MediaQuery.sizeOf(context).height < 560;
    final picker = HudaTimePicker(
      initialTime: widget.initialTime,
      time: _time,
      onChanged: _set,
      autofocus: !HudaHaptics.available(context),
      visibleItems: short ? 3 : 5,
    );
    final done = FilledButton(
      key: const ValueKey('huda-time-picker-done'),
      onPressed: _done,
      child: Text(AppLocalizations.of(context)!.done),
    );
    final clock = widget.clock;
    final hint = clock == null ? null : HudaNextTime(time: _time, clock: clock);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _done,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _done,
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HudaDayPath(time: _time, height: short ? 40 : 64, onChanged: _set),
          SizedBox(height: short ? space.xs : space.md),
          if (short)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: picker),
                SizedBox(width: space.md),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (hint != null) ...[hint, SizedBox(height: space.sm)],
                      done,
                    ],
                  ),
                ),
              ],
            )
          else ...[
            picker,
            SizedBox(height: space.xl),
            Row(
              children: [
                Expanded(child: hint ?? const SizedBox.shrink()),
                SizedBox(width: space.md),
                done,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

enum _Part { hour, minute, period }

class HudaTimePicker extends StatefulWidget {
  const HudaTimePicker({
    super.key,
    required this.initialTime,
    required this.onChanged,
    this.time,
    this.autofocus = false,
    this.visibleItems = 5,
  });

  final TimeOfDay initialTime;
  final ValueChanged<TimeOfDay> onChanged;

  /// The time set from outside (the day path). When it differs from the
  /// wheels, they turn to it without reporting the hours they pass.
  final TimeOfDay? time;
  final bool autofocus;

  final int visibleItems;

  @override
  State<HudaTimePicker> createState() => _HudaTimePickerState();
}

class _HudaTimePickerState extends State<HudaTimePicker> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);
  late final _period = FixedExtentScrollController(
    initialItem: _hour >= 12 ? 1 : 0,
  );
  final _focus = {
    for (final part in _Part.values) part: FocusNode(debugLabel: part.name),
  };
  _Part? _highlighted;

  bool _quiet = false;
  bool _periodMoving = false;

  int _following = 0;

  String _typed = '';
  _Part? _typedPart;
  Timer? _typedTimer;

  @override
  void didUpdateWidget(HudaTimePicker old) {
    super.didUpdateWidget(old);
    final time = widget.time;
    if (time == null || (time.hour == _hour && time.minute == _minute)) return;
    _hour = time.hour;
    _minute = time.minute;
    _following++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncPeriod();
      Future.wait([
        _moveTo(_hours, _nearest(_hours.selectedItem, _hour, 24)),
        _moveTo(_minutes, _nearest(_minutes.selectedItem, _minute, 60)),
      ]).whenComplete(() {
        _following--;
        if (mounted && _following == 0) _settle();
      });
    });
  }

  /// After following: a finger may have caught a wheel on the way, so
  /// what the wheels show wins.
  void _settle() {
    if (!_hours.hasClients || !_minutes.hasClients) return;
    final hour = _hours.selectedItem % 24;
    final minute = _minutes.selectedItem % 60;
    if (hour == _hour && minute == _minute) return;
    _hour = hour;
    _minute = minute;
    _syncPeriod();
    _changed();
  }

  @override
  void dispose() {
    _typedTimer?.cancel();
    _hours.dispose();
    _minutes.dispose();
    _period.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// The app's Time format, not the locale's own pattern (Material's
  /// German, Turkish or Bengali patterns are 24-hour even when the person
  /// chose 12-hour).
  bool get _twelveHour => !HudaNumeralsScope.use24HourOf(context);

  static TimeOfDayFormat _format(BuildContext context) =>
      MaterialLocalizations.of(context).timeOfDayFormat(
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  FixedExtentScrollController _controller(_Part part) => switch (part) {
    _Part.hour => _hours,
    _Part.minute => _minutes,
    _Part.period => _period,
  };

  Duration get _step =>
      context.tokens.motion.of(context, context.tokens.motion.short);

  void _changed() {
    setState(() {});
    widget.onChanged(TimeOfDay(hour: _hour, minute: _minute));
  }

  void _tick() {
    if (!_quiet) HudaHaptics.selection(context);
  }

  void _onHour(int item) {
    if (_following > 0) return;
    final hour = item % 24;
    if (hour == _hour) return;
    _hour = hour;
    _tick();
    _syncPeriod();
    _changed();
  }

  void _onMinute(int item) {
    if (_following > 0) return;
    final minute = item % 60;
    if (minute == _minute) return;
    _minute = minute;
    _tick();
    _changed();
  }

  void _onPeriod(int item) {
    if (_periodMoving) return;
    final pm = item == 1;
    if ((_hour >= 12) == pm) return;
    _tick();
    _quiet = true;
    _hours.jumpToItem(_hours.selectedItem + (pm ? 12 : -12));
    _quiet = false;
  }

  void _syncPeriod() {
    if (!_twelveHour || !_period.hasClients || _periodMoving) return;
    final target = _hour >= 12 ? 1 : 0;
    if (_period.selectedItem == target) return;
    _periodMoving = true;
    _moveTo(_period, target).whenComplete(() {
      _periodMoving = false;
      if (mounted) _syncPeriod();
    });
  }

  Future<void> _moveTo(FixedExtentScrollController controller, int item) {
    if (!controller.hasClients) return Future.value();
    final duration = _step;
    if (duration == Duration.zero) {
      controller.jumpToItem(item);
      return Future.value();
    }
    return controller.animateToItem(
      item,
      duration: duration,
      curve: context.tokens.motion.standard,
    );
  }

  void _stepBy(_Part part, int delta) {
    final controller = _controller(part);
    if (!controller.hasClients) return;
    var target = controller.selectedItem + delta;
    if (part == _Part.period) target = target.clamp(0, 1);
    _moveTo(controller, target);
  }

  static int _nearest(int current, int value, int length) {
    var target = current - current % length + value;
    if (target - current > length / 2) target -= length;
    if (current - target > length / 2) target += length;
    return target;
  }

  void _setHour(int hour) =>
      _moveTo(_hours, _nearest(_hours.selectedItem, hour, 24));

  void _setPeriod(bool pm) {
    if (!_twelveHour) return;
    _moveTo(_period, pm ? 1 : 0);
  }

  void _type(_Part part, int digit) {
    if (part == _Part.period) return;
    if (_typedPart != part) _typed = '';
    _typedPart = part;
    _typedTimer?.cancel();
    _typedTimer = Timer(const Duration(milliseconds: 1500), () => _typed = '');
    final twelve = _twelveHour;
    final max = part == _Part.minute ? 59 : (twelve ? 12 : 23);
    var typed = '$_typed$digit';
    if (int.parse(typed) > max || typed.length > 2) typed = '$digit';
    final value = int.parse(typed);
    _typed = typed;
    if (part == _Part.hour) {
      if (!twelve) {
        _setHour(value);
      } else if (value > 0) {
        _setHour(value % 12 + (_hour >= 12 ? 12 : 0));
      }
    } else {
      _moveTo(_minutes, _nearest(_minutes.selectedItem, value, 60));
    }
    if (typed.length == 2 || value * 10 > max) {
      _typed = '';
      final next = part == _Part.hour
          ? _Part.minute
          : (twelve ? _Part.period : null);
      if (next != null) _focus[next]!.requestFocus();
    }
  }

  KeyEventResult _onKey(_Part part, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      _stepBy(part, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _stepBy(part, 1);
      return KeyEventResult.handled;
    }
    final char = event.character;
    if (char == null || char.isEmpty) return KeyEventResult.ignored;
    final digit = int.tryParse(char);
    if (digit != null) {
      _type(part, digit);
      return KeyEventResult.handled;
    }
    final l10n = AppLocalizations.of(context)!;
    final lower = char.toLowerCase();
    bool starts(String label) =>
        label.isNotEmpty && label.toLowerCase().startsWith(lower);
    if (_twelveHour && starts(l10n.timeAm)) {
      _setPeriod(false);
      return KeyEventResult.handled;
    }
    if (_twelveHour && starts(l10n.timePm)) {
      _setPeriod(true);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final l10n = AppLocalizations.of(context)!;
    // The app's Time format, Numerals and day-period words.
    final huda = context.hudaFormat;
    final format = _format(context);
    final twelve = _twelveHour;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    final digits = huda.style(
      theme.textTheme.displaySmall!.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        height: 1.1,
      ),
    );
    final words = theme.textTheme.titleLarge!;
    final extent = math.max(48.0, scaler.scale(digits.fontSize!) * 1.5);

    String hourLabel(int item) {
      final hour = item % 24;
      if (!twelve) return huda.twoDigits(hour);
      return huda.number(hour % 12 == 0 ? 12 : hour % 12);
    }

    String minuteLabel(int item) => huda.twoDigits(item % 60);
    String periodLabel(int item) => item == 0 ? l10n.timeAm : l10n.timePm;

    double widest(Iterable<String> labels, TextStyle style) {
      var width = 0.0;
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        width = math.max(width, painter.width);
        painter.dispose();
      }
      return width;
    }

    final pad = tokens.space.md;
    final hourWidth = widest(List.generate(24, hourLabel), digits) + pad * 2;
    final minuteWidth = widest(['00', minuteLabel(48)], digits) + pad * 2;
    final periodWidth = twelve
        ? widest([periodLabel(0), periodLabel(1)], words) + pad * 2
        : 0.0;
    final separator = switch (format) {
      TimeOfDayFormat.HH_dot_mm => '.',
      TimeOfDayFormat.frenchCanadian => 'h',
      _ => ':',
    };

    Widget wheel(
      _Part part, {
      required double width,
      required String Function(int) label,
      required TextStyle style,
      required ValueChanged<int> onChanged,
      required String semanticsLabel,
      int? count,
    }) {
      final controller = _controller(part);
      final current = switch (part) {
        _Part.hour => _hour,
        _Part.minute => _minute,
        _Part.period => _hour >= 12 ? 1 : 0,
      };
      return _Wheel(
        key: ValueKey('huda-time-picker-${part.name}'),
        controller: controller,
        focusNode: _focus[part]!,
        autofocus: widget.autofocus && part == _Part.hour,
        width: width,
        extent: extent,
        visible: widget.visibleItems,
        count: count,
        label: label,
        style: style,
        scaler: scaler,
        highlighted: _highlighted == part,
        onHighlight: (on) => setState(
          () => _highlighted = on
              ? part
              : (_highlighted == part ? null : _highlighted),
        ),
        onSelected: onChanged,
        onKey: (event) => _onKey(part, event),
        onStep: (delta) => _stepBy(part, delta),
        onTapItem: (item) => _moveTo(controller, item),
        semanticsLabel: semanticsLabel,
        semanticsValue: label(current),
        increasedValue: part == _Part.period
            ? (current == 0 ? label(1) : null)
            : label(current + 1),
        decreasedValue: part == _Part.period
            ? (current == 1 ? label(0) : null)
            : label(current - 1),
      );
    }

    final hourMinute = Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.ltr,
      children: [
        wheel(
          _Part.hour,
          width: hourWidth,
          label: hourLabel,
          style: digits,
          onChanged: _onHour,
          semanticsLabel: localizations.timePickerHourLabel,
        ),
        ExcludeSemantics(
          child: Text(
            separator,
            textScaler: scaler,
            style: digits.copyWith(color: tokens.onChrome),
          ),
        ),
        wheel(
          _Part.minute,
          width: minuteWidth,
          label: minuteLabel,
          style: digits,
          onChanged: _onMinute,
          semanticsLabel: localizations.timePickerMinuteLabel,
        ),
      ],
    );
    final period = twelve
        ? wheel(
            _Part.period,
            width: periodWidth,
            label: periodLabel,
            style: words,
            onChanged: _onPeriod,
            semanticsLabel:
                '${l10n.timeAm} / ${l10n.timePm}',
            count: 2,
          )
        : null;
    final periodFirst = huda.clock.periodFirst;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (period != null && periodFirst) period,
        hourMinute,
        if (period != null && !periodFirst) period,
      ],
    );

    final band = DecoratedBox(
      decoration: ShapeDecoration(
        color: tokens.lit,
        shape: HudaLanternBorder(
          radius: tokens.radius.md,
          engraving: tokens.onChrome.withValues(alpha: 0.24),
        ),
      ),
    );

    final picker = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Center(
            child: SizedBox(
              height: extent,
              width: double.infinity,
              child: band,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.space.xs),
          child: row,
        ),
      ],
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Center(
        child: FittedBox(fit: BoxFit.scaleDown, child: picker),
      ),
    );
  }
}

/// One wheel. Touch, trackpad and mouse all drag it (a mouse drag lands on
/// the nearest item; a flick spins on). With a mouse, hovering shows step
/// arrows that repeat while held. Only the primary button acts.
class _Wheel extends StatefulWidget {
  const _Wheel({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.autofocus,
    required this.width,
    required this.extent,
    required this.visible,
    required this.count,
    required this.label,
    required this.style,
    required this.scaler,
    required this.highlighted,
    required this.onHighlight,
    required this.onSelected,
    required this.onKey,
    required this.onStep,
    required this.onTapItem,
    required this.semanticsLabel,
    required this.semanticsValue,
    required this.increasedValue,
    required this.decreasedValue,
  });

  final FixedExtentScrollController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final double width;
  final double extent;
  final int visible;

  final int? count;
  final String Function(int item) label;
  final TextStyle style;
  final TextScaler scaler;
  final bool highlighted;
  final ValueChanged<bool> onHighlight;
  final ValueChanged<int> onSelected;
  final KeyEventResult Function(KeyEvent event) onKey;
  final ValueChanged<int> onStep;
  final ValueChanged<int> onTapItem;
  final String semanticsLabel;
  final String semanticsValue;
  final String? increasedValue;
  final String? decreasedValue;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  bool _hovered = false;
  bool _grabbed = false;

  bool _onScroll(ScrollNotification notification) {
    final grabbed = switch (notification) {
      ScrollStartNotification(:final dragDetails?) =>
        dragDetails.kind == PointerDeviceKind.mouse,
      ScrollEndNotification() => false,
      _ => _grabbed,
    };
    if (grabbed != _grabbed) setState(() => _grabbed = grabbed);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final height = widget.extent * widget.visible;
    final count = widget.count;

    Widget? item(BuildContext context, int index) {
      if (count != null && (index < 0 || index >= count)) return null;
      return _WheelItem(
        controller: widget.controller,
        index: index,
        extent: widget.extent,
        text: widget.label(index),
        style: widget.style,
        scaler: widget.scaler,
        inside: tokens.onChrome,
        outside: scheme.onSurfaceVariant,
        onTap: () => widget.onTapItem(index),
        onStep: widget.onStep,
      );
    }

    final list = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: PointerDeviceKind.values.toSet(),
        scrollbars: false,
      ),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListWheelScrollView.useDelegate(
          controller: widget.controller,
          itemExtent: widget.extent,
          physics: const FixedExtentScrollPhysics(),
          diameterRatio: 1.8,
          perspective: 0.002,
          onSelectedItemChanged: widget.onSelected,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: count,
            builder: item,
          ),
        ),
      ),
    );

    final ring = IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.highlighted ? 1 : 0,
        duration: tokens.motion.of(context, tokens.motion.short),
        child: Center(
          child: Container(
            height: widget.extent - 8,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tokens.radius.sm),
              border: Border.all(
                color: tokens.onChrome.withValues(alpha: 0.7),
                width: tokens.stroke.fine,
              ),
            ),
          ),
        ),
      ),
    );

    Widget arrow(int delta) => Align(
      alignment: delta < 0 ? Alignment.topCenter : Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: IgnorePointer(
          ignoring: !_hovered,
          child: AnimatedOpacity(
            opacity: _hovered ? 1 : 0,
            duration: tokens.motion.of(context, tokens.motion.short),
            child: _StepArrow(
              up: delta < 0,
              onStep: () => widget.onStep(delta),
            ),
          ),
        ),
      ),
    );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => widget.onKey(event),
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: widget.onHighlight,
        onShowHoverHighlight: (on) {
          if (on != _hovered) setState(() => _hovered = on);
        },
        mouseCursor: _grabbed
            ? SystemMouseCursors.grabbing
            : SystemMouseCursors.grab,
        child: Semantics(
          label: widget.semanticsLabel,
          value: widget.semanticsValue,
          increasedValue: widget.increasedValue,
          decreasedValue: widget.decreasedValue,
          onIncrease: widget.increasedValue == null
              ? null
              : () => widget.onStep(1),
          onDecrease: widget.decreasedValue == null
              ? null
              : () => widget.onStep(-1),
          child: ExcludeSemantics(
            child: SizedBox(
              width: widget.width,
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ShaderMask(
                      shaderCallback: (rect) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00000000),
                          Color(0xFF000000),
                          Color(0xFF000000),
                          Color(0x00000000),
                        ],
                        stops: [0, 0.28, 0.72, 1],
                      ).createShader(rect),
                      blendMode: BlendMode.dstIn,
                      child: Stack(children: [list, ring]),
                    ),
                  ),
                  if (widget.visible > 3) ...[arrow(-1), arrow(1)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A mouse step arrow on a hovered wheel: one step on press, then
/// repeating, quicker and quicker, while held.
class _StepArrow extends StatefulWidget {
  const _StepArrow({required this.up, required this.onStep});

  final bool up;
  final VoidCallback onStep;

  @override
  State<_StepArrow> createState() => _StepArrowState();
}

class _StepArrowState extends State<_StepArrow> {
  Timer? _repeat;

  void _press() {
    widget.onStep();
    var wait = 380;
    void again() {
      _repeat = Timer(Duration(milliseconds: wait), () {
        widget.onStep();
        wait = math.max(70, (wait * 0.8).round());
        again();
      });
    }

    again();
  }

  void _release() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (event) {
        if (event.buttons == kPrimaryButton) _press();
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onExit: (_) => _release(),
        child: Container(
          width: 34,
          height: 26,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            widget.up
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _WheelItem extends StatefulWidget {
  const _WheelItem({
    required this.controller,
    required this.index,
    required this.extent,
    required this.text,
    required this.style,
    required this.scaler,
    required this.inside,
    required this.outside,
    required this.onTap,
    required this.onStep,
  });

  final FixedExtentScrollController controller;
  final int index;
  final double extent;
  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final Color inside;
  final Color outside;
  final VoidCallback onTap;
  final ValueChanged<int> onStep;

  @override
  State<_WheelItem> createState() => _WheelItemState();
}

class _WheelItemState extends State<_WheelItem> {
  double _scrolled = 0;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      final dy = (event as PointerScrollEvent).scrollDelta.dy;
      if (dy == 0) return;
      if (_scrolled.sign != dy.sign) _scrolled = 0;
      _scrolled += dy;
      if (_scrolled.abs() >= 20) {
        widget.onStep(_scrolled > 0 ? 1 : -1);
        _scrolled = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            final controller = widget.controller;
            final offset = controller.hasClients
                ? controller.offset
                : controller.initialItem * widget.extent;
            final distance = (widget.index - offset / widget.extent).abs();
            final warmth = ((distance - 0.3) / 0.4).clamp(0.0, 1.0);
            final fade = (1 - (distance - 0.5).clamp(0.0, 2.0) * 0.4);
            final color = Color.lerp(
              widget.inside,
              widget.outside,
              warmth,
            )!.withValues(alpha: fade.clamp(0.2, 1.0));
            return Center(
              child: Text(
                widget.text,
                maxLines: 1,
                textScaler: widget.scaler,
                style: widget.style.copyWith(color: color),
              ),
            );
          },
        ),
      ),
    );
  }
}

// The day: an even one, sunrise at 6:00 and sunset at 18:00.
const _sunrise = 360.0;
const _sunset = 1080.0;

/// The sun's height at [minute]: 1 at noon, 0 at sunrise and sunset, -1 at
/// midnight.
double _sunHeight(double minute) {
  final m = minute % 1440;
  if (m >= _sunrise && m <= _sunset) {
    return math.sin(math.pi * (m - _sunrise) / (_sunset - _sunrise));
  }
  final night = (m - _sunset) % 1440;
  return -math.sin(math.pi * night / (1440 - (_sunset - _sunrise)));
}

/// How much of each light [minute] has, adding up to 1: day, dawn or dusk
/// (within about an hour and a half of the sun on the horizon), and night.
({double day, double dusk, double night}) _phase(double minute) {
  final m = minute % 1440;
  final height = _sunHeight(m);
  final edge = math.min(
    math.min((m - _sunrise).abs(), (m - _sunset).abs()),
    (m - _sunrise - 1440).abs(),
  );
  final dusk = (1 - edge / 85).clamp(0.0, 1.0);
  final day = (height * 1.5).clamp(0.0, 1.0) * (1 - dusk);
  final night = (-height * 1.8).clamp(0.0, 1.0) * (1 - dusk * 0.6);
  final sum = math.max(day + dusk + night, 1e-6);
  return (day: day / sum, dusk: dusk / sum, night: night / sum);
}

/// The day as the sun walks it, above the horizon from 6:00 to 18:00. With
/// [onChanged] it is a control: drag the sun for big jumps (5-minute
/// steps), or tap the path to go there. Under a [showHudaTimePicker] sky it
/// takes the sky's light and glides with it.
class HudaDayPath extends StatefulWidget {
  const HudaDayPath({
    super.key,
    required this.time,
    this.height = 56,
    this.onChanged,
  });

  final TimeOfDay time;
  final double height;
  final ValueChanged<TimeOfDay>? onChanged;

  @override
  State<HudaDayPath> createState() => _HudaDayPathState();
}

class _HudaDayPathState extends State<HudaDayPath> {
  bool _dragging = false;

  static int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  void _pick(_DayGeometry day, double dx) {
    final minute = math.min((day.minuteAt(dx) / 5).round() * 5, 1435);
    final now = _minutes(widget.time);
    if (minute == now) return;
    if (minute ~/ 60 != now ~/ 60) HudaHaptics.selection(context);
    widget.onChanged!(TimeOfDay(hour: minute ~/ 60, minute: minute % 60));
  }

  void _drag(bool on) {
    setState(() => _dragging = on);
    _SkyScope.of(context, listen: false)?.dragging = on;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final sky = _SkyScope.of(context);
    final colors = (
      path: tokens.ornament,
      quiet: tokens.ornamentQuiet,
      horizon: scheme.outlineVariant,
      sun: scheme.tertiary,
      moon: scheme.onSurfaceVariant,
      stroke: tokens.stroke.fine,
    );
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final day = _DayGeometry(
            Size(constraints.maxWidth, widget.height),
            rtl: Directionality.of(context) == TextDirection.rtl,
          );
          final size = Size.fromHeight(widget.height);
          Widget path = RepaintBoundary(
            child: sky != null
                ? CustomPaint(
                    key: sky.pathKey,
                    size: size,
                    painter: _DayPathPainter(
                      day: day,
                      colors: colors,
                      sky: sky,
                    ),
                  )
                : TweenAnimationBuilder<double>(
                    tween: Tween(end: _minutes(widget.time).toDouble()),
                    duration: _dragging
                        ? Duration.zero
                        : tokens.motion.of(context, tokens.motion.medium),
                    curve: tokens.motion.standard,
                    builder: (context, minutes, _) => CustomPaint(
                      size: size,
                      painter: _DayPathPainter(
                        day: day,
                        colors: colors,
                        at: minutes,
                      ),
                    ),
                  ),
          );
          if (widget.onChanged == null) return path;
          return MouseRegion(
            cursor: _dragging
                ? SystemMouseCursors.grabbing
                : SystemMouseCursors.grab,
            child: GestureDetector(
              key: const ValueKey('huda-time-picker-day'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _pick(day, details.localPosition.dx),
              onHorizontalDragStart: (details) {
                _drag(true);
                _pick(day, details.localPosition.dx);
              },
              onHorizontalDragUpdate: (details) =>
                  _pick(day, details.localPosition.dx),
              onHorizontalDragEnd: (_) => _drag(false),
              onHorizontalDragCancel: () => _drag(false),
              child: path,
            ),
          );
        },
      ),
    );
  }
}

class _DayGeometry {
  const _DayGeometry(this.size, {required this.rtl});

  final Size size;
  final bool rtl;

  double get mark => math.max(5.0, size.height * 0.11);
  double get _left => mark * 2;
  double get _width => size.width - _left * 2;
  double get mid => size.height * 0.6;
  double get _rise => mid - mark * 1.6;
  double get _fall => (size.height - mid) - mark * 1.2;

  double x(double minute) =>
      _left + (rtl ? 1 - minute / 1440 : minute / 1440) * _width;

  double y(double minute) {
    final s = _sunHeight(minute);
    return mid - s * (s > 0 ? _rise : _fall);
  }

  Offset at(double minute) => Offset(x(minute), y(minute));

  double minuteAt(double dx) {
    final f = ((dx - _left) / _width).clamp(0.0, 1.0);
    return (rtl ? 1 - f : f) * 1440;
  }

  @override
  bool operator ==(Object other) =>
      other is _DayGeometry && other.size == size && other.rtl == rtl;

  @override
  int get hashCode => Object.hash(size, rtl);
}

typedef _PathColors = ({
  Color path,
  Color quiet,
  Color horizon,
  Color sun,
  Color moon,
  double stroke,
});

class _DayPathPainter extends CustomPainter {
  _DayPathPainter({
    required this.day,
    required this.colors,
    this.at = 0,
    this.sky,
  }) : super(repaint: sky);

  final _DayGeometry day;
  final _PathColors colors;

  /// The time drawn, without a [sky]; under one, the sky's gliding time.
  final double at;
  final _SkyClock? sky;

  @override
  void paint(Canvas canvas, Size size) {
    final sky = this.sky;
    final at = (sky?.shown ?? this.at) % 1440;
    final mark = day.mark;
    var (path, quiet, horizon, sun, moon) = (
      colors.path,
      colors.quiet,
      colors.horizon,
      colors.sun,
      colors.moon,
    );
    var breathe = 1.0, turn = 0.0;
    if (sky != null) {
      // Over a dark sky the line work turns to the gilt and the light ink.
      final p = sky.palette, ink = sky.ink;
      path = Color.lerp(path, p.gilt, ink)!;
      quiet = Color.lerp(quiet, p.onChrome.withValues(alpha: 0.32), ink)!;
      // The sheet's outline reads as a white streak across a lit sky.
      horizon = Color.lerp(
        colors.path.withValues(alpha: 0.3),
        p.onChrome.withValues(alpha: 0.26),
        ink,
      )!;
      sun = Color.lerp(p.light ? sun : p.sun, p.dusk, _phase(at).dusk)!;
      moon = Color.lerp(moon, p.onChrome, p.light ? ink : 1)!;
      breathe = 1 + sky.amp * 0.07 * math.sin(sky.t * 1.25);
      turn = sky.amp * sky.t * 0.1;
    }

    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawLine(
      Offset(0, day.mid),
      Offset(size.width, day.mid),
      Paint()
        ..color = horizon
        ..strokeWidth = 1,
    );

    Path curve(double from, double to) {
      final curve = Path()..moveTo(day.x(from), day.y(from));
      final steps = math.max(2, ((to - from) / 8).ceil());
      for (var i = 1; i <= steps; i++) {
        final t = from + (to - from) * i / steps;
        curve.lineTo(day.x(t), day.y(t));
      }
      return curve;
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = colors.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(curve(0, _sunrise), line..color = quiet);
    canvas.drawPath(curve(_sunset, 1440), line..color = quiet);
    canvas.drawPath(curve(_sunrise, _sunset), line..color = path);

    final centre = day.at(at);
    canvas.drawCircle(centre, mark * 1.9, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
    if (_sunHeight(at) >= 0) {
      canvas.drawCircle(
        centre,
        mark * 2.1 * breathe,
        Paint()..color = sun.withValues(alpha: 0.16),
      );
      final rays = Paint()
        ..color = sun
        ..strokeWidth = colors.stroke
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + turn;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(
          centre + d * mark * 1.35,
          centre + d * mark * 1.75,
          rays,
        );
      }
      canvas.drawCircle(centre, mark, Paint()..color = sun);
    } else {
      final shift = Offset((day.rtl ? -1 : 1) * mark * 0.55, -mark * 0.25);
      final crescent = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: centre, radius: mark)),
        Path()..addOval(
          Rect.fromCircle(center: centre + shift, radius: mark * 0.85),
        ),
      );
      canvas.drawPath(crescent, Paint()..color = moon);
    }
  }

  @override
  bool shouldRepaint(_DayPathPainter old) =>
      old.day != day || old.colors != colors || old.at != at || old.sky != sky;
}

// ---------------------------------------------------------------- the sky

/// The colours the sky is made of, all from the theme: the sunlight by day,
/// turned warmer at dawn and dusk, the chrome at night.
@immutable
class _SkyPalette {
  const _SkyPalette({
    required this.surface,
    required this.gilt,
    required this.sun,
    required this.dusk,
    required this.chrome,
    required this.chromeEnd,
    required this.onChrome,
    required this.light,
    required this.black,
  });

  factory _SkyPalette.of(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final sun = HSLColor.fromColor(tokens.sunlight);
    return _SkyPalette(
      surface: theme.colorScheme.surfaceContainerLow,
      gilt: tokens.gilt,
      sun: tokens.sunlight,
      dusk: sun
          // Orange, whatever metal the sun is: copper would turn red.
          .withHue((sun.hue - 22).clamp(18, 40).toDouble())
          .withSaturation((sun.saturation * 1.15).clamp(0.0, 1.0))
          .withLightness(sun.lightness * 0.9)
          .toColor(),
      chrome: tokens.pureBlack ? theme.colorScheme.surface : tokens.chrome,
      chromeEnd: tokens.chromeEnd,
      onChrome: tokens.onChrome,
      light: theme.brightness == Brightness.light,
      black: tokens.pureBlack,
    );
  }

  final Color surface;
  final Color gilt;
  final Color sun;
  final Color dusk;
  final Color chrome;
  final Color chromeEnd;
  final Color onChrome;
  final bool light;
  final bool black;

  @override
  bool operator ==(Object other) =>
      other is _SkyPalette &&
      other.surface == surface &&
      other.gilt == gilt &&
      other.chrome == chrome &&
      other.chromeEnd == chromeEnd &&
      other.onChrome == onChrome &&
      other.light == light &&
      other.black == black;

  @override
  int get hashCode =>
      Object.hash(surface, gilt, chrome, chromeEnd, onChrome, light, black);
}

/// The sky at one time: its colour at the top and at the horizon.
class _SkyLook {
  factory _SkyLook(double minute, _SkyPalette p) {
    final phase = _phase(minute);
    final light = p.light;
    Color blend(Color day, Color dusk, Color night) =>
        _Oklab.blend(day, phase.day, dusk, phase.dusk, night, phase.night);
    // At night in light themes the horizon is a pale mist of the chrome,
    // so the sky fades into the sheet without a dark band across it.
    final nightHorizon = p.black
        ? _Oklab.mix(p.chrome, p.chromeEnd, 0.55)
        : light
        ? _Oklab.mix(p.chromeEnd, p.surface, 0.55)
        : p.chromeEnd;
    return _SkyLook._(
      phase: phase,
      top: blend(
        _Oklab.mix(p.surface, p.sun, light ? 0.34 : 0.18),
        _Oklab.mix(p.chrome, p.surface, light ? 0.4 : 0.15),
        p.chrome,
      ),
      horizon: blend(
        _Oklab.mix(p.surface, p.sun, light ? 0.14 : 0.08),
        _Oklab.mix(p.surface, p.dusk, light ? 0.6 : 0.42),
        nightHorizon,
      ),
    );
  }

  const _SkyLook._({
    required this.phase,
    required this.top,
    required this.horizon,
  });

  final ({double day, double dusk, double night}) phase;
  final Color top;
  final Color horizon;
}

/// Colour mixing in OKLab, so a deep teal fading into a pale sheet stays
/// teal on the way instead of passing through grey.
abstract final class _Oklab {
  static List<double> _lab(Color c) {
    double linear(double v) => v <= 0.04045
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    final r = linear(c.r), g = linear(c.g), b = linear(c.b);
    double cbrt(double v) => math.pow(v, 1 / 3).toDouble();
    final l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return [
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    ];
  }

  static Color _color(List<double> lab) {
    double cube(double v) => v * v * v;
    final l = cube(lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2]);
    final m = cube(lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2]);
    final s = cube(lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2]);
    double gamma(double v) {
      v = v.clamp(0.0, 1.0);
      return v <= 0.0031308
          ? v * 12.92
          : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;
    }

    return Color.from(
      alpha: 1,
      red: gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
      green: gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
      blue: gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
    );
  }

  static Color mix(Color a, Color b, double t) {
    final x = _lab(a), y = _lab(b);
    return _color([for (var i = 0; i < 3; i++) x[i] + (y[i] - x[i]) * t]);
  }

  static Color blend(
    Color a,
    double wa,
    Color b,
    double wb,
    Color c,
    double wc,
  ) {
    final x = _lab(a), y = _lab(b), z = _lab(c);
    return _color([
      for (var i = 0; i < 3; i++) x[i] * wa + y[i] * wb + z[i] * wc,
    ]);
  }
}

final _stars = List.generate(
  18,
  (i) => (
    x: ((i * 0.618034) % 1) * 0.9 + 0.05,
    y: ((i * 0.7548) % 1) * 0.8 + 0.06,
    radius: i % 5 == 0 ? 1.5 : 1.0,
    phase: i * 1.7,
    speed: 0.7 + (i % 4) * 0.35,
  ),
);

/// The sky while the picker is open: the time it shows, gliding to the
/// chosen one the short way round; its ambient clock, for the twinkle and
/// the breathing; and whether its top is dark enough for light ink.
class _SkyClock extends ChangeNotifier {
  _SkyClock(this._target) : shown = _target.toDouble();

  final pathKey = GlobalKey();
  final skyKey = GlobalKey();

  late _SkyPalette palette;
  bool rtl = false;

  /// Reduce motion: no ambient movement, and changes are instant.
  bool calm = false;
  bool dragging = false;

  int _target;
  double shown;
  double t = 0;

  /// How far the line work has turned to the light ink, 0 to 1.
  double ink = 0;
  bool inked = false;

  double get amp => calm ? 0 : 1;

  void show(TimeOfDay time) {
    _target = time.hour * 60 + time.minute;
    if (calm) settle();
  }

  void settle() {
    shown = _target.toDouble();
    _judge();
    ink = inked ? 1 : 0;
    notifyListeners();
  }

  void advance(double dt) {
    t += dt;
    var d = (_target - shown) % 1440;
    if (d > 720) d -= 1440;
    final tau = dragging ? 0.05 : 0.16;
    shown = d.abs() < 0.02
        ? _target.toDouble()
        : (shown + d * (1 - math.exp(-dt / tau))) % 1440;
    _judge();
    ink += ((inked ? 1 : 0) - ink) * (1 - math.exp(-dt / 0.12));
    notifyListeners();
  }

  // A little hysteresis, so the ink never flickers at the edge.
  void _judge() {
    final top = _SkyLook(shown, palette).top.computeLuminance();
    if (inked ? top > 0.2 : top < 0.18) inked = !inked;
  }
}

class _SkyScope extends InheritedWidget {
  const _SkyScope({required this.clock, required super.child});

  final _SkyClock clock;

  static _SkyClock? of(BuildContext context, {bool listen = true}) => listen
      ? context.dependOnInheritedWidgetOfExactType<_SkyScope>()?.clock
      : context.getInheritedWidgetOfExactType<_SkyScope>()?.clock;

  @override
  bool updateShouldNotify(_SkyScope oldWidget) => oldWidget.clock != clock;
}

/// The sheet takes the light of the time being chosen: pale gold by day,
/// amber at dawn and dusk, the deep chrome with stars at night. The sky
/// runs down to the day path's horizon, then fades through the whole sheet.
/// It is alive while open (the stars twinkle, the sun's glow breathes, the
/// light drifts), and still with reduce motion.
class _HudaSky extends StatefulWidget {
  const _HudaSky({required this.initialTime, required this.child});

  final TimeOfDay initialTime;
  final Widget child;

  @override
  State<_HudaSky> createState() => _HudaSkyState();
}

class _HudaSkyState extends State<_HudaSky>
    with SingleTickerProviderStateMixin {
  late final _clock = _SkyClock(
    widget.initialTime.hour * 60 + widget.initialTime.minute,
  )..addListener(_inkChanged);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _ready = false;
  bool _inked = false;

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _clock.advance(dt);
  }

  void _inkChanged() {
    if (_clock.inked != _inked) setState(() => _inked = _clock.inked);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock
      ..palette = _SkyPalette.of(context)
      ..rtl = Directionality.of(context) == TextDirection.rtl
      ..calm = MediaQuery.disableAnimationsOf(context);
    if (!_ready || _clock.calm) {
      _ready = true;
      _clock.settle();
      _inked = _clock.inked;
    }
    if (_clock.calm) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SkyScope(
      clock: _clock,
      child: HudaSheetInk(
        color: _inked ? context.tokens.onChrome : null,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: _clock.skyKey,
                  painter: _SkyPainter(_clock),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.sky) : super(repaint: sky);

  final _SkyClock sky;

  /// The day path's box in this painter's space, so the horizon and the
  /// sun line up with it.
  Rect? _path() {
    final own = sky.skyKey.currentContext?.findRenderObject();
    final path = sky.pathKey.currentContext?.findRenderObject();
    if (own is! RenderBox || path is! RenderBox) return null;
    if (!own.attached || !path.attached || !path.hasSize) return null;
    return own.globalToLocal(path.localToGlobal(Offset.zero)) & path.size;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final p = sky.palette;
    final minute = sky.shown % 1440;
    final look = _SkyLook(minute, p);
    final phase = look.phase;
    final box =
        _path() ??
        Rect.fromLTWH(0, size.height * 0.1, size.width, size.height * 0.14);
    final sun = box.topLeft + _DayGeometry(box.size, rtl: sky.rtl).at(minute);
    final horizon = box.bottom.clamp(1.0, size.height - 1);
    final h = size.height;

    // The sky down to the horizon, then easing into the sheet over a long
    // way; a whisper of its light stays to the bottom.
    final hz = horizon / h;
    final span = p.light ? 0.46 : 0.42;
    final rest = p.light ? 0.04 : 0.07;
    final colors = [look.top, _Oklab.mix(look.top, look.horizon, 0.5)];
    final stops = [0.0, hz * 0.55];
    for (var i = 0; i <= 8; i++) {
      final k = i / 8;
      final stop = hz + span * k;
      if (stop >= 1) break;
      final eased = k * k * (3 - 2 * k);
      colors.add(_Oklab.mix(look.horizon, p.surface, eased * (1 - rest)));
      stops.add(stop);
    }
    colors.add(_Oklab.mix(look.horizon, p.surface, 1 - rest));
    stops.add(1);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(rect),
    );

    final up = _sunHeight(minute);
    final glow = Color.lerp(p.sun, p.dusk, phase.dusk)!;
    final breathe = 1 + sky.amp * 0.07 * math.sin(sky.t * 1.25);
    void radial(Offset centre, double radius, Color color, double alpha) {
      if (alpha <= 0.002 || radius <= 0) return;
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }

    // The light falling across the whole sheet from where the sun is, as a
    // wide ellipse drifting a little.
    final drift = sky.amp * size.width * 0.025 * math.sin(sky.t * 0.23);
    final rx = size.width * 1.2;
    canvas
      ..save()
      ..translate(sun.dx + drift, sun.dy)
      ..scale(1, h * 0.95 / rx);
    radial(
      Offset.zero,
      rx,
      up > 0 ? glow : p.chromeEnd,
      up > 0
          ? (p.light ? 0.13 : 0.1) * (phase.day + phase.dusk * 1.4)
          : (p.light ? 0.06 : 0.16) * phase.night,
    );
    canvas.restore();

    // The sun's halo, breathing; at night a faint one round the moon.
    if (up > -0.1) {
      radial(
        sun,
        110 * breathe,
        glow,
        ((up + 0.1) / 0.25).clamp(0.0, 1.0) *
            (p.light ? 0.5 : 0.42) *
            (1 + phase.dusk * 0.3),
      );
    } else {
      radial(sun, 60 * breathe, p.onChrome, 0.14 * sky.ink);
    }

    // Stars, at night, twinkling.
    final stars = ((phase.night - 0.3) * 1.7).clamp(0.0, 1.0);
    if (stars > 0) {
      final paint = Paint();
      for (final star in _stars) {
        final twinkle = sky.calm
            ? 0.8
            : 0.5 + 0.5 * math.sin(sky.t * star.speed + star.phase);
        paint.color = p.onChrome.withValues(alpha: stars * twinkle);
        canvas.drawCircle(
          Offset(star.x * size.width, star.y * horizon * 0.82),
          star.radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.sky != sky;
}

String hudaTimeUntil(BuildContext context, int minutes) {
  final l10n = AppLocalizations.of(context)!;
  final format = context.hudaFormat;
  String n(int value) => format.number(value);
  if (minutes < 60) return l10n.remindersInMinutes(n(minutes));
  if (minutes % 60 == 0) return l10n.remindersInHours(n(minutes ~/ 60));
  return l10n.remindersInHoursMinutes(n(minutes ~/ 60), n(minutes % 60));
}

String hudaNextTimeLabel(BuildContext context, TimeOfDay time, DateTime now) {
  final l10n = AppLocalizations.of(context)!;
  var next = DateTime(now.year, now.month, now.day, time.hour, time.minute);
  final today = next.isAfter(now);
  if (!today) {
    next = DateTime(now.year, now.month, now.day + 1, time.hour, time.minute);
  }
  final format = context.hudaFormat;
  final spoken = format.timeOfDay(time);
  final when = today
      ? l10n.remindersNextToday(spoken)
      : l10n.remindersNextTomorrow(spoken);
  final left = (next.difference(now).inSeconds + 59) ~/ 60;
  return '$when\u00A0${format.separator.trimLeft()}${hudaTimeUntil(context, left)}';
}

class HudaNextTime extends StatefulWidget {
  const HudaNextTime({
    super.key,
    required this.time,
    this.clock = DateTime.now,
    this.textAlign,
  });

  final TimeOfDay time;
  final DateTime Function() clock;
  final TextAlign? textAlign;

  @override
  State<HudaNextTime> createState() => _HudaNextTimeState();
}

class _HudaNextTimeState extends State<HudaNextTime> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final now = widget.clock();
    final time = widget.time;
    var next = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    final today = next.isAfter(now);
    if (!today) {
      next = DateTime(now.year, now.month, now.day + 1, time.hour, time.minute);
    }
    final format = context.hudaFormat;
    final spoken = format.timeOfDay(time);
    final when = today
        ? l10n.remindersNextToday(spoken)
        : l10n.remindersNextTomorrow(spoken);
    final style = format.style(
      theme.textTheme.bodyMedium!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    // "Today at 05:10 · 3h 2m", the countdown rolling as the wheel turns.
    return Semantics(
      label: hudaNextTimeLabel(context, time, now),
      excludeSemantics: true,
      child: Text.rich(
        key: const ValueKey('huda-time-picker-next'),
        TextSpan(
          children: [
            TextSpan(
              text: '$when${format.separator}',
            ),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: HudaCountdown(
                target: next,
                clock: widget.clock,
                style: style.copyWith(color: theme.colorScheme.onSurface),
                unitColor: style.color,
                unitScale: 0.82,
                smallUnitScale: 0.76,
                spring: HudaSpring.focus,
                // At the moment itself the next one is tomorrow.
                onArrived: () => setState(() {}),
              ),
            ),
          ],
        ),
        textAlign: widget.textAlign,
        style: style,
      ),
    );
  }
}
