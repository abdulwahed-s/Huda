import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/slider_semantics.dart';
import 'package:just_audio/just_audio.dart';

class AudioControlsWidget extends StatelessWidget {
  final AudioPlayer audioPlayer;
  final int currentIndex;
  final int totalAyahs;

  final ValueListenable<PlayTime>? time;
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final Function(double) onSeek;
  final Function(bool) onUserSeekingChanged;
  final bool isPlayButtonEnabled;

  const AudioControlsWidget({
    super.key,
    required this.audioPlayer,
    required this.currentIndex,
    required this.totalAyahs,
    required this.time,
    required this.isPlaying,
    required this.onPlayPause,
    this.onPrevious,
    this.onNext,
    required this.onSeek,
    required this.onUserSeekingChanged,
    this.isPlayButtonEnabled = true,
  });

  String _formatDuration(BuildContext context, Duration duration) {
    final format = context.hudaFormat;
    final minutes = format.twoDigits(duration.inMinutes.remainder(60));
    final seconds = format.twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  Widget _progress(BuildContext context, PlayTime at) {
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final times = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          child: SliderSemantics(
            child: Slider(
              value: (at.position.inMilliseconds / at.duration.inMilliseconds)
                  .clamp(0.0, 1.0),
              onChanged: (value) {
                onUserSeekingChanged(true);
                onSeek(value);
              },
              onChangeEnd: (_) => onUserSeekingChanged(false),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: space.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_formatDuration(context, at.position), style: times),
              Text(_formatDuration(context, at.duration), style: times),
            ],
          ),
        ),
        SizedBox(height: space.xs),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (time case final time?)
          ValueListenableBuilder(
            valueListenable: time,
            builder: (context, at, _) => at.duration.inMilliseconds > 0
                ? _progress(context, at)
                : const SizedBox(),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.outlined(
              tooltip: l10n.previous,
              onPressed: currentIndex > 0 ? onPrevious : null,
              icon: Icon(
                isRtl ? Icons.skip_next_rounded : Icons.skip_previous_rounded,
              ),
            ),
            SizedBox(width: space.lg),
            SizedBox.square(
              dimension: 64,
              child: FilledButton(
                key: const ValueKey('quran-ayah-play'),
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                onPressed: isPlayButtonEnabled ? onPlayPause : null,
                child: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 32,
                  semanticLabel: isPlaying ? l10n.pause : l10n.play,
                ),
              ),
            ),
            SizedBox(width: space.lg),
            IconButton.outlined(
              tooltip: l10n.next,
              onPressed: currentIndex < totalAyahs - 1 ? onNext : null,
              icon: Icon(
                isRtl ? Icons.skip_previous_rounded : Icons.skip_next_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
