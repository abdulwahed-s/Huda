import 'dart:convert';

import 'package:huda/core/cache/cache_helper.dart';

import 'video_audio.dart';

/// The reciter a video recites with (owner decision 4): the one the user
/// chose in the Quran reader when it has ayah-by-ayah audio, otherwise
/// Mishary Alafasy.
///
/// The reader keeps its choice per open surah; this remembers the last one
/// so videos made outside the reader (occasion cards) follow it too. Only
/// the edition id is stored on the device; the display name comes from the
/// reader's own cached list of reciters.
abstract final class VideoReciterChoice {
  static const storageKey = 'video_reciter_v1';

  /// The reader's cached list of audio editions (`AudioCubit`).
  static const readersKey = 'audio_readers_list';

  /// The user picked [id] in the reader. Translation audio and editions
  /// without ayah-by-ayah files are ignored (the films pace Arabic to a
  /// recitation).
  static Future<void> remember(String? id) async {
    if (!VideoReciter.hasPerAyahAudio(id)) return;
    try {
      await CacheHelper.sharedPreferences.setString(storageKey, id!);
    } catch (_) {
      // Not initialised (tests, a headless engine): nothing to remember.
    }
  }

  /// The last reciter chosen in the reader, if any.
  static String? read() {
    try {
      final id = CacheHelper.sharedPreferences.getString(storageKey);
      return VideoReciter.hasPerAyahAudio(id) ? id : null;
    } catch (_) {
      return null;
    }
  }

  /// [id]'s name as the reader lists it: the Arabic name for Arabic-script
  /// languages, the English one otherwise. Null when the list isn't cached.
  static String? nameOf(String id, String language) {
    try {
      final raw = CacheHelper.sharedPreferences.getString(readersKey);
      if (raw == null) return null;
      final data = (jsonDecode(raw) as Map)['data'];
      if (data is! List) return null;
      for (final e in data) {
        if (e is! Map || e['identifier'] != id) continue;
        final arabic = (e['name'] as String?)?.trim();
        final english = (e['englishName'] as String?)?.trim();
        final rtl = language == 'ar' || language == 'ur';
        final first = rtl ? arabic : english;
        final second = rtl ? english : arabic;
        if (first != null && first.isNotEmpty && first != id) return first;
        if (second != null && second.isNotEmpty && second != id) return second;
        return null;
      }
    } catch (_) {}
    return null;
  }

  /// The reciter for a video: [readerId] (the open reader's choice) when it
  /// has ayah-by-ayah audio, then the last remembered one, then Alafasy.
  static VideoReciter resolve({String? readerId, required String language}) {
    final id = VideoReciter.hasPerAyahAudio(readerId) ? readerId : read();
    return VideoReciter.resolve(
      id,
      name: id == null ? null : nameOf(id, language),
      language: language,
    );
  }
}
