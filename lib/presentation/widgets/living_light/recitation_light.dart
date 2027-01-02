import 'dart:async';

import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/cubit/audiobook_player/audiobook_bar_cubit.dart';
import 'package:huda/cubit/audiobook_player/audiobook_player_cubit.dart';
import 'package:huda/cubit/audiobook_player/audiobook_player_state.dart';
import 'package:huda/cubit/quran_player/player_bar_cubit.dart';
import 'package:huda/cubit/quran_player/quran_player_cubit.dart';
import 'package:huda/cubit/quran_player/quran_player_state.dart';
import 'package:huda/cubit/quran_radio/quran_radio_cubit.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart'
    show MediaItem;

import 'light_item.dart';
import 'light_source.dart';

/// What is being listened to: a recitation, the radio or an audiobook, and
/// an ayah still sounding after its page was left.
class RecitationLight extends LightSource {
  RecitationLight({
    required this.player,
    required this.coordinator,
    required this.quran,
    required this.quranBar,
    required this.audiobook,
    required this.audiobookBar,
    required this.radio,
  }) {
    _news = [
      player.playerStateStream.listen((_) => _hear()),
      player.currentIndexStream.listen((_) => _hear()),
      quran.stream.listen((_) => _hear()),
      audiobook.stream.listen((_) => _hear()),
      radio.stream.listen((_) => _hear()),
    ];
  }

  final AudioPlayer player;
  final AudioCoordinator coordinator;
  final QuranPlayerCubit quran;
  final PlayerBarCubit quranBar;
  final AudiobookPlayerCubit audiobook;
  final AudiobookBarCubit audiobookBar;
  final QuranRadioCubit radio;

  late final List<StreamSubscription<Object?>> _news;
  Timer? _patience;
  bool _stuck = false, _orphan = false;

  /// Loading this long, with nothing heard, is waiting for the internet.
  static const patience = Duration(seconds: 5);

  bool get _loading =>
      player.playing &&
      (player.processingState == ProcessingState.loading ||
          player.processingState == ProcessingState.buffering);

  void _hear() {
    if (!_loading) {
      _patience?.cancel();
      _patience = null;
      _stuck = false;
    } else if (!_stuck) {
      _patience ??= Timer(patience, () {
        _stuck = _loading;
        changed();
      });
    }
    changed();
  }

  @override
  LightItem? describe(LightWords words) {
    if (player.processingState == ProcessingState.completed) return null;
    final owner = coordinator.currentOwner;
    if (owner != null) _orphan = false;
    switch (owner) {
      case AudioCoordinator.quranPlayer:
        final s = quran.state;
        if (s is! QuranPlayerPlaying ||
            player.processingState == ProcessingState.idle) {
          return null;
        }
        final i = player.currentIndex ?? 0;
        final number = i < s.surahNumbers.length
            ? int.tryParse(s.surahNumbers[i].trim())
            : null;
        return _item(
          words,
          QuranSurahRef.number(number ?? s.suraNumber, words.language).title,
          toggle: () =>
              player.playing ? quran.pausePlayer() : quran.resumePlayer(),
          stop: () {
            quranBar.hide();
            quran.closePlayer();
          },
        );
      case AudioCoordinator.audiobook:
        final s = audiobook.state;
        if (s is! AudiobookPlayerPlaying) return null;
        return _item(
          words,
          s.title,
          toggle: () => player.playing ? audiobook.pause() : audiobook.resume(),
          stop: () {
            audiobook.closePlayer();
            audiobookBar.hide();
          },
        );
      case AudioCoordinator.quranRadio:
        final s = radio.state;
        final station = s is QuranRadioLoaded ? s.currentlyPlaying : null;
        if (station == null) return null;
        return _item(
          words,
          '${station.name ?? ''}',
          toggle: () => unawaited(radio.playStation(station)),
          stop: () => unawaited(radio.stopStation()),
        );
      case null:
        // Left behind by its page: nothing else can pause it.
        final tag = player.sequenceState?.currentSource?.tag;
        if (player.processingState == ProcessingState.idle ||
            tag is! MediaItem) {
          _orphan = false;
          return null;
        }
        if (!player.playing && !_orphan) return null;
        _orphan = true;
        return _item(
          words,
          tag.title,
          toggle: () =>
              unawaited(player.playing ? player.pause() : player.play()),
          stop: () => unawaited(player.stop()),
        );
      default:
        return null;
    }
  }

  LightItem _item(
    LightWords words,
    String title, {
    required void Function() toggle,
    required void Function() stop,
  }) {
    final l = words.l;
    final (state, line) = !player.playing
        ? (LightState.paused, l.videoPausedShort)
        : _stuck
        ? (LightState.waiting, l.lightWaiting)
        : (LightState.working, l.playing);
    return LightItem(
      kind: LightKind.recitation,
      id: 'recitation',
      state: state,
      headline: title,
      line: line,
      spoken: '$title, $line',
      onToggle: toggle,
      onStop: stop,
    );
  }

  @override
  void dispose() {
    _patience?.cancel();
    for (final n in _news) {
      n.cancel();
    }
    super.dispose();
  }
}
