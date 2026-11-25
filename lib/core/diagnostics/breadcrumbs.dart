import 'classify.dart';

/// One breadcrumb: a short, already-scrubbed line about something that
/// happened shortly before an event (plan section 4.5: at most 100 entries of
/// at most 200 characters).
class Breadcrumb {
  const Breadcrumb(this.at, this.category, this.message);

  final DateTime at;
  final String category;
  final String message;
}

/// In-memory ring buffer. It never touches disk here (consent: principle 6):
/// the session recorder (`session_store.dart`) copies it into the session file,
/// and only when consent allows.
abstract final class Breadcrumbs {
  static const int capacity = 100;
  static const int maxMessageLength = 200;

  static final List<Breadcrumb> _entries = <Breadcrumb>[];

  /// Told after each crumb, so the session recorder knows something changed.
  /// It must be cheap and must not throw (it is wrapped anyway).
  static void Function(Breadcrumb crumb)? onAdded;

  /// Records a crumb. Never throws, never blocks.
  static void add(String category, String message, {DateTime? at}) {
    try {
      // Navigation crumbs are routes: `/home/mushaf` is not a home directory.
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

  /// `[{t_ms, cat, msg}]`, with `t_ms` relative to [eventTime] (negative =
  /// before the event).
  static List<Map<String, Object?>> toJson(DateTime eventTime) => [
    for (final crumb in _entries)
      <String, Object?>{
        't_ms': crumb.at.difference(eventTime).inMilliseconds,
        'cat': crumb.category,
        'msg': crumb.message,
      },
  ];

  /// `[{at, cat, msg}]` with absolute UTC epoch milliseconds, for the session
  /// file. The file outlives the process, so it can't use event-relative time.
  static List<Map<String, Object?>> toSessionJson() => [
    for (final crumb in _entries)
      <String, Object?>{
        'at': crumb.at.toUtc().millisecondsSinceEpoch,
        'cat': crumb.category,
        'msg': crumb.message,
      },
  ];

  /// Parses [toSessionJson] output back (a session file read after a crash).
  /// Malformed entries are skipped; the result is bounded like the buffer.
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
