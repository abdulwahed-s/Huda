import 'package:huda/core/services/active_downloads.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:just_audio/just_audio.dart';

class DesktopQuitState {
  const DesktopQuitState({
    this.audio,
    this.downloads = false,
    this.video = false,
  });

  final String? audio;
  final bool downloads;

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
