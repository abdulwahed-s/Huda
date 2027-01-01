import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/video/video_reciter_choice.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/services/video/video_translations.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_catalog.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_film.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';
import 'package:huda/presentation/widgets/surah/quran_range.dart';

import 'video_texts.dart';

/// What a video is made of: a Quran passage or an occasion card.
sealed class VideoSubject {
  const VideoSubject();
}

/// Ayat [first]–[last] of [surah], from the Quran share sheet.
@immutable
class QuranVideoSubject extends VideoSubject {
  const QuranVideoSubject({
    required this.surah,
    required this.first,
    required this.last,
    this.translations = const {},
    this.translationId,
    this.mushafs = const [],
    this.readerId,
  });
  final int surah, first, last;

  /// The reader's open translation, by ayah (may be empty), and its
  /// edition id (`en.sahih`): used only when it is in the UI language.
  final Map<int, String> translations;
  final String? translationId;

  /// The Mushaf editions the film may show, the reader's first; those not
  /// installed are skipped (none: no Mushaf film).
  final List<MushafPackService> mushafs;

  /// The reciter open in the reader, if any.
  final String? readerId;

  bool get single => first == last;

  QuranVideoSubject range(int first, int last) => QuranVideoSubject(
    surah: surah,
    first: first,
    last: last,
    translations: translations,
    translationId: translationId,
    mushafs: mushafs,
    readerId: readerId,
  );

  @override
  bool operator ==(Object other) =>
      other is QuranVideoSubject &&
      other.surah == surah &&
      other.first == first &&
      other.last == last &&
      other.translationId == translationId &&
      listEquals(other.mushafs, mushafs) &&
      other.readerId == readerId;

  @override
  int get hashCode =>
      Object.hash(surah, first, last, translationId, readerId);
}

/// An occasion card, from the Cards maker: its wording and the names the
/// user set on the sheet.
@immutable
class CardVideoSubject extends VideoSubject {
  const CardVideoSubject({
    required this.wording,
    required this.title,
    this.from,
    this.to,
  });
  final CardWording wording;
  final String title;

  /// The names as typed, or null when not set.
  final String? from, to;

  CardEntry? get entry => cardCatalog[wording.cardId];

  @override
  bool operator ==(Object other) =>
      other is CardVideoSubject &&
      other.wording.id == wording.id &&
      other.title == title &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(wording.id, title, from, to);
}

/// Why a kind of film can't be made for the selection.
enum VideoUnavailable {
  /// The Mushaf film needs a Mushaf edition installed.
  needsMushaf,

  /// The loop is one ayah.
  singleAyah,

  /// This ayah is too long to read well in the loop.
  tooLong,
}

/// The choices on the video maker. Split is off by default (owner M2);
/// its length is the user's.
@immutable
class VideoOptions {
  const VideoOptions({
    required this.kind,
    required this.look,
    this.recited = true,
    this.closingFrame = true,
    this.translated = true,
    this.quality = VideoQuality.full,
    this.split = false,
    this.splitSeconds = 60,
    this.mushaf,
  });
  final VideoKind kind;
  final QuranLook? look;
  final bool recited, closingFrame, translated, split;
  final VideoQuality quality;

  /// About how long each part is, when [split].
  final int splitSeconds;

  /// The Mushaf edition picked for the Mushaf film; null follows the
  /// reader's.
  final MushafPack? mushaf;

  /// What the render jobs get: off, or parts of about [splitSeconds].
  VideoSplit get videoSplit =>
      split ? VideoSplit.every(splitSeconds) : VideoSplit.off;

  VideoOptions copyWith({
    VideoKind? kind,
    QuranLook? look,
    bool? recited,
    bool? closingFrame,
    bool? translated,
    VideoQuality? quality,
    bool? split,
    int? splitSeconds,
    MushafPack? mushaf,
  }) => VideoOptions(
    kind: kind ?? this.kind,
    look: look ?? this.look,
    recited: recited ?? this.recited,
    closingFrame: closingFrame ?? this.closingFrame,
    translated: translated ?? this.translated,
    quality: quality ?? this.quality,
    split: split ?? this.split,
    splitSeconds: splitSeconds ?? this.splitSeconds,
    mushaf: mushaf ?? this.mushaf,
  );

  @override
  bool operator ==(Object other) =>
      other is VideoOptions &&
      other.kind == kind &&
      other.look == look &&
      other.recited == recited &&
      other.closingFrame == closingFrame &&
      other.translated == translated &&
      other.quality == quality &&
      other.split == split &&
      other.splitSeconds == splitSeconds &&
      other.mushaf == mushaf;

  @override
  int get hashCode => Object.hash(
    kind,
    look,
    recited,
    closingFrame,
    translated,
    quality,
    split,
    splitSeconds,
    mushaf,
  );
}

/// A rough length for an ayah's recitation before its file is measured:
/// for the preview's pacing, the length badge and the part count only. The
/// real lengths are measured when the job runs. Times the reciter's
/// `estimatedPace` it is seconds; the small constant keeps long ayat from
/// coming out short (9:36 by Husary: 72 s).
double estimatedAyahSeconds(int surah, int ayah) {
  final letters = quran
      .getVerse(surah, ayah)
      .runes
      .where((r) => r >= 0x0621 && r <= 0x064A || r == 0x0671)
      .length;
  return .41 + letters * 0.105;
}

/// The studio, job view and system surfaces use the same settled leaf.
double videoStillTime(Film film) => filmCoverTime(film);

/// The loop check lives with the loop's typesetting.
bool ayahLoopFits(int surah, int ayah) =>
    loopFits(quran.getVerse(surah, ayah), ayah);

/// The maker's state: what can be made for the selection, the reciter,
/// the translation, the estimates and the render request.
class VideoMaker extends ChangeNotifier {
  VideoMaker({
    required VideoSubject subject,
    required this.language,
    VideoRenderJobs? jobs,
    bool liveTimings = true,
  }) : _subject = subject,
       _liveTimings = liveTimings,
       jobs = jobs ?? VideoRenderJobs.instance {
    final first = kinds.first;
    _options = VideoOptions(kind: first, look: looks(first).firstOrNull);
    _reciter = VideoReciterChoice.resolve(
      readerId: switch (subject) {
        QuranVideoSubject(:final readerId) => readerId,
        _ => null,
      },
      language: language,
    );
    final split = _readSplit();
    _options = _options.copyWith(
      split: split.$1,
      splitSeconds: split.$2,
      quality: _readQuality(),
    );
    _ready = _loadTranslation();
    if (_liveTimings) {
      this.jobs.timingsChanged.addListener(_updateTimings);
      _refreshTimings();
    }
  }

  /// A frozen copy of [other] (subject, options, reciter, translation),
  /// for a started job's posters: the studio may change or close.
  VideoMaker._copy(VideoMaker other)
    : language = other.language,
      jobs = other.jobs,
      _liveTimings = false,
      _subject = other._subject {
    _options = other._options;
    _reciter = other._reciter;
    _translation = other._translation;
    _seconds = other._seconds;
    _translationLoading = false;
    _ready = Future.value();
  }

  VideoMaker snapshot() => VideoMaker._copy(this);

  final String language;
  final VideoRenderJobs jobs;
  final bool _liveTimings;

  VideoSubject _subject;
  VideoSubject get subject => _subject;

  late VideoOptions _options;
  VideoOptions get options => _options;
  set options(VideoOptions value) {
    if (value == _options) return;
    _options = value;
    _notify();
  }

  static const _splitKey = 'video_studio_split_v1';

  static (bool, int) _readSplit() {
    try {
      final value = CacheHelper.sharedPreferences.getInt(_splitKey) ?? 0;
      if (VideoSplit.choices.contains(value.abs())) {
        return (value > 0, value.abs());
      }
    } catch (_) {}
    return (false, 60);
  }

  void setSplit({bool? enabled, int? seconds}) {
    options = options.copyWith(split: enabled, splitSeconds: seconds);
    unawaited(_rememberSplit());
  }

  Future<void> _rememberSplit() async {
    try {
      await CacheHelper.sharedPreferences.setInt(
        _splitKey,
        options.split ? options.splitSeconds : -options.splitSeconds,
      );
    } catch (_) {
      // Preferences may be unavailable in headless previews.
    }
  }

  static const _qualityKey = 'video_studio_quality_v1';

  /// The quality last picked in the studio (1080p for a new user). Retry
  /// and Try 720p carry their own and never change it.
  static VideoQuality _readQuality() {
    try {
      final name = CacheHelper.sharedPreferences.getString(_qualityKey);
      return VideoQuality.values.asNameMap()[name] ?? VideoQuality.full;
    } catch (_) {
      return VideoQuality.full;
    }
  }

  void setQuality(VideoQuality quality) {
    options = options.copyWith(quality: quality);
    unawaited(() async {
      try {
        await CacheHelper.sharedPreferences.setString(
          _qualityKey,
          quality.name,
        );
      } catch (_) {
        // Preferences may be unavailable in headless previews.
      }
    }());
  }

  Map<VideoAyah, double> _seconds = const {};
  int _timingGeneration = 0;

  List<VideoAyah> get _timedAyat => switch (_subject) {
    QuranVideoSubject s => [
      for (var a = s.first; a <= s.last; a++) (surah: s.surah, ayah: a),
    ],
    CardVideoSubject(:final entry?) => [
      for (var a = entry.firstAyah; a <= entry.lastAyah; a++)
        (surah: entry.surah, ayah: a),
    ],
    _ => const [],
  };

  void _refreshTimings() {
    if (!_liveTimings) return;
    _updateTimings(notify: false);
    final generation = ++_timingGeneration;
    jobs
        .readCachedTimings(
          _reciter.id,
          _timedAyat,
          cancelled: () => _disposed || generation != _timingGeneration,
        )
        .ignore();
  }

  void _updateTimings({bool notify = true}) {
    final seconds = {
      for (final ayah in _timedAyat)
        if (jobs.knownAyahSeconds(_reciter.id, ayah) case final value?)
          ayah: value,
    };
    if (seconds.length == _seconds.length &&
        seconds.entries.every((e) => _seconds[e.key] == e.value)) {
      return;
    }
    _seconds = seconds;
    if (notify) _notify();
  }

  double _ayahSeconds(int surah, int ayah) =>
      _seconds[(surah: surah, ayah: ayah)] ??
      estimatedAyahSeconds(surah, ayah) * _reciter.estimatedPace;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Completes once the translation lookup is done.
  Future<void> get ready => _ready;
  late Future<void> _ready;

  // ------------------------------------------------------------- range

  /// The share sheet's From–To changed. A kind the new range can't be
  /// falls back to the recitation, keeping the quality and split.
  void setRange(int first, int last) {
    final s = _subject;
    if (s is! QuranVideoSubject || (s.first == first && s.last == last)) {
      return;
    }
    _subject = s.range(first, last);
    _refreshTimings();
    if (reason(_options.kind) != null) {
      _options = _options.copyWith(
        kind: VideoKind.recitation,
        look: QuranLook.highPass,
      );
    }
    final t = _translation;
    if (translatable &&
        ((t != null && !t.covers(first, last)) ||
            (t == null &&
                VideoTranslation(s.translations).covers(first, last)))) {
      _translationLoading = true;
      _ready = _loadTranslation();
    }
    _notify();
  }

  /// The card's wording changed in Image (Words): same names and options.
  void setWording(CardWording wording, String title) {
    final s = _subject;
    if (s is! CardVideoSubject || (s.wording == wording && s.title == title)) {
      return;
    }
    _subject = CardVideoSubject(
      wording: wording,
      title: title,
      from: s.from,
      to: s.to,
    );
    _translationLoading = true;
    _ready = _loadTranslation();
    _refreshTimings();
    _notify();
  }

  /// The names typed on the card (Names).
  void setNames(String? from, String? to) {
    final s = _subject;
    if (s is! CardVideoSubject || (s.from == from && s.to == to)) return;
    _subject = CardVideoSubject(
      wording: s.wording,
      title: s.title,
      from: from,
      to: to,
    );
    _notify();
  }

  // ------------------------------------------------------------- kinds

  /// Every kind this subject shows (some may be unavailable, see
  /// [reason]).
  List<VideoKind> get kinds => switch (_subject) {
    CardVideoSubject() => const [VideoKind.card],
    QuranVideoSubject() => const [
      VideoKind.recitation,
      VideoKind.mushaf,
      VideoKind.loop,
    ],
  };

  /// Why [kind] can't be made now, or null when it can:
  /// - the Mushaf only with one of its editions installed;
  /// - the loop only for a single ayah that the loop can set legibly.
  VideoUnavailable? reason(VideoKind kind) {
    final s = _subject;
    if (s is! QuranVideoSubject) return null;
    return switch (kind) {
      VideoKind.mushaf =>
        mushaf == null ? VideoUnavailable.needsMushaf : null,
      VideoKind.loop =>
        !s.single
            ? VideoUnavailable.singleAyah
            : _fits(s.surah, s.first)
            ? null
            : VideoUnavailable.tooLong,
      _ => null,
    };
  }

  /// The installed Mushaf editions, one of each, Hafs first.
  List<MushafPackService> get mushafs => switch (_subject) {
    QuranVideoSubject(:final mushafs) => [
      for (final pack in MushafPack.values)
        ?mushafs.where((m) => m.pack == pack && m.isReady).firstOrNull,
    ],
    _ => const [],
  };

  /// The edition the Mushaf film shows: the one picked, else the reader's
  /// (the first given), else any installed.
  MushafPackService? get mushaf {
    final ready = mushafs;
    MushafPackService? of(MushafPack? pack) =>
        ready.where((m) => m.pack == pack).firstOrNull;
    final reader = switch (_subject) {
      QuranVideoSubject(:final mushafs) =>
        mushafs.where((m) => m.isReady).firstOrNull,
      _ => null,
    };
    return of(_options.mushaf) ?? reader;
  }

  /// The edition picked in Look, for the Mushaf film.
  void pickMushaf(MushafPack pack) =>
      options = _options.copyWith(mushaf: pack);

  final _fitCache = <(int, int), bool>{};
  bool _fits(int surah, int ayah) =>
      _fitCache[(surah, ayah)] ??= ayahLoopFits(surah, ayah);

  List<QuranLook> looks(VideoKind kind) => switch (kind) {
    VideoKind.recitation => const [
      QuranLook.highPass,
      QuranLook.caravanserai,
      QuranLook.sunflowers,
    ],
    VideoKind.mushaf => const [QuranLook.iznik, QuranLook.damask],
    VideoKind.loop => const [QuranLook.roseFountain],
    VideoKind.card => const [],
  };

  static VideoKind kindOf(QuranLook look) => look.mushaf
      ? VideoKind.mushaf
      : look.loop
      ? VideoKind.loop
      : VideoKind.recitation;

  /// The look picked in Look; its kind follows.
  void pickLook(QuranLook look) {
    final kind = kindOf(look);
    if (reason(kind) != null) return;
    options = _options.copyWith(kind: kind, look: look);
  }

  /// The Mushaf film ends on its page and the loop has no end: only the
  /// others close on Huda's mark.
  bool get closes =>
      _options.kind != VideoKind.loop && _options.kind != VideoKind.mushaf;

  /// Split only applies to recitation and Mushaf films.
  bool get splittable =>
      _options.kind == VideoKind.recitation ||
      _options.kind == VideoKind.mushaf;

  // ------------------------------------------------------------ reciter

  late VideoReciter _reciter;
  VideoReciter get reciter => _reciter;

  /// The reciter picked in Reciter (an Arabic edition with ayah-by-ayah
  /// audio). It becomes the remembered choice too.
  void pickReciter(String id) {
    if (id == _reciter.id) return;
    _reciter = VideoReciter.resolve(
      id,
      name: VideoReciterChoice.nameOf(id, language),
      language: language,
    );
    unawaited(VideoReciterChoice.remember(id));
    _refreshTimings();
    _notify();
  }

  // -------------------------------------------------------- translation

  bool _translationLoading = true;
  VideoTranslation? _translation;

  bool get translationLoading => _translationLoading;

  /// The translation the film can carry, or null (Arabic alone).
  VideoTranslation? get translation => _translation;

  /// Arabic has no meaning line.
  bool get translatable => language != 'ar';

  int _translationGeneration = 0;

  Future<void> _loadTranslation() async {
    final generation = ++_translationGeneration;
    _translation = null;
    VideoTranslation? found;
    try {
      switch (_subject) {
        case QuranVideoSubject s when translatable:
          // The reader's open translation, only when it is in the UI
          // language: never another language as filler.
          final id = s.translationId;
          final reader = VideoTranslation(s.translations, identifier: id);
          found =
              id != null &&
                  id.split('.').first == language &&
                  reader.covers(s.first, s.last)
              ? reader
              : await VideoTranslations.surah(s.surah, language, prefer: id);
          final current = _subject as QuranVideoSubject;
          if (found != null && !found.covers(current.first, current.last)) {
            found = null;
          }
        case CardVideoSubject c when translatable && language != 'en':
          final e = c.entry;
          if (e != null) {
            found = await VideoTranslations.surah(e.surah, language);
            if (found != null && !found.covers(e.firstAyah, e.lastAyah)) {
              found = null;
            }
          }
        default:
          found = null;
      }
    } catch (_) {
      found = null;
    }
    if (_disposed || generation != _translationGeneration) return;
    _translation = found;
    _translationLoading = false;
    _notify();
  }

  /// The card's recited ayat in the UI language, one by one.
  List<String>? get cardTranslation {
    final c = _subject;
    final t = _translation;
    if (c is! CardVideoSubject || t == null) return null;
    final e = c.entry!;
    return [
      for (var a = e.firstAyah; a <= e.lastAyah; a++) t.texts[a]!.trim(),
    ];
  }

  /// The meaning of each of these ayat; empty when one has none.
  Map<int, String> _translations(int first, int last) {
    final t = _translation;
    if (!_options.translated || !translatable || t == null) return const {};
    return {
      for (var a = first; a <= last; a++)
        if (t.texts[a] case final text?) a: text,
    };
  }

  // ------------------------------------------------------------- films

  AppQuranFilmLabels _labels(
    AppLocalizations l,
    VideoDigits digits,
    String r,
  ) => AppQuranFilmLabels(l, digits, reciter: r, language: language);

  /// The film with estimated clip lengths: for the preview, the length
  /// badge and the planned parts. [preview] keeps only the first ayat.
  Film film(AppLocalizations l, VideoDigits digits, {bool preview = false}) {
    final o = _options;
    switch (_subject) {
      case CardVideoSubject c:
        final e = c.entry!;
        return CardFilm.card(
          wording: c.wording,
          title: c.title,
          greeting: cardGreeting(l, e.id),
          language: language,
          clips: o.recited
              ? [
                  for (var a = e.firstAyah; a <= e.lastAyah; a++)
                    _ayahSeconds(e.surah, a),
                ]
              : null,
          translation: cardTranslation,
          reference: cardReference(digits),
          signature: c.from == null ? null : l.cardsFrom(c.from!),
          to: c.to == null ? null : l.cardsTo(c.to!),
        );
      case QuranVideoSubject s:
        final last = preview ? min(s.last, s.first + 2) : s.last;
        final passage = QuranPassage.of(
          s.surah,
          s.first,
          last,
          language: language,
          translations: _translations(s.first, last),
          seconds: {
            for (var a = s.first; a <= last; a++) a: _ayahSeconds(s.surah, a),
          },
        );
        final labels = _labels(l, digits, _reciter.name);
        return switch (o.kind) {
          VideoKind.mushaf => QuranFilm.mushaf(
            look: o.look!,
            passage: passage,
            mushaf: MushafSource.installed(mushaf!),
            labels: labels,
          ),
          VideoKind.loop => QuranFilm.loop(
            verse: passage.verses.first,
            surah: s.surah,
            title: passage.title,
            silent: !o.recited,
            labels: labels,
          ),
          _ => QuranFilm.recitation(
            look: o.look!,
            passage: passage,
            labels: labels,
            closingFrame: o.closingFrame,
          ),
        };
    }
  }

  /// A film of [look] for its thumbnail in Look (the selection's first
  /// ayah, as the film would open).
  Film lookFilm(AppLocalizations l, VideoDigits digits, QuranLook look) {
    final s = _subject as QuranVideoSubject;
    final passage = QuranPassage.of(
      s.surah,
      s.first,
      s.first,
      language: language,
      translations: _translations(s.first, s.first),
      seconds: {s.first: _ayahSeconds(s.surah, s.first)},
    );
    final labels = _labels(l, digits, _reciter.name);
    if (look.mushaf) {
      return QuranFilm.mushaf(
        look: look,
        passage: passage,
        mushaf: MushafSource.installed(mushaf!),
        labels: labels,
      );
    }
    if (look.loop) {
      return QuranFilm.loop(
        verse: passage.verses.first,
        surah: s.surah,
        title: passage.title,
        labels: labels,
      );
    }
    return QuranFilm.recitation(look: look, passage: passage, labels: labels);
  }

  /// `Al-Baqarah · 5` for a card's recited ayah, in the reader's digits.
  String cardReference(VideoDigits digits) {
    final e = (_subject as CardVideoSubject).entry!;
    final name = quran.getSurahNameLocalized(e.surah, language);
    final span = e.firstAyah == e.lastAyah
        ? digits.n(e.firstAyah)
        : '${digits.n(e.firstAyah)}–${digits.n(e.lastAyah)}';
    return digits.arabicScript || language == 'ar' || language == 'ur'
        ? '$name $span'
        : '$name · $span';
  }

  Object? _planKey;
  ({double seconds, List<double> parts})? _plan;

  /// About how long the video is and, when split, about how long each
  /// part is (planned at ayah ends from estimated recitation lengths).
  ({double seconds, List<double> parts}) plan(
    AppLocalizations l,
    VideoDigits digits,
  ) {
    final key = (
      _subject,
      _options,
      _translation,
      _reciter.id,
      _seconds,
      l.localeName,
      digits.system,
    );
    if (key == _planKey && _plan != null) return _plan!;
    final f = film(l, digits);
    try {
      final parts = splittable && _options.split && f is SplittableFilm
          ? [
              for (final p in f.planParts(
                target: _options.splitSeconds.toDouble(),
              ))
                p.duration,
            ]
          : <double>[f.duration];
      _plan = (
        seconds: parts.length > 1 ? parts.reduce((a, b) => a + b) : f.duration,
        parts: parts,
      );
    } finally {
      f.dispose();
    }
    _planKey = key;
    return _plan!;
  }

  /// About how long it takes to make on this device, from earlier jobs
  /// here; null until this device has made one of this kind.
  Duration? makeTime(double seconds) =>
      jobs.estimate(_options.kind, _options.quality, seconds);

  // ----------------------------------------------------------- request

  /// The file and notification title.
  String title(AppLocalizations l, VideoDigits digits) => switch (_subject) {
    CardVideoSubject c => c.title,
    QuranVideoSubject s => _labels(l, digits, _reciter.name).reference(
      quran.getSurahNameLocalized(s.surah, language),
      s.first,
      s.last,
    ),
  };

  /// What to make, as plain JSON: kept with the job so a job stopped by
  /// a closed app can be made again ([VideoRecipes.rebuild]).
  Map<String, Object?> recipe() {
    final o = _options;
    final common = <String, Object?>{
      'v': 1,
      'language': language,
      'reciter': _reciter.id,
      'quality': o.quality.name,
      'closing': o.closingFrame,
      'recited': o.recited,
    };
    return switch (_subject) {
      CardVideoSubject c => {
        ...common,
        'type': 'card',
        'wording': c.wording.id,
        'title': c.title,
        'from': c.from,
        'to': c.to,
      },
      QuranVideoSubject s => {
        ...common,
        'type': 'quran',
        'surah': s.surah,
        'first': s.first,
        'last': s.last,
        'look': o.look?.name,
        if (o.kind == VideoKind.mushaf) 'mushaf': mushaf?.pack.name,
        'translated': o.translated,
        'translation': _translation?.identifier ?? s.translationId,
        if (o.split && splittable) 'split': o.splitSeconds,
      },
    };
  }

  VideoRenderRequest request(AppLocalizations l, VideoDigits digits) {
    final o = _options;
    QuranFilmLabels labels(String name) => _labels(l, digits, name);
    final title = this.title(l, digits);
    final VideoRenderRequest request;
    switch (_subject) {
      case CardVideoSubject c:
        request = VideoRenderRequest.card(
          wording: c.wording,
          title: c.title,
          greeting: cardGreeting(l, c.wording.cardId),
          language: language,
          recited: o.recited,
          translation: cardTranslation,
          reference: cardReference(digits),
          signature: c.from == null ? null : l.cardsFrom(c.from!),
          to: c.to == null ? null : l.cardsTo(c.to!),
          quality: o.quality,
          reciterId: _reciter.id,
          reciterName: _reciter.name,
        );
      case QuranVideoSubject s:
        final translations = _translations(s.first, s.last);
        final split = splittable ? o.videoSplit : VideoSplit.off;
        request = switch (o.kind) {
          VideoKind.mushaf => VideoRenderRequest.mushaf(
            look: o.look!,
            surah: s.surah,
            first: s.first,
            last: s.last,
            title: title,
            mushaf: MushafSource.installed(mushaf!),
            language: language,
            labels: labels,
            quality: o.quality,
            split: split,
            reciterId: _reciter.id,
            reciterName: _reciter.name,
          ),
          VideoKind.loop => VideoRenderRequest.loop(
            surah: s.surah,
            ayah: s.first,
            title: title,
            language: language,
            translation: translations[s.first],
            silent: !o.recited,
            labels: labels,
            quality: o.quality,
            reciterId: _reciter.id,
            reciterName: _reciter.name,
          ),
          _ => VideoRenderRequest.recitation(
            look: o.look!,
            surah: s.surah,
            first: s.first,
            last: s.last,
            title: title,
            language: language,
            translations: translations,
            labels: labels,
            closingFrame: o.closingFrame,
            quality: o.quality,
            split: split,
            reciterId: _reciter.id,
            reciterName: _reciter.name,
          ),
        };
    }
    return request.withRecipe(recipe());
  }

  @override
  void dispose() {
    _disposed = true;
    jobs.timingsChanged.removeListener(_updateTimings);
    super.dispose();
  }
}

/// Makes a saved recipe into a maker again (Retry after Huda was closed,
/// the poster of a restored video).
abstract final class VideoRecipes {
  /// The Mushaf packs a recipe may need (the readers register them).
  static Iterable<MushafPackService> Function() packs = () =>
      QuranRange.registered;

  /// A maker set up as [recipe] describes, or null when it can't be (the
  /// card or the Mushaf pack is gone).
  static VideoMaker? maker(
    Map<String, Object?>? recipe, {
    VideoRenderJobs? jobs,
  }) {
    if (recipe == null || recipe['v'] != 1) return null;
    try {
      final language = recipe['language'] as String? ?? 'en';
      final quality = VideoQuality.values.firstWhere(
        (q) => q.name == recipe['quality'],
        orElse: () => VideoQuality.full,
      );
      final VideoSubject subject;
      VideoOptions? options;
      switch (recipe['type']) {
        case 'card':
          final id = recipe['wording'] as String;
          final wording = CardWording.available(
            id.substring(0, 2),
          ).firstWhere((w) => w.id == id);
          subject = CardVideoSubject(
            wording: wording,
            title: recipe['title'] as String? ?? '',
            from: recipe['from'] as String?,
            to: recipe['to'] as String?,
          );
        case 'quran':
          final look = QuranLook.values.firstWhere(
            (l) => l.name == recipe['look'],
            orElse: () => QuranLook.highPass,
          );
          // Videos made before the choice of edition were Hafs. The same
          // edition or none: never another print under the same video.
          final edition =
              MushafPack.values.asNameMap()[recipe['mushaf']] ??
              MushafPack.hafs;
          final pack = look.mushaf
              ? packs()
                    .where((m) => m.isReady && m.pack == edition)
                    .firstOrNull
              : null;
          if (look.mushaf && pack == null) return null;
          subject = QuranVideoSubject(
            surah: recipe['surah'] as int,
            first: recipe['first'] as int,
            last: recipe['last'] as int,
            translationId: recipe['translation'] as String?,
            mushafs: [?pack],
          );
          final split = recipe['split'] as int?;
          options = VideoOptions(
            kind: VideoMaker.kindOf(look),
            look: look,
            split: split != null,
            splitSeconds: split ?? 60,
          );
        default:
          return null;
      }
      final maker = VideoMaker(
        subject: subject,
        language: language,
        jobs: jobs,
        liveTimings: false,
      );
      maker._options = (options ?? maker.options).copyWith(
        quality: quality,
        closingFrame: recipe['closing'] as bool? ?? true,
        recited: recipe['recited'] as bool? ?? true,
        translated: recipe['translated'] as bool? ?? true,
      );
      if (recipe['reciter'] case final String id) {
        // Opening an old result must not change the reader's preference.
        maker._reciter = VideoReciter.resolve(
          id,
          name: VideoReciterChoice.nameOf(id, language),
          language: language,
        );
      }
      return maker;
    } catch (_) {
      return null;
    }
  }

  /// The request [recipe] describes, with [quality] changed if given
  /// (Try 720p), once its translation is found.
  static Future<VideoRenderRequest?> rebuild(
    Map<String, Object?>? recipe,
    AppLocalizations l,
    VideoDigits digits, {
    VideoQuality? quality,
    VideoRenderJobs? jobs,
  }) async {
    final maker = VideoRecipes.maker(recipe, jobs: jobs);
    if (maker == null) return null;
    try {
      await maker.ready;
      if (quality != null) {
        maker._options = maker.options.copyWith(quality: quality);
      }
      return maker.request(l, digits);
    } finally {
      maker.dispose();
    }
  }
}

/// A painted still of a film at one moment, as a 9:16 image. Stills are
/// painted after the frame, one at a time, and cached; the last one stays
/// up while the next paints.
class VideoStill extends StatefulWidget {
  const VideoStill({
    super.key,
    required this.stillKey,
    required this.film,
    this.time = videoStillTime,
    this.blocked = false,
    this.width = 540,
    this.radius,
  });

  /// Identifies the still: equal keys share one painting.
  final Object stillKey;
  final Film Function() film;
  final double Function(Film film) time;

  /// Painting must wait (a Mushaf job is rendering the same pages).
  final bool blocked;
  final int width;
  final double? radius;

  static final _cache = <Object, ui.Image>{};
  static Future<void> _queue = Future.value();

  /// Paints (or returns the cached) still.
  static Future<ui.Image> paint(
    Object key,
    Film Function() make, {
    double Function(Film) time = videoStillTime,
    int width = 540,
  }) {
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return Future.value(hit.clone());
    }
    final done = _queue.then((_) async {
      final again = _cache[key];
      if (again != null) return again.clone();
      final film = make();
      try {
        await film.prepare(width: width);
        final image = await FilmFrames(
          film,
          width: width,
          height: (width * 16 / 9).round(),
        ).picture(time(film));
        _cache[key] = image;
        while (_cache.length > 16) {
          final old = _cache.keys.first;
          _cache.remove(old)!.dispose();
        }
        // Each caller gets its own handle: evicting the cache's copy never
        // blanks a still or a job's poster that is still showing.
        return image.clone();
      } finally {
        film.dispose();
      }
    });
    _queue = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// A handle on the still for [key] if it is painted and still cached
  /// (the caller disposes it).
  static ui.Image? cached(Object key) => _cache[key]?.clone();

  @visibleForTesting
  static void clear() {
    for (final i in _cache.values) {
      i.dispose();
    }
    _cache.clear();
    _queue = Future.value();
  }

  @override
  State<VideoStill> createState() => _VideoStillState();
}

class _VideoStillState extends State<VideoStill> {
  ui.Image? _image;
  Object? _shown;
  bool _busy = false, _failed = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _schedule(first: true);
  }

  @override
  void didUpdateWidget(VideoStill old) {
    super.didUpdateWidget(old);
    if (old.stillKey != widget.stillKey || old.blocked != widget.blocked) {
      _schedule();
    }
  }

  void _schedule({bool first = false}) {
    _debounce?.cancel();
    if (widget.blocked) return;
    final cached = VideoStill.cached(widget.stillKey);
    if (cached != null) {
      _image?.dispose();
      _image = cached;
      _shown = widget.stillKey;
      _busy = _failed = false;
      return;
    }
    _busy = true;
    _failed = false;
    // After the sheet's own frames: choices tapped quickly in a row paint
    // only the last one.
    _debounce = Timer(Duration(milliseconds: first ? 200 : 160), _paint);
  }

  Future<void> _paint() async {
    final key = widget.stillKey;
    try {
      final binding = WidgetsBinding.instance;
      if (binding.hasScheduledFrame) await binding.endOfFrame;
      final image = await VideoStill.paint(
        key,
        widget.film,
        time: widget.time,
        width: widget.width,
      );
      if (!mounted || key != widget.stillKey) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
        _shown = key;
        _busy = false;
      });
    } catch (_) {
      if (!mounted || key != widget.stillKey) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context)!;
    final image = _image;
    final stale = _shown != widget.stillKey;
    final message = widget.blocked
        ? l.videoPreviewLater
        : _failed
        ? l.videoPreviewFailed
        : null;
    final radius = BorderRadius.circular(widget.radius ?? tokens.radius.sm);
    return AspectRatio(
      aspectRatio: 9 / 16,
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: scheme.surfaceContainerHigh,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image != null)
                AnimatedOpacity(
                  opacity: stale && (_busy || message != null) ? .55 : 1,
                  duration: tokens.motion.of(context, tokens.motion.short),
                  child: RawImage(image: image, fit: BoxFit.cover),
                ),
              if (_busy && !widget.blocked && image == null)
                Center(
                  child: Semantics(
                    label: l.videoPreviewBusy,
                    child: HudaLampSpinner(size: 22, color: tokens.ornament),
                  ),
                ),
              if (message != null)
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(tokens.space.sm),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
