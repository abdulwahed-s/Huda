import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/athkar_detail_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/athkar/athkar_identity.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_countdown_format.dart';
import 'package:huda/presentation/widgets/design/huda_countdown.dart';
import 'package:huda/presentation/widgets/audio/audio_format.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/presentation/widgets/design/slider_semantics.dart';

@immutable
class AthkarCardAudio {
  const AthkarCardAudio({
    this.current = false,
    this.playing = false,
    this.time = const AlwaysStoppedAnimation((
      position: Duration.zero,
      duration: Duration.zero,
    )),
  });

  final bool current;
  final bool playing;
  final ValueListenable<PlayTime> time;

  @override
  bool operator ==(Object other) =>
      other is AthkarCardAudio &&
      other.current == current &&
      other.playing == playing &&
      other.time == time;

  @override
  int get hashCode => Object.hash(current, playing, time);
}

class AthkarDhikrCard extends StatelessWidget {
  const AthkarDhikrCard({
    super.key,
    required this.dhikr,
    required this.remaining,
    required this.total,
    required this.folded,
    required this.showTranslation,
    required this.audio,
    required this.onCount,
    required this.onUnfold,
    required this.onReset,
    required this.onShare,
    this.onPlay,
    this.onSeek,
  });

  final AthkarDetailModel dhikr;
  final int remaining;
  final int total;
  final bool folded;
  final bool showTranslation;
  final AthkarCardAudio audio;
  final VoidCallback onCount;
  final VoidCallback onUnfold;
  final VoidCallback onReset;
  final VoidCallback onShare;

  final VoidCallback? onPlay;
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    const motion = HudaMotion();
    final duration = motion.of(context, motion.long);
    if (duration == Duration.zero) {
      return folded ? _folded(context) : _open(context);
    }
    return AnimatedCrossFade(
      duration: duration,
      firstCurve: motion.standard,
      secondCurve: motion.standard,
      sizeCurve: motion.emphasized,
      alignment: Alignment.topCenter,
      crossFadeState: folded
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      firstChild: _open(context),
      secondChild: _folded(context),
    );
  }

  Widget _folded(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: l10n.done,
      child: HudaCard(
        onTap: onUnfold,
        padding: EdgeInsets.symmetric(horizontal: space.md, vertical: space.xs),
        child: Row(
          children: [
            AthkarMedallion(remaining: 0, total: total, size: 36),
            SizedBox(width: space.md),
            Expanded(
              child: Text(
                dhikr.arabicText ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: context.type.arabicLabel.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            SizedBox(width: space.xs),
            Icon(Icons.expand_more_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _open(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final arabic = dhikr.arabicText ?? '';
    final translation = showTranslation
        ? (dhikr.translatedText ?? '').trim()
        : '';
    final done = remaining <= 0;
    final status = done
        ? l10n.done
        : remaining == total
        ? context.hudaFormat.localize(l10n.athkarRepeatTimes(total))
        : context.hudaFormat.localize(l10n.athkarLeft(remaining));
    final short = arabic.length <= 90;
    final onPlay = this.onPlay;

    return Semantics(
      value: status,
      hint: done ? null : l10n.athkarTapToCount,
      child: Theme(
        data: theme.copyWith(
          splashFactory: NoSplash.splashFactory,
          highlightColor: scheme.primary.withValues(alpha: 0.04),
        ),
        child: HudaCard(
          onTap: done ? null : onCount,
          padding: EdgeInsets.fromLTRB(space.md, space.md, space.md, space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AthkarMedallion(remaining: remaining, total: total),
                  SizedBox(width: space.sm),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        status,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: done
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  if (remaining < total)
                    IconButton(
                      tooltip: l10n.reset,
                      onPressed: onReset,
                      icon: const Icon(Icons.restart_alt_rounded),
                    ),
                  IconButton(
                    tooltip: l10n.share,
                    onPressed: onShare,
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
                ],
              ),
              SizedBox(height: space.md),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: space.xs),
                child: Text(
                  arabic,
                  textAlign: short ? TextAlign.center : TextAlign.start,
                  textDirection: TextDirection.rtl,
                  style: context.type.dhikr,
                ),
              ),
              if (translation.isNotEmpty) ...[
                SizedBox(height: space.sm),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: space.xs),
                  child: Text(
                    translation,
                    textAlign: short ? TextAlign.center : TextAlign.start,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              if (onPlay != null) ...[
                SizedBox(height: space.md),
                _AudioRow(audio: audio, onPlay: onPlay, onSeek: onSeek),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioRow extends StatelessWidget {
  const _AudioRow({required this.audio, required this.onPlay, this.onSeek});

  final AthkarCardAudio audio;
  final VoidCallback onPlay;
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final playing = audio.current && audio.playing;
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final button = IconButton.filledTonal(
      tooltip: playing ? l10n.pause : l10n.play,
      onPressed: onPlay,
      icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
    );
    return Row(
      children: [
        button,
        SizedBox(width: space.xs),
        if (!audio.current)
          Expanded(
            child: Text(
              l10n.athkarListen,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: audio.time,
              builder: (context, at, _) => _progress(context, at, muted!),
            ),
          ),
      ],
    );
  }

  Widget _progress(BuildContext context, PlayTime at, TextStyle muted) {
    final digits = DigitSystem.of(context);
    final total = at.duration.inMilliseconds;
    return Row(
      children: [
        HudaRollingText(
          pieces: CountdownFormat.media(at.position, digits: digits),
          style: digits.style(muted),
          countsDown: false,
          spring: HudaSpring.focus,
        ),
        Expanded(
          child: SliderSemantics(
            child: Slider(
              max: total <= 0 ? 1 : total.toDouble(),
              value: total <= 0
                  ? 0
                  : at.position.inMilliseconds.clamp(0, total).toDouble(),
              onChanged: total <= 0 || onSeek == null
                  ? null
                  : (value) => onSeek!(Duration(milliseconds: value.round())),
            ),
          ),
        ),
        Text(formatAudioDuration(at.duration, digits), style: digits.style(muted)),
      ],
    );
  }
}
