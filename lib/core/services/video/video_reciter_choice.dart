import 'dart:convert';

import 'package:huda/core/cache/cache_helper.dart';

import 'video_audio.dart';

abstract final class VideoReciterChoice {
  static const storageKey = 'video_reciter_v1';

  static const readersKey = 'audio_readers_list';

  static Future<void> remember(String? id) async {
    if (!VideoReciter.hasPerAyahAudio(id)) return;
    try {
      await CacheHelper.sharedPreferences.setString(storageKey, id!);
    } catch (_) {
    }
  }

  static String? read() {
    try {
      final id = CacheHelper.sharedPreferences.getString(storageKey);
      return VideoReciter.hasPerAyahAudio(id) ? id : null;
    } catch (_) {
      return null;
    }
  }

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

  static VideoReciter resolve({String? readerId, required String language}) {
    final id = VideoReciter.hasPerAyahAudio(readerId) ? readerId : read();
    return VideoReciter.resolve(
      id,
      name: id == null ? null : nameOf(id, language),
      language: language,
    );
  }
}
