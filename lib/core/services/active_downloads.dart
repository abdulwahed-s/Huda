import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';

abstract final class ActiveDownloads {
  static int _count = 0;

  static bool get any => _count > 0;

  static Future<T> track<T>(Future<T> Function() download) async {
    _count++;
    try {
      return await download();
    } finally {
      _count--;
    }
  }

  static final ValueNotifier<List<ActiveDownload>> named = ValueNotifier(
    const [],
  );

  static ActiveDownload begin(
    String id, {
    String title = '',
    int? surah,
    VoidCallback? onRetry,
  }) {
    final download = ActiveDownload._(id, title, surah, onRetry);
    named.value = [
      for (final d in named.value)
        if (d.id != id) d,
      download,
    ];
    return download;
  }

  static void _changed() => named.value = [...named.value];
}

class ActiveDownload {
  ActiveDownload._(this.id, this.title, this.surah, this._onRetry);

  final String id;

  final String title;

  final int? surah;
  final VoidCallback? _onRetry;
  final CancelToken token = CancelToken();

  double _progress = 0;
  bool _failed = false, _done = false;

  double get progress => _progress;
  bool get failed => _failed;
  bool get done => _done;
  bool get stopped => token.isCancelled;

  set progress(double value) {
    final next = value.clamp(0.0, 1.0);
    if (next == _progress || _done) return;
    final shown = (next * 100).floor() != (_progress * 100).floor();
    _progress = next;
    if (shown) ActiveDownloads._changed();
  }

  void finish() {
    _done = true;
    _progress = 1;
    ActiveDownloads._changed();
  }

  void fail() {
    if (stopped) return dismiss();
    _failed = true;
    ActiveDownloads._changed();
  }

  bool get canRetry => _failed && _onRetry != null;

  void retry() => _onRetry?.call();

  void stop() {
    if (!stopped) token.cancel();
    dismiss();
  }

  void dismiss() => ActiveDownloads.named.value = [
    for (final d in ActiveDownloads.named.value)
      if (!identical(d, this)) d,
  ];
}

class DownloadStopped implements Exception {
  const DownloadStopped();
}
