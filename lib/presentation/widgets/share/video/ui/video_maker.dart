import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/video/video_encoder.dart' show VideoClip;
import 'package:huda/core/services/video/video_reciter_choice.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/services/video/video_translations.dart';
import 'package:huda/core/services/video/word_times.dart';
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

/// The choices on the video maker. Split is off by default (owner M2);
/// its length is the user's.
@immutable
class VideoOptions {
  const VideoOptions({
    this.look,
    this.recited = true,
    this.nature = false,
    this.translated = true,
    this.quality = VideoQuality.full,
    this.split = false,
    this.splitSeconds = 60,
    this.mushaf,
  });

  /// The picture of a Quran video; null for a card, which has its own.
  final QuranLook? look;
  final bool recited, translated, split;

  VideoKind get kind => switch (look) {
    null => VideoKind.card,
    final look => look.mushaf ? VideoKind.mushaf : VideoKind.recitation,
  };

  /// The sound of the film's place, where no one recites.
  final bool nature;
  final VideoQuality quality;

  /// About how long each part is, when [split].
  final int splitSeconds;

  /// The edition picked for the printed page; null follows the reader's.
  final MushafPack? mushaf;

  /// What the render jobs get: off, or parts of about [splitSeconds].
  VideoSplit get videoSplit =>
      split ? VideoSplit.every(splitSeconds) : VideoSplit.off;

  VideoOptions copyWith({
    QuranLook? look,
    bool? recited,
    bool? nature,
    bool? translated,
    VideoQuality? quality,
    bool? split,
    int? splitSeconds,
    MushafPack? mushaf,
  }) => VideoOptions(
    look: look ?? this.look,
    recited: recited ?? this.recited,
    nature: nature ?? this.nature,
    translated: translated ?? this.translated,
    quality: quality ?? this.quality,
    split: split ?? this.split,
    splitSeconds: splitSeconds ?? this.splitSeconds,
    mushaf: mushaf ?? this.mushaf,
  );

  @override
  bool operator ==(Object other) =>
      other is VideoOptions &&
      other.look == look &&
      other.recited == recited &&
      other.nature == nature &&
      other.translated == translated &&
      other.quality == quality &&
      other.split == split &&
      other.splitSeconds == splitSeconds &&
      other.mushaf == mushaf;

  @override
  int get hashCode => Object.hash(
    look,
    recited,
    nature,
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

/// The maker's state: what can be made for the selection, the reciter,
/// the translation, the estimates and the render request.
class VideoMaker extends ChangeNotifier {
  VideoMaker({
    required VideoSubject subject,
    required this.language,
    VideoRenderJobs? jobs,
    bool liveTimings = true,
  }) : _subject = subject,
       lookAyah = subject is QuranVideoSubject ? subject.first : null,
       _liveTimings = liveTimings,
       jobs = jobs ?? VideoRenderJobs.instance {
    _options = VideoOptions(
      look: subject is QuranVideoSubject ? QuranLook.shown.first : null,
    );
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
      nature: _readNature(true),
    );
    _timesReady = _loadTimes();
    _ready = subject is QuranVideoSubject
        ? _loadTranslation()
        : [_loadTranslation(), _timesReady].wait;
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
      lookAyah = other.lookAyah,
      _subject = other._subject {
    _options = other._options;
    _reciter = other._reciter;
    _translation = other._translation;
    _seconds = other._seconds;
    _times = other._times;
    _translationLoading = false;
    _ready = Future.value();
    _timesReady = _loadTimes();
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

  /// Nature sounds are off beside a recitation until someone wants them, and
  /// on for a card without one, which would be silent. Each choice is
  /// remembered on its own.
  static String _natureKey(bool recited) =>
      recited ? 'video_studio_nature_v1' : 'video_studio_nature_alone_v1';

  static bool _readNature(bool recited) {
    try {
      return CacheHelper.sharedPreferences.getBool(_natureKey(recited)) ??
          !recited;
    } catch (_) {
      return !recited;
    }
  }

  void setNature(bool on) {
    options = options.copyWith(nature: on);
    unawaited(() async {
      try {
        await CacheHelper.sharedPreferences.setBool(
          _natureKey(options.recited),
          on,
        );
      } catch (_) {
        // Preferences may be unavailable in headless previews.
      }
    }());
  }

  void setRecited(bool recited) => options = options.copyWith(
    recited: recited,
    nature: _readNature(recited),
  );

  /// The film's place has a sound of its own.
  bool get hasNature => switch (_options.look) {
    null => true,
    final look => look.nature != null,
  };

  WordTimes _times = WordTimes.none;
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
      _times.seconds(_reciter.id, (surah: surah, ayah: ayah)) ??
      _times.about(_reciter.id, (surah: surah, ayah: ayah)) ??
      estimatedAyahSeconds(surah, ayah) * _reciter.estimatedPace;

  /// The words of the first ayah have their times.
  bool get timed => switch (_timedAyat.firstOrNull) {
    null => false,
    final a =>
      _times
          .words(_reciter.id, a, _ayahSeconds(a.surah, a.ayah))
          .isNotEmpty,
  };

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Completes once the translation lookup is done.
  Future<void> get ready => _ready;

  /// Completes when it is known too when the words are recited. For a passage
  /// that may have to be fetched, and nothing on the screen waits for it.
  Future<void> get settled => [_ready, _timesReady].wait;
  late Future<void> _ready, _timesReady;

  // ------------------------------------------------------------- range

  /// The share sheet's From–To changed.
  void setRange(int first, int last) {
    final s = _subject;
    if (s is! QuranVideoSubject || (s.first == first && s.last == last)) {
      return;
    }
    _subject = s.range(first, last);
    _timesReady = _loadTimes();
    _refreshTimings();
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

  // ------------------------------------------------------------- looks

  /// Every look but the printed page can always be made; that one needs a
  /// Mushaf on the device.
  bool available(QuranLook look) => !look.mushaf || mushaf != null;

  /// The look chosen; another one if its Mushaf has gone meanwhile.
  QuranLook get _look {
    final look = _options.look!;
    return available(look) ? look : QuranLook.shown.first;
  }

  void pickLook(QuranLook look) {
    if (available(look)) options = _options.copyWith(look: look);
  }

  /// The installed Mushaf editions, one of each, Hafs first.
  List<MushafPackService> get mushafs => switch (_subject) {
    QuranVideoSubject(:final mushafs) => [
      for (final pack in MushafPack.values)
        ?mushafs.where((m) => m.pack == pack && m.isReady).firstOrNull,
    ],
    _ => const [],
  };

  /// The edition whose pages are shown: the one picked, else the reader's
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

  /// The edition picked for the printed page.
  void pickMushaf(MushafPack pack) =>
      options = _options.copyWith(mushaf: pack);

  static final _sources = Expando<MushafSource>();

  /// The printed pages, kept with their layout: finding every ayah in it
  /// takes a moment.
  MushafSource? _printed(QuranLook look) {
    final service = mushaf;
    if (!look.mushaf || service == null) return null;
    return _sources[service.layout!] ??= MushafSource.installed(service);
  }

  /// Long recitations can be cut into parts, each a video of its own ayat.
  bool get splittable => _subject is QuranVideoSubject;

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
    _timesReady = _loadTimes();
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

  int _timesGeneration = 0;

  /// When each word is recited. Until that is here, and without it, an ayah
  /// is lit as a whole.
  Future<void> _loadTimes() async {
    final generation = ++_timesGeneration;
    final times = _subject is QuranVideoSubject
        ? await WordTimes.of(_reciter.id, _timedAyat)
        : await WordTimes.load();
    if (_disposed ||
        generation != _timesGeneration ||
        identical(times, _times)) {
      return;
    }
    _times = times;
    _notify();
  }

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
    if (!t.covers(first, last)) return const {};
    return {
      for (var a = first; a <= last; a++)
        if (t.texts[a] case final text?) a: text.trim(),
    };
  }

  // ------------------------------------------------------------- films

  QuranFilm _quran(
    AppLocalizations l,
    VideoDigits digits,
    QuranLook look,
    int first,
    int last, {
    bool bare = false,
  }) {
    final surah = (_subject as QuranVideoSubject).surah;
    final meaning = bare || look.mushaf
        ? const <int, String>{}
        : _translations(first, last);
    return QuranFilm(
      look,
      QuranWords(
        language: language,
        surah: surah,
        ayat: [
          for (var a = first; a <= last; a++)
            _times.spoken(_reciter.id, (
              surah: surah,
              ayah: a,
            ), _ayahSeconds(surah, a)),
        ],
        refer: (a, b) => videoReference(digits, language, surah, a, b),
        recitedBy: bare ? '' : videoRecitedBy(l, _reciter.name),
        translation: [...meaning.values],
      ),
      mushaf: _printed(look),
    );
  }

  /// The film with estimated clip lengths: for the preview, the length
  /// badge and the planned parts.
  Film film(AppLocalizations l, VideoDigits digits) {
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
          times: [
            for (var a = e.firstAyah; a <= e.lastAyah; a++)
              _times.words(_reciter.id, (
                surah: e.surah,
                ayah: a,
              ), _ayahSeconds(e.surah, a)),
          ],
          translation: cardTranslation,
          reference: cardReference(digits),
          signature: c.from == null ? null : l.cardsFrom(c.from!),
          to: c.to == null ? null : l.cardsTo(c.to!),
        );
      case QuranVideoSubject s:
        return _quran(l, digits, _look, s.first, s.last);
    }
  }

  /// The film whose first picture someone gets to see first: all of it, or
  /// its first part.
  Film firstFilm(AppLocalizations l, VideoDigits digits) {
    final whole = film(l, digits);
    if (!_options.split || !splittable || whole is! SplittableFilm) {
      return whole;
    }
    final parts = _parts(whole);
    if (parts.length < 2) return whole;
    final first = whole.part(parts.first);
    whole.dispose();
    return first;
  }

  List<FilmPart> _parts(SplittableFilm film) =>
      film.planParts(target: _options.splitSeconds.toDouble());

  /// The film for the studio's stage with everything it lets hear, at the
  /// real lengths of its recordings. When those can't be had it plays without
  /// sound, and [onSilent] says so.
  Future<(Film, List<VideoClip>)> preview(
    AppLocalizations l,
    VideoDigits digits, {
    required VoidCallback onSilent,
  }) async {
    await ready;
    // Of a long passage the first ayat are enough. A card is played whole:
    // its message comes after its ayat.
    Film opening() {
      final film = firstFilm(l, digits);
      return _subject is CardVideoSubject ? film : FilmOpening(film, 3);
    }

    final draft = opening();
    final ayat = [for (final c in draft.audio) (surah: c.surah, ayah: c.ayah)];
    draft.dispose();
    try {
      // Measured first, so that the film keeps their pace.
      await [
        _timesReady,
        if (ayat.isNotEmpty) jobs.recordings(_reciter.id, ayat),
      ].wait;
      final paced = opening();
      return (
        paced,
        await jobs.sound(
          paced,
          _reciter.id,
          nature: _options.nature && hasNature,
        ),
      );
    } catch (e) {
      debugPrint('Video preview sound: $e');
      onSilent();
      return (opening(), const <VideoClip>[]);
    }
  }

  /// The recording that lets [reciter] be heard: the video's first ayah.
  Future<List<VideoClip>> sample(String reciter) async => [
    for (final clip in await jobs.recordings(reciter, [_timedAyat.first]))
      VideoClip(clip.path, 0),
  ];

  /// The ayah on the small pictures of the looks. They stay as they are when
  /// other verses are chosen.
  final int? lookAyah;

  /// A film of [look] for its small picture: one ayah and nothing else.
  Film lookFilm(AppLocalizations l, VideoDigits digits, QuranLook look) =>
      _quran(l, digits, look, lookAyah!, lookAyah!, bare: true);

  /// `Al-Baqarah · 5` for a card's recited ayah, in the reader's digits.
  String cardReference(VideoDigits digits) {
    final e = (_subject as CardVideoSubject).entry!;
    return videoReference(
      digits,
      language,
      e.surah,
      e.firstAyah,
      e.lastAyah,
    );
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
      _times,
      l.localeName,
      digits.system,
    );
    if (key == _planKey && _plan != null) return _plan!;
    final f = film(l, digits);
    try {
      final parts = splittable && _options.split && f is SplittableFilm
          ? [for (final p in _parts(f)) p.duration]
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
  Duration? makeTime(double seconds) => jobs.estimate(
    _options.kind,
    _options.quality,
    seconds,
    painting: switch (_subject) {
      CardVideoSubject(:final wording) => wording.cardId,
      _ => _options.look?.name,
    },
  );

  // ----------------------------------------------------------- request

  /// The file and notification title.
  String title(AppLocalizations l, VideoDigits digits) => switch (_subject) {
    CardVideoSubject c => c.title,
    QuranVideoSubject s => videoReference(
      digits,
      language,
      s.surah,
      s.first,
      s.last,
    ),
  };

  /// What to make, as plain JSON: kept with the job so a job stopped by
  /// a closed app can be made again ([VideoRecipes.rebuild]).
  Map<String, Object?> recipe() {
    final o = _options;
    final common = <String, Object?>{
      'v': VideoRecipes.version,
      'language': language,
      'reciter': _reciter.id,
      'quality': o.quality.name,
      'recited': o.recited,
      'nature': o.nature,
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
        if (o.look?.mushaf ?? false) 'mushaf': mushaf?.pack.name,
        'translated': o.translated,
        'translation': _translation?.identifier ?? s.translationId,
        if (o.split && splittable) 'split': o.splitSeconds,
      },
    };
  }

  VideoRenderRequest request(AppLocalizations l, VideoDigits digits) {
    final o = _options;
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
          nature: o.nature && hasNature,
          translation: cardTranslation,
          reference: cardReference(digits),
          signature: c.from == null ? null : l.cardsFrom(c.from!),
          to: c.to == null ? null : l.cardsTo(c.to!),
          quality: o.quality,
          reciterId: _reciter.id,
          reciterName: _reciter.name,
        );
      case QuranVideoSubject s:
        final look = _look;
        request = VideoRenderRequest.quran(
          look: look,
          surah: s.surah,
          first: s.first,
          last: s.last,
          title: title,
          refer: (a, b) => videoReference(digits, language, s.surah, a, b),
          recitedBy: (name) => videoRecitedBy(l, name),
          mushaf: _printed(look),
          language: language,
          translations: look.mushaf
              ? const {}
              : _translations(s.first, s.last),
          nature: o.nature && hasNature,
          quality: o.quality,
          split: o.videoSplit,
          reciterId: _reciter.id,
          reciterName: _reciter.name,
        );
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

  /// Recipes made now. Those of version 1 are from before the films were
  /// painted anew: they are made again as the new ones.
  static const version = 2;

  /// A maker set up as [recipe] describes, or null when it can't be (the
  /// card or the Mushaf pack is gone).
  static VideoMaker? maker(
    Map<String, Object?>? recipe, {
    VideoRenderJobs? jobs,
  }) {
    if (recipe == null || !const [1, version].contains(recipe['v'])) {
      return null;
    }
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
          // Videos made before the choice of edition were Hafs. The same
          // edition or none: never another print under the same video.
          final edition =
              MushafPack.values.asNameMap()[recipe['mushaf']] ??
              MushafPack.hafs;
          final pack = packs()
              .where((m) => m.isReady && m.pack == edition)
              .firstOrNull;
          final look = switch (QuranLook.values.asNameMap()[recipe['look']]) {
            null || QuranLook.roseFountain => QuranLook.rose,
            // The first videos of the printed page had a decorated frame.
            QuranLook.iznik || QuranLook.damask
                when recipe['v'] == 1 && pack != null =>
              QuranLook.mushafPage,
            final look => look,
          };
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
        recited: recipe['recited'] as bool? ?? true,
        // Videos made before there were nature sounds have none.
        nature: recipe['nature'] as bool? ?? false,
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
    this.width = 540,
    this.radius,
  });

  /// Identifies the still: equal keys share one painting.
  final Object stillKey;
  final Film Function() film;
  final double Function(Film film) time;

  final int width;
  final double? radius;

  static final _cache = <Object, ui.Image>{};
  static Future<void> _queue = Future.value();

  /// Pixels kept: eight large pictures, or many small ones (about 46 MB).
  static const _most = 8 * 900 * 1600;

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
        int held = _cache.values.fold(0, (n, i) => n + i.width * i.height);
        while (held > _most && _cache.length > 1) {
          final old = _cache.remove(_cache.keys.first)!;
          held -= old.width * old.height;
          old.dispose();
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

  /// The first picture had to be waited for, so it comes in softly.
  bool _arrives = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _schedule(first: true);
    _arrives = _image == null;
  }

  @override
  void didUpdateWidget(VideoStill old) {
    super.didUpdateWidget(old);
    if (old.stillKey != widget.stillKey) _schedule();
  }

  void _schedule({bool first = false}) {
    _debounce?.cancel();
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
    final message = _failed ? l.videoPreviewFailed : null;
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
                TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: _arrives ? 0 : 1,
                    end: stale && (_busy || message != null) ? .55 : 1,
                  ),
                  duration: tokens.motion.of(context, tokens.motion.short),
                  builder: (context, opacity, child) =>
                      Opacity(opacity: opacity, child: child),
                  child: RawImage(image: image, fit: BoxFit.cover),
                ),
              if (_busy && image == null)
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
