import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class HudaFirstScreen extends StatefulWidget {
  const HudaFirstScreen({
    super.key,
    required this.logo,
    required this.onShown,
    required this.child,
  });

  final Widget logo;
  final VoidCallback onShown;
  final Widget child;

  static final _tools = ValueNotifier<int?>(null);
  static Completer<void>? _covered;

  static void whenShown(VoidCallback then) {
    final covered = _covered;
    if (covered == null) return then();
    covered.future.then((_) => then());
  }

  static const _startScreenFades = Duration(milliseconds: 270);

  static void whenSeen(VoidCallback then) {
    final covered = _covered;
    if (covered == null || defaultTargetPlatform != TargetPlatform.android) {
      return whenShown(then);
    }
    covered.future.then((_) => Timer(_startScreenFades, then));
  }

  @override
  State<HudaFirstScreen> createState() => _HudaFirstScreenState();
}

class _HudaFirstScreenState extends State<HudaFirstScreen> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    HudaFirstScreen._covered = Completer();
    HudaFirstScreen._tools.value = 0;
    _build();
  }

  Future<void> _build() async {
    final frames = WidgetsBinding.instance;
    await frames.endOfFrame;
    for (final tools in [7, null]) {
      if (!mounted) return;
      HudaFirstScreen._tools.value = tools;
      await frames.endOfFrame;
    }
    if (!mounted) return;
    setState(() => _shown = true);
    _end();
    await frames.endOfFrame;
    if (mounted) widget.onShown();
  }

  void _end() {
    HudaFirstScreen._tools.value = null;
    HudaFirstScreen._covered?.complete();
    HudaFirstScreen._covered = null;
  }

  @override
  void dispose() {
    if (!_shown) _end();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topLeft,
    fit: StackFit.passthrough,
    children: [widget.child, if (!_shown) widget.logo],
  );
}

class HudaFirstTool extends StatefulWidget {
  const HudaFirstTool({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<HudaFirstTool> createState() => _HudaFirstToolState();
}

class _HudaFirstToolState extends State<HudaFirstTool> {
  bool _waits = false;

  bool get _turn => switch (HudaFirstScreen._tools.value) {
    null => true,
    final tools => widget.index < tools,
  };

  @override
  void initState() {
    super.initState();
    _waits = !_turn;
    if (_waits) HudaFirstScreen._tools.addListener(_look);
  }

  void _look() {
    if (!_turn) return;
    HudaFirstScreen._tools.removeListener(_look);
    setState(() => _waits = false);
  }

  @override
  void dispose() {
    if (_waits) HudaFirstScreen._tools.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _waits ? const SizedBox.shrink() : widget.child;
}
