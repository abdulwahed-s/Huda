import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/slider_semantics.dart';
import 'package:just_audio/just_audio.dart';

class AudioControlsWidget extends StatelessWidget {
  final AudioPlayer audioPlayer;
  final int currentIndex;
  final int totalAyahs;
  final Duration currentPosition;
  final Duration totalDuration;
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
    required this.currentPosition,
    required this.totalDuration,
    required this.isPlaying,
    required this.onPlayPause,
    this.onPrevious,
    this.onNext,
    required this.onSeek,
    required this.onUserSeekingChanged,
    this.isPlayButtonEnabled = true,
  });

  // A clock, not a Quran number: it follows the Numerals setting.
  String _formatDuration(BuildContext context, Duration duration) {
    final format = context.hudaFormat;
    final minutes = format.twoDigits(duration.inMinutes.remainder(60));
    final seconds = format.twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final times = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (totalDuration.inMilliseconds > 0) ...[
          SliderSemantics(child: Slider(
            value:
                (currentPosition.inMilliseconds / totalDuration.inMilliseconds)
                    .clamp(0.0, 1.0),
            onChanged: (value) {
              onUserSeekingChanged(true);
              onSeek(value);
            },
            onChangeEnd: (_) => onUserSeekingChanged(false),
          )),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: space.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_formatDuration(context, currentPosition), style: times),
                Text(_formatDuration(context, totalDuration), style: times),
              ],
            ),
          ),
          SizedBox(height: space.xs),
        ],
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
