import 'classify.dart';

class Breadcrumb {
  const Breadcrumb(this.at, this.category, this.message);

  final DateTime at;
  final String category;
  final String message;
}

abstract final class Breadcrumbs {
  static const int capacity = 100;
  static const int maxMessageLength = 200;

  static final List<Breadcrumb> _entries = <Breadcrumb>[];

  static void Function(Breadcrumb crumb)? onAdded;

  static void add(String category, String message, {DateTime? at}) {
    try {
      final clean = capText(
        scrubText(message, route: category == 'nav').text,
        maxMessageLength,
      );
      final crumb = Breadcrumb(at ?? DateTime.now(), category, clean);
      _entries.add(crumb);
      if (_entries.length > capacity) {
        _entries.removeRange(0, _entries.length - capacity);
      }
      try {
        onAdded?.call(crumb);
      } catch (_) {}
    } catch (_) {}
  }

  static List<Breadcrumb> snapshot() => List<Breadcrumb>.of(_entries);

  static List<Map<String, Object?>> toJson(DateTime eventTime) => [
    for (final crumb in _entries)
      <String, Object?>{
        't_ms': crumb.at.difference(eventTime).inMilliseconds,
        'cat': crumb.category,
        'msg': crumb.message,
      },
  ];

  static List<Map<String, Object?>> toSessionJson() => [
    for (final crumb in _entries)
      <String, Object?>{
        'at': crumb.at.toUtc().millisecondsSinceEpoch,
        'cat': crumb.category,
        'msg': crumb.message,
      },
  ];

  static List<Breadcrumb> fromSessionJson(Object? json) {
    if (json is! List) return const <Breadcrumb>[];
    final out = <Breadcrumb>[];
    for (final entry in json) {
      if (entry is! Map) continue;
      final at = entry['at'];
      final cat = entry['cat'];
      final msg = entry['msg'];
      if (at is! int || cat is! String || msg is! String) continue;
      out.add(
        Breadcrumb(
          DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
          cat,
          capText(msg, maxMessageLength),
        ),
      );
    }
    return out.length > capacity ? out.sublist(out.length - capacity) : out;
  }

  static void clear() => _entries.clear();
}
