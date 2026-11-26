import 'package:flutter/widgets.dart';

import 'breadcrumbs.dart';
import 'live_state.dart';

/// What a route is, for crumbs of routes that have no name.
enum RouteKind { page, sheet, dialog, popup }

/// Records navigation as breadcrumbs: route **names only**. The route's
/// arguments are never read anywhere in this file.
///
/// The root observer (`scope == null`) also keeps `LiveState.route` and
/// `routeStack`. Nested navigators pass a [scope] label and only leave crumbs,
/// because their pages are not the app's route.
///
/// A `NavigatorObserver` can belong to one navigator only, so each navigator
/// builds its own instance (once, in its `State`).
class DiagnosticsNavigatorObserver extends NavigatorObserver {
  DiagnosticsNavigatorObserver({this.scope});

  final String? scope;

  /// The root observer's view of the stack: names plus whether each is a page.
  final List<_Entry> _stack = <_Entry>[];

  bool get _isRoot => scope == null;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _crumb('push', route);
    if (_isRoot) {
      _stack.add(_Entry(route, routeLabel(route), routeKind(route)));
      _publish();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _crumb('pop', route);
    if (_isRoot) {
      _removeFromStack(route);
      _publish();
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _crumb('remove', route);
    if (_isRoot) {
      _removeFromStack(route);
      _publish();
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) _crumb('replace', newRoute);
    if (_isRoot) {
      if (oldRoute != null) _removeFromStack(oldRoute);
      if (newRoute != null) {
        _stack.add(_Entry(newRoute, routeLabel(newRoute), routeKind(newRoute)));
      }
      _publish();
    }
  }

  void _crumb(String verb, Route<dynamic> route) {
    final suffix = scope == null ? '' : ' [$scope]';
    final kind = routeKind(route);
    final label = routeLabel(route);
    // Unnamed routes carry their kind so "sheet" and "page" stay apart.
    final named = route.settings.name != null;
    Breadcrumbs.add(
      'nav',
      named ? '$verb $label$suffix' : '$verb $label (${kind.name})$suffix',
    );
  }

  void _removeFromStack(Route<dynamic> route) {
    final index = _stack.lastIndexWhere(
      (entry) => identical(entry.route, route),
    );
    if (index >= 0) _stack.removeAt(index);
  }

  void _publish() {
    String? top;
    for (var i = _stack.length - 1; i >= 0; i--) {
      if (_stack[i].kind == RouteKind.page) {
        top = _stack[i].label;
        break;
      }
    }
    LiveState.setRoute(top, [for (final entry in _stack) entry.label]);
  }

  /// The label for [route]: its (cleaned) name, else its runtime type without
  /// generics. Never reads the route's arguments.
  static String routeLabel(Route<dynamic> route) {
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return cleanRouteName(name);
    return _typeName(route);
  }

  /// A route name without query or fragment (an OS-provided initial route can
  /// carry both), and short.
  static String cleanRouteName(String name) {
    var clean = name;
    final query = clean.indexOf('?');
    if (query >= 0) clean = clean.substring(0, query);
    final fragment = clean.indexOf('#');
    if (fragment >= 0) clean = clean.substring(0, fragment);
    if (clean.length > 80) clean = clean.substring(0, 80);
    return clean.isEmpty ? '/' : clean;
  }

  static String _typeName(Route<dynamic> route) {
    final full = route.runtimeType.toString();
    final generic = full.indexOf('<');
    return generic < 0 ? full : full.substring(0, generic);
  }

  static RouteKind routeKind(Route<dynamic> route) {
    final type = _typeName(route);
    if (type.contains('BottomSheet')) return RouteKind.sheet;
    if (type.contains('Dialog')) return RouteKind.dialog;
    if (route is PopupRoute) return RouteKind.popup;
    if (route is PageRoute) return RouteKind.page;
    return RouteKind.popup;
  }
}

class _Entry {
  _Entry(this.route, this.label, this.kind);
  final Route<dynamic> route;
  final String label;
  final RouteKind kind;
}
