import 'package:flutter/foundation.dart';
import 'package:huda/core/cache/cache_helper.dart';

import 'card_shelves.dart';

@immutable
class SentCard {
  const SentCard(this.wording, [this.day]);

  final String wording;

  final DateTime? day;

  String get id => wording.substring(0, 2);
  CardShelf get shelf => CardShelf.of(id);

  String _write() {
    final d = day;
    if (d == null) return wording;
    String two(int v) => '$v'.padLeft(2, '0');
    return '$wording ${d.year}-${two(d.month)}-${two(d.day)}';
  }

  static SentCard? _parse(String line) {
    final [wording, ...rest] = line.split(' ');
    if (wording.length < 2) return null;
    final id = wording.substring(0, 2);
    if (!CardShelf.values.any((s) => s.ids.contains(id))) return null;
    return SentCard(wording, rest.isEmpty ? null : DateTime.tryParse(rest.first));
  }

  @override
  bool operator ==(Object other) =>
      other is SentCard && other.wording == wording && other.day == day;
  @override
  int get hashCode => Object.hash(wording, day);
}

abstract final class SentCards {
  static const key = 'cards_sent';
  static const shownKey = 'cards_sent_shown';

  static const twigs = 540;

  static const _before = 'cards_recent';

  static final ValueNotifier<List<SentCard>> notifier = ValueNotifier(_read());

  static List<SentCard> get all => notifier.value;

  static List<SentCard> _read() {
    try {
      final prefs = CacheHelper.sharedPreferences;
      final lines =
          prefs.getStringList(key) ??
          (prefs.getStringList(_before) ?? const <String>[]).reversed;
      return [for (final line in lines) ?SentCard._parse(line)];
    } catch (_) {
      return const [];
    }
  }

  static int get shown {
    try {
      final prefs = CacheHelper.sharedPreferences;
      final known = prefs.getInt(shownKey);
      if (known == null) return prefs.containsKey(key) ? 0 : all.length;
      return known.clamp(0, all.length);
    } catch (_) {
      return all.length;
    }
  }

  static Future<void> markShown() => _write(() async {
    await CacheHelper.sharedPreferences.setInt(shownKey, all.length);
  });

  static Future<void> add(String wording, {DateTime? on}) async {
    final day = on ?? DateTime.now();
    final before = all;
    final seen = shown;
    var next = [...before, SentCard(wording, DateTime(day.year, day.month, day.day))];
    var gone = 0;
    if (next.length > twigs * 2) {
      next = next.sublist(twigs);
      gone = twigs;
    }
    notifier.value = next;
    await _write(() async {
      final prefs = CacheHelper.sharedPreferences;
      await prefs.setInt(shownKey, (seen - gone).clamp(0, next.length));
      await prefs.setStringList(key, [for (final c in next) c._write()]);
    });
  }

  static Future<void> _write(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {
    }
  }

  @visibleForTesting
  static void reload() => notifier.value = _read();
}
