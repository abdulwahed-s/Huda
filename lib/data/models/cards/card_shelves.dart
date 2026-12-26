import 'package:flutter/foundation.dart';
import 'package:huda/core/cache/cache_helper.dart';

import 'wordings.dart';

/// The gallery's shelves, one per intent. Every card is on exactly one.
enum CardShelf {
  jumuah(['01', '02', '03', '04']),
  ramadan(['05', '06', '07', '23', '24', '25']),
  eid(['11', '12', '08', '09', '10', '26', '27']),
  life(['18', '19', '20', '21', '22', '31', '32', '33', '34', '35']),
  kind(['36', '37', '38', '39', '40', '41', '42', '43']),
  fasts(['16', '17', '13', '14', '15', '28', '29', '30']);

  const CardShelf(this.ids);
  final List<String> ids;

  static CardShelf of(String id) =>
      values.firstWhere((s) => s.ids.contains(id));
}

/// Cards sent or saved on this device, newest first: wording IDs only,
/// never names. Kept in ordinary preferences; nothing leaves the device.
abstract final class RecentCards {
  static const key = 'cards_recent';
  static const limit = 8;

  static final ValueNotifier<List<String>> notifier = ValueNotifier(_read());

  static List<String> _read() {
    try {
      final known = {for (final w in cardWordings) w.id};
      return [
        for (final id
            in CacheHelper.sharedPreferences.getStringList(key) ??
                const <String>[])
          if (known.contains(id)) id,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The last wording sent per card, newest card first.
  static List<String> get wordings => notifier.value;

  static Future<void> add(String wordingId) async {
    final cardId = wordingId.substring(0, 2);
    final next = [
      wordingId,
      for (final id in notifier.value)
        if (!id.startsWith(cardId)) id,
    ].take(limit).toList();
    notifier.value = next;
    try {
      await CacheHelper.sharedPreferences.setStringList(key, next);
    } catch (_) {
      // Not remembering is harmless: the row is a shortcut, not a record.
    }
  }

  @visibleForTesting
  static void reload() => notifier.value = _read();
}
