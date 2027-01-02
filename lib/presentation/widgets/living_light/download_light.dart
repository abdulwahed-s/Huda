import 'dart:async';

import 'package:huda/core/services/active_downloads.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';

import 'light_item.dart';
import 'light_source.dart';

/// Downloads that go on after their page is left: the Mushafs, recitations,
/// books and audiobooks. Several at once are one flower.
class DownloadLight extends LightSource {
  DownloadLight({Iterable<MushafPackService> packs = const []}) {
    ActiveDownloads.named.addListener(_update);
    for (final pack in packs) {
      _packs.add(_Pack(pack, _update));
    }
  }

  /// How long "Ready" stays before the flower folds away.
  static const farewell = Duration(seconds: 12);

  final _packs = <_Pack>[];
  Timer? _leaving;

  void _update() {
    final all = _all(null);
    final over = all.isNotEmpty && all.every((d) => d.done);
    if (!over) {
      _leaving?.cancel();
      _leaving = null;
    } else {
      _leaving ??= Timer(farewell, () {
        _leaving = null;
        for (final d in _all(null)) {
          if (d.done) d.dismiss();
        }
      });
    }
    changed();
  }

  List<_Download> _all(LightWords? words) => [
    for (final p in _packs)
      if (p.shown) p.read(words, _update),
    for (final d in ActiveDownloads.named.value)
      _Download(
        title: d.surah != null && words != null
            ? QuranSurahRef.number(d.surah!, words.language).title
            : d.title,
        progress: d.progress,
        done: d.done,
        failed: d.failed,
        dismiss: d.dismiss,
        stop: d.stop,
        retry: d.canRetry ? d.retry : null,
      ),
  ];

  @override
  LightItem? describe(LightWords words) {
    final all = _all(words), l = words.l;
    if (all.isEmpty) return null;
    final running = [
      for (final d in all)
        if (!d.done && !d.failed) d,
    ];
    final failed = [
      for (final d in all)
        if (d.failed) d,
    ];
    String name(List<_Download> of) => of.length == 1
        ? of.single.title
        : words.digits.text(l.lightDownloadCount(of.length));
    if (running.isNotEmpty) {
      final title = name(running);
      final progress =
          running.fold(0.0, (sum, d) => sum + d.progress) / running.length;
      final stops = running.every((d) => d.stop != null);
      return LightItem(
        kind: LightKind.download,
        id: 'download',
        state: LightState.working,
        progress: progress,
        line: l.lightDownloading,
        under: title,
        spoken: '${l.lightDownloading}, $title, ${words.percent(progress)}',
        onStop: stops
            ? () {
                for (final d in running) {
                  d.stop!();
                }
              }
            : null,
        asksBeforeStop: true,
        stopTitle: l.lightStopDownloadTitle,
        stopBody: l.lightStopDownloadBody,
        keep: l.lightKeepDownloading,
      );
    }
    if (failed.isNotEmpty) {
      final title = name(failed);
      final retries = [
        for (final d in failed)
          if (d.retry != null) d.retry!,
      ];
      return LightItem(
        kind: LightKind.download,
        id: 'download',
        state: LightState.failed,
        trying: trying,
        progress: failed.first.progress,
        headline: trying ? null : l.stopped,
        line: trying ? l.stateRetrying : title,
        under: trying ? title : '',
        spoken: '${trying ? l.stateRetrying : l.lightDownloadStopped}, $title',
        onRetry: trying || retries.isEmpty
            ? null
            : () => tryAgain(() {
                for (final retry in retries) {
                  retry();
                }
              }),
        onStop: trying
            ? null
            : () {
                for (final d in failed) {
                  d.dismiss();
                }
              },
      );
    }
    final title = name(all);
    return LightItem(
      kind: LightKind.download,
      id: 'download',
      state: LightState.done,
      progress: 1,
      headline: l.lightReady,
      line: title,
      spoken: '${l.lightDownloadReady}, $title',
    );
  }

  @override
  void dispose() {
    _leaving?.cancel();
    ActiveDownloads.named.removeListener(_update);
    for (final p in _packs) {
      p.dispose();
    }
    super.dispose();
  }
}

class _Download {
  const _Download({
    required this.title,
    required this.progress,
    required this.done,
    required this.failed,
    required this.dismiss,
    this.stop,
    this.retry,
  });
  final String title;
  final double progress;
  final bool done, failed;
  final void Function() dismiss;
  final void Function()? stop, retry;
}

/// A Mushaf's pictures. Only a download started in this launch counts; the
/// pack service can't stop one, so none is offered.
class _Pack {
  _Pack(this.service, this.changed) {
    _news = service.stateStream.listen(_hear);
    if (service.currentState.status == MushafPackStatus.downloading) {
      shown = true;
    }
  }

  final MushafPackService service;
  final void Function() changed;
  late final StreamSubscription<MushafPackState> _news;
  bool shown = false;
  int _percent = -1;
  MushafPackStatus? _was;

  void _hear(MushafPackState state) {
    if (state.status == MushafPackStatus.downloading) {
      shown = true;
    } else if (state.status == MushafPackStatus.idle) {
      shown = false;
    }
    if (!shown && _was == null) return;
    final percent = (state.progress * 100).floor();
    if (percent == _percent && state.status == _was) return;
    _percent = percent;
    _was = state.status;
    changed();
  }

  _Download read(LightWords? words, void Function() update) {
    final s = service.currentState, l = words?.l;
    return _Download(
      title: l == null
          ? ''
          : l.lightMushaf(switch (service.pack) {
              MushafPack.hafs => l.videoMushafHafs,
              MushafPack.tajweed => l.videoMushafTajweed,
              MushafPack.indopak => l.videoMushafIndopak,
            }),
      progress: s.status == MushafPackStatus.downloading ? s.progress : 1,
      done: s.status == MushafPackStatus.ready,
      failed: s.status == MushafPackStatus.error,
      dismiss: () {
        shown = false;
        update();
      },
      retry: () => unawaited(service.downloadAndInstall()),
    );
  }

  void dispose() => unawaited(_news.cancel());
}
