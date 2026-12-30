import 'package:huda/core/services/active_downloads.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:just_audio/just_audio.dart';

/// What quitting the app would cut off beyond prayers: the audio that's
/// playing (by kind) and downloads in progress. macOS and Windows ask first.
class DesktopQuitState {
  const DesktopQuitState({
    this.audio,
    this.downloads = false,
    this.video = false,
  });

  /// 'quran', 'radio', 'audiobook' or 'other'; null when nothing plays.
  /// The adhan is the companion's, so it never counts here.
  final String? audio;
  final bool downloads;

  /// A video is being made or waiting its turn. Only Windows names it so far.
  final bool video;

  static DesktopQuitState read() {
    String? audio;
    if (getIt.isRegistered<AudioPlayer>() &&
        getIt.isRegistered<AudioCoordinator>() &&
        getIt<AudioPlayer>().playing) {
      audio = switch (getIt<AudioCoordinator>().currentOwner) {
        AudioCoordinator.quranPlayer || AudioCoordinator.surahAyah => 'quran',
        AudioCoordinator.quranRadio => 'radio',
        AudioCoordinator.audiobook => 'audiobook',
        AudioCoordinator.adhanPreview || AudioCoordinator.adhan => null,
        _ => 'other',
      };
    }
    return DesktopQuitState(
      audio: audio,
      downloads: ActiveDownloads.any,
      video: VideoRenderJobs.instance.jobs.value.any(
        (job) => !job.value.phase.finished,
      ),
    );
  }

  Map<String, Object?> toMap() => {'audio': audio, 'downloads': downloads};
}
