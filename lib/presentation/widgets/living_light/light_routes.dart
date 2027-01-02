import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/core/routes/app_route.dart';

import 'light_item.dart';

/// Tracks which full page is on top, and whether a sheet or dialog covers
/// it. Add [LightRoutes.observer] to the app's navigator observers.
class LightRoutes extends NavigatorObserver {
  static final observer = LightRoutes();

  final ValueNotifier<bool> overlayOnTop = ValueNotifier(false);

  /// The name of the page on top.
  final ValueNotifier<String?> page = ValueNotifier(null);
  final _stack = <Route<dynamic>>[];

  bool get reading => page.value == AppRoute.surahScreen;

  void _update() {
    final top = _stack.isEmpty ? null : _stack.last;
    overlayOnTop.value =
        top != null && top is! PageRoute && top is! GardenRoute;
    for (final route in _stack.reversed) {
      if (route is PageRoute) {
        page.value = route.settings.name;
        return;
      }
    }
    page.value = null;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) {
      _stack[i] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _update();
  }
}

/// Holds the page while the garden is open: Back closes the garden, and
/// keys and screen readers leave the page alone. It shows nothing itself.
class GardenRoute extends PopupRoute<void> {
  // The garden's own buttons take the focus.
  GardenRoute(this.onPop) : super(requestFocus: false);

  final VoidCallback onPop;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> _,
    Animation<double> _,
  ) => const SizedBox.shrink();

  @override
  bool didPop(void result) {
    onPop();
    return super.didPop(result);
  }
}

/// Around a full audio bar or player: while it is on the page in front, the
/// light doesn't say the same thing.
class LightCover extends StatefulWidget {
  const LightCover({
    super.key,
    this.kind = LightKind.recitation,
    this.on = true,
    required this.child,
  });

  final LightKind kind;
  final bool on;
  final Widget child;

  static final ValueNotifier<Map<Object, LightKind>> shown = ValueNotifier(
    const {},
  );

  @override
  State<LightCover> createState() => _LightCoverState();
}

class _LightCoverState extends State<LightCover> {
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  @override
  void didUpdateWidget(LightCover old) {
    super.didUpdateWidget(old);
    _check();
  }

  void _check() {
    final front = ModalRoute.isCurrentOf(context) ?? true;
    final live = TickerMode.valuesOf(context).enabled;
    _set(widget.on && front && live);
  }

  void _set(bool on) {
    if (on == _on) return;
    _on = on;
    void tell() {
      final next = {...LightCover.shown.value}..remove(this);
      if (_on) next[this] = widget.kind;
      LightCover.shown.value = next;
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      tell();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => tell());
    }
  }

  @override
  void dispose() {
    _set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
