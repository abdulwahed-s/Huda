import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/cards/card_editor.dart'
    show cardPresentation;
import 'package:huda/presentation/widgets/share/video/cards/card_film.dart'
    show CardGreeting;
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';

/// Numbers in the reader's Numerals setting, for words the platform or a
/// film shows (no bidi marks: films and notifications set their own
/// direction).
class VideoDigits {
  const VideoDigits(this.system);
  VideoDigits.of(BuildContext context) : system = DigitSystem.of(context);
  final DigitSystem system;

  String n(int value) => system.number(value);
  String text(String s) => system.localize(s);

  /// Arabic-script digits take no `·` before them (house rule).
  bool get arabicScript =>
      system == DigitSystem.arabicIndic || system == DigitSystem.urdu;

  /// A duration as the reader says it: `45 s`, `3 min`.
  String time(AppLocalizations l, Duration d) {
    if (d.inSeconds < 60) return text(l.videoSeconds(max(1, d.inSeconds)));
    return text(l.videoMinutes((d.inSeconds / 60).ceil()));
  }
}

/// The first words of a card's film: its greeting in Arabic, which every
/// reader gets, and in the reader's language. Where the card's own name is
/// only a label (`Salawat`), the day it is for greets instead, or words that
/// are said to the person who gets it.
CardGreeting cardGreeting(AppLocalizations l, String cardId) {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final arabic =
      _firstWords(ar, cardId) ??
      switch (cardId) {
        '01' => ar.occasionFriday,
        '05' => ar.occasionRamadan,
        '11' => ar.occasionFitr,
        '12' => ar.occasionAdha,
        _ => cardPresentation(ar, cardId).$1,
      };
  final here =
      _firstWords(l, cardId) ??
      switch (cardId) {
        '01' => l.friday,
        '05' => l.occasionRamadan,
        '11' => l.occasionFitr,
        '12' => l.occasionAdha,
        '18' || '19' => l.cardsTitle35,
        _ => cardPresentation(l, cardId).$1,
      };
  // Urdu often says it in the same words; once is enough then.
  String bare(String s) => s
      .replaceAll(RegExp('[\u064b-\u0652\u0670 ]'), '')
      .replaceAll('\u06a9', '\u0643')
      .replaceAll('\u06cc', '\u064a')
      .replaceAll('\u06c1', '\u0647');
  return l.localeName == 'ar' || bare(arabic).endsWith(bare(here))
      ? CardGreeting(arabic)
      : CardGreeting(arabic, here);
}

/// What a card's film says first when its title only names it.
String? _firstWords(AppLocalizations l, String cardId) => switch (cardId) {
  '44' => l.videoGreeting44,
  '45' => l.videoGreeting45,
  '47' => l.videoGreeting47,
  '49' => l.videoGreeting49,
  '50' => l.videoGreeting50,
  '51' => l.videoGreeting51,
  '52' => l.videoGreeting52,
  '53' => l.videoGreeting53,
  '54' => l.videoGreeting54,
  '55' => l.videoGreeting55,
  '56' => l.videoGreeting56,
  '58' => l.videoGreeting58,
  '59' => l.videoGreeting59,
  '60' => l.videoGreeting60,
  '61' => l.videoGreeting61,
  '62' => l.videoGreeting62,
  '63' => l.videoGreeting63,
  '64' => l.videoGreeting64,
  '65' => l.videoGreeting65,
  '66' => l.videoGreeting66,
  '67' => l.videoGreeting67,
  '68' => l.videoGreeting68,
  '70' => l.videoGreeting70,
  '71' => l.videoGreeting71,
  '72' => l.videoGreeting72,
  '73' => l.videoGreeting73,
  '76' => l.videoGreeting76,
  '77' => l.videoGreeting77,
  '78' => l.videoGreeting78,
  '79' => l.videoGreeting79,
  _ => null,
};

/// Ayat by name in the reader's language and digits: `Al-Baqarah · 255–257`.
/// Beside Arabic-script digits a middle dot would read as a zero.
String videoReference(
  VideoDigits digits,
  String language,
  int surah,
  int first,
  int last,
) {
  final name = quran.getSurahNameLocalized(surah, language);
  final span = first == last
      ? digits.n(first)
      : '${digits.n(first)}–${digits.n(last)}';
  return digits.arabicScript || language == 'ar' || language == 'ur'
      ? '$name $span'
      : '$name · $span';
}

/// `Recited by Mishary Alafasy`, under the ayat when he has finished.
String videoRecitedBy(AppLocalizations l, String reciter) =>
    '${l.videoFilmRecitedBy} $reciter';

/// The notification words in the reader's language.
class AppVideoJobTexts extends VideoJobTexts {
  const AppVideoJobTexts(this.l, this.digits);
  final AppLocalizations l;
  final VideoDigits digits;

  @override
  String get channel => l.videoChannel;
  @override
  String get cancel => l.cancel;
  @override
  String making(String title) => l.videoNotifyMaking(title);

  @override
  String progress(VideoJobState s) => videoStatusLine(l, digits, s);

  @override
  String get doneTitle => l.videoReady;
  @override
  String doneBody(String title, int parts) => parts > 1
      ? l.videoNotifyDoneParts(title, this.parts(parts))
      : l.videoNotifyDone(title);
  @override
  String get failedTitle => l.videoNotFinished;
  @override
  String failedBody(String title, VideoJobFailure failure) =>
      failure == VideoJobFailure.offline
      ? l.videoNotifyFailedOffline(title)
      : l.videoNotifyFailed(title);
  @override
  String get pausedTitle => l.videoNotifyPaused;
  @override
  String pausedBody(String title) => l.videoNotifyPausedBody(title);

  // The system surfaces (phase 4c).
  @override
  String get makingTitle => l.videoMaking;
  @override
  String get pausedOpen => l.videoOpenToContinue;
  @override
  String get waiting => l.videoQueued;
  @override
  String get preparing => l.videoPreparingAudio;
  @override
  String get estimating => l.videoEstimating;
  @override
  String get finishing => l.videoFinishing;
  @override
  String get separator => videoSeparator(l, digits);
  @override
  String timeLeft(Duration d) => l.videoTimeLeft(videoDuration(l, digits, d));
  @override
  String chip(Duration d) => videoDuration(l, digits, d);
  @override
  String percent(double progress) => videoPercent(l, digits, progress);
  @override
  String partOf(int part, int parts) =>
      l.videoPartOf(digits.n(part), digits.n(parts));
  @override
  String parts(int count) => digits.text(l.videoPartsCount(count));
  @override
  String get share => l.share;
  @override
  String get save => l.save;
  @override
  String get openFolder => l.videoOpenFolder;
}

/// Between facts on one line: ` · `, or two spaces in Arabic script (a
/// middle dot beside Arabic-Indic digits reads as a zero).
String videoSeparator(AppLocalizations l, VideoDigits digits) =>
    digits.arabicScript || const {'ar', 'ur'}.contains(l.localeName)
    ? '  '
    : ' · ';

/// One line for a running job: where it is, the share done and the time
/// left (never a number while estimating).
String videoStatusLine(
  AppLocalizations l,
  VideoDigits digits,
  VideoJobState s, {
  bool withTime = true,
}) {
  switch (s.phase) {
    case VideoJobPhase.queued:
      return l.videoQueued;
    case VideoJobPhase.preparingAudio:
      return l.videoPreparingAudio;
    case VideoJobPhase.paused:
      return l.videoNotifyPausedOpen;
    case _ when s.finishing:
      return l.videoFinishing;
    default:
      final sep = videoSeparator(l, digits);
      return [
        if (s.parts > 1) l.videoPartOf(digits.n(s.part + 1), digits.n(s.parts)),
        videoPercent(l, digits, s.progress),
        if (withTime)
          s.eta == null
              ? l.videoEstimating
              : l.videoTimeLeft(videoDuration(l, digits, s.eta!)),
      ].join(sep);
  }
}

/// What went wrong, in one sentence, for a failed job.
String videoFailureMessage(AppLocalizations l, VideoJobFailure? f) =>
    switch (f) {
      VideoJobFailure.offline => l.videoFailOffline,
      VideoJobFailure.audioDownload ||
      VideoJobFailure.audioUnreadable => l.videoFailAudio,
      VideoJobFailure.storage => l.videoFailStorage,
      VideoJobFailure.encoderStalled => l.videoFailStalled,
      VideoJobFailure.interrupted => l.videoFailInterrupted,
      VideoJobFailure.unsupported ||
      VideoJobFailure.encoderUnavailable => l.videoFailUnsupported,
      _ => l.videoFailOther,
    };

/// A film's length as a clock: `0:28`, `2:05:21`, in the reader's digits.
/// [down] for a running clock, which has not reached the next second yet.
String videoClock(VideoDigits digits, double seconds, {bool down = false}) {
  final s = down ? seconds.floor() : seconds.round();
  final zero = digits.n(0);
  String two(int v) => digits.n(v).padLeft(2, zero);
  if (s >= 3600) {
    return '${digits.n(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
  }
  return '${digits.n(s ~/ 60)}:${two(s % 60)}';
}

/// A longer duration as the reader says it: `45 s`, `3 min`, `1 h 30 min`.
String videoDuration(AppLocalizations l, VideoDigits digits, Duration d) {
  if (d.inSeconds < 60) return digits.time(l, d);
  final minutes = (d.inMilliseconds / Duration.millisecondsPerMinute).ceil();
  if (minutes < 60) return digits.text(l.videoMinutes(minutes));
  return digits.text(l.videoHoursMinutes(minutes ~/ 60, minutes % 60));
}

/// A percentage in the reader's digits (`62%`, `٦٢٪`).
String videoPercent(AppLocalizations l, VideoDigits digits, double progress) {
  final p = (progress.clamp(0.0, 1.0) * 100).floor();
  return l.videoPercent(digits.n(p));
}

String videoLookName(AppLocalizations l, QuranLook look) => switch (look) {
  QuranLook.rose || QuranLook.roseFountain => l.videoLookRose,
  QuranLook.sea => l.videoLookSea,
  QuranLook.light => l.videoLookLight,
  QuranLook.rain => l.videoLookRain,
  QuranLook.highPass => l.videoLookLake,
  QuranLook.caravanserai => l.videoLookDesert,
  QuranLook.sunflowers => l.videoLookSunflowers,
  QuranLook.stars => l.videoLookStars,
  QuranLook.above => l.videoLookAbove,
  QuranLook.mushafPage => l.videoLookMushaf,
  QuranLook.iznik => l.videoLookPage,
  QuranLook.damask => l.videoLookPageNight,
  QuranLook.quiet => l.videoLookQuiet,
};
