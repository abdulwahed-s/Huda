import 'dart:math' as math;
import 'dart:ui' show Vertices, VertexMode;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/prayer_alerts/prayer_alert_settings.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_motion.dart';
import 'package:huda/presentation/widgets/surah/quran_mushaf_page_view.dart';

part 'atelier.dart';
part 'flowers.dart';
part 'petal_ornaments.dart';
part 'inlay.dart';
part 'courtyard.dart';
part 'instruments.dart';
part 'neighbourhood.dart';
part 'sundial.dart';
part 'motion.dart';

/// A view of the choice on the page. Never saves a preference or asks
/// for access. In particular, Home and the reading layout are still drafts.
@immutable
class OnboardingArt {
  const OnboardingArt({
    this.home = HomeThemeId.prayerToday,
    this.reading = QuranReadingMode.scrollList,
    this.alert = PrayerAlertStyle.off,
    this.night = false,
    this.hanafi = false,
    this.located = false,
    this.notifications = false,
    this.panel = false,
    this.reliable = false,
    this.reminders = (false, false, false),
  });

  final HomeThemeId home;
  final QuranReadingMode reading;
  final PrayerAlertStyle alert;
  final bool night, hanafi, located, notifications, panel, reliable;
  final (bool, bool, bool) reminders;

  Object get _values => (
    home,
    reading,
    alert,
    night,
    hanafi,
    located,
    notifications,
    panel,
    reliable,
    reminders,
  );

  @override
  bool operator ==(Object other) =>
      other is OnboardingArt && other._values == _values;

  @override
  int get hashCode => _values.hashCode;
}

/// The illustration settles independently of the controls. A foreground
/// painter keeps the small moving details separate from the detailed scene.
class OnboardingIllustration extends StatefulWidget {
  const OnboardingIllustration({
    super.key,
    required this.step,
    required this.art,
    this.ambient,
  });

  final OnboardingStep step;
  final OnboardingArt art;
  final Animation<double>? ambient;

  @override
  State<OnboardingIllustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<OnboardingIllustration>
    with TickerProviderStateMixin {
  late final _entrance = AnimationController(vsync: this);
  late final _response = AnimationController(vsync: this, value: 1);
  late final _travel = AnimationController(vsync: this, value: _target);
  late final _frames = Listenable.merge([_entrance, _response, _travel]);
  bool _started = false;
  bool _still = false;
  String? _language;
  late OnboardingArt _previous = widget.art;
  Animatable<Color?>? _silk;
  double _pageTarget = 0;
  // Keep the visible weights on interruption so that reversing a choice
  // does not pop another fully formed miniature onto the base.
  late List<double> _weights = [
    for (final home in HomeThemeId.values) home == widget.art.home ? 1 : 0,
  ];

  bool get _highlightFollowsTravel =>
      widget.step == OnboardingStep.location ||
      widget.step == OnboardingStep.asr;

  double get _target => switch (widget.step) {
    OnboardingStep.location => widget.art.located ? 1 : 0,
    OnboardingStep.asr => widget.art.hanafi ? 1 : 0,
    OnboardingStep.appearance => widget.art.night ? 1 : 0,
    OnboardingStep.alerts => _lampLevel(widget.art.alert),
    _ => 0,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    final language = Localizations.localeOf(context).languageCode;
    if (_still) {
      _entrance.value = 1;
      _response.value = 1;
      _travel.value = _target;
    } else if (!_started) {
      _entrance.duration = Duration(
        milliseconds: switch (widget.step) {
          OnboardingStep.welcome || OnboardingStep.summary => 1100,
          OnboardingStep.alerts => 1080,
          OnboardingStep.permissions || OnboardingStep.privacy => 520,
          _ => 820,
        },
      );
      _entrance.forward();
    } else if (widget.step == OnboardingStep.welcome && _language != language) {
      _answer();
    }
    _started = true;
    _language = language;
  }

  @override
  void didUpdateWidget(OnboardingIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.art == oldWidget.art) return;
    if (oldWidget.art.home != widget.art.home) {
      _weights = [
        for (final home in HomeThemeId.values)
          _weight(
            _weights[home.index],
            home == oldWidget.art.home,
            _response.value,
          ),
      ];
    }
    _previous = oldWidget.art;
    if (_still) {
      _silk = null;
      _travel.value = _target;
      return;
    }
    if (widget.step == OnboardingStep.alerts) {
      settleOnboardingValue(_travel, _target);
      return;
    }
    if (widget.step == OnboardingStep.mushaf) {
      _turnPage(oldWidget.art.reading);
      return;
    }
    if ((widget.step == OnboardingStep.location &&
            oldWidget.art.located != widget.art.located) ||
        oldWidget.art.night != widget.art.night ||
        oldWidget.art.hanafi != widget.art.hanafi) {
      _travel.animateTo(
        _target,
        duration: const Duration(milliseconds: 560),
        curve: Curves.easeInOutCubic,
      );
    }
    // These scenes carry their own reversible highlight. Restarting
    // the response pulse would flash on a quick change of direction.
    if (!_highlightFollowsTravel) _answer();
  }

  void _turnPage(QuranReadingMode from) {
    final to = widget.art.reading;
    if (from == to) return;
    _silk = ColorTween(
      begin: _silk?.evaluate(_response) ?? _ribbonShade(from),
      end: _ribbonShade(to),
    ).chain(CurveTween(curve: Curves.easeInOutSine));
    _response.duration = const Duration(milliseconds: 520);
    _response.forward(from: 0);

    // Both resting ends show exactly the same open book. While the leaf
    // is in the air keep it, even if the reader changes direction.
    final target = to.index > from.index ? 1.0 : 0.0;
    if (!_travel.isAnimating) {
      _travel.value = 1 - target;
      _travel.animateTo(target, duration: const Duration(milliseconds: 720));
    } else if (_pageTarget != target) {
      settleOnboardingValue(_travel, target);
    }
    _pageTarget = target;
  }

  void _answer() {
    _response.duration = const Duration(milliseconds: 620);
    _response.forward(from: 0);
  }

  @override
  void dispose() {
    _entrance.dispose();
    _response.dispose();
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    // Only the leaf, ribbon and lamps depend on these choices. Keep
    // their detailed backgrounds cached throughout the transition.
    final fixedScene =
        widget.step == OnboardingStep.mushaf ||
        widget.step == OnboardingStep.alerts;
    _IllustrationPainter layer({required bool detail}) => _IllustrationPainter(
      frames: !detail && fixedScene ? _entrance : _frames,
      silk: _silk,
      weights: _weights,
      step: widget.step,
      art: !detail && fixedScene ? const OnboardingArt() : widget.art,
      previous: _previous,
      entrance: _entrance,
      response: _highlightFollowsTravel ? _travel : _response,
      travel: _travel,
      dark: tokens.chrome,
      base: tokens.chromeEnd,
      rtl: Directionality.of(context) == TextDirection.rtl,
      detail: detail,
      ambient: detail && !_still ? widget.ambient : null,
    );
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            foregroundPainter: layer(detail: true),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: layer(detail: false),
                isComplex: true,
                child: widget.step == OnboardingStep.welcome
                    ? LayoutBuilder(
                        builder: (context, box) {
                          final height = math.min(
                            box.maxHeight * .28,
                            box.maxWidth * .114,
                          );
                          return Center(child: HomeEntryMark(height: height));
                        },
                      )
                    : const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter({
    required Listenable frames,
    required this.weights,
    required this.silk,
    required this.step,
    required this.art,
    required this.previous,
    required this.entrance,
    required this.response,
    required this.travel,
    required this.dark,
    required this.base,
    required this.rtl,
    required this.detail,
    required this.ambient,
  }) : super(
         repaint: ambient == null
             ? frames
             : Listenable.merge([frames, ambient]),
       );

  final bool detail;
  final Animation<double>? ambient;

  final OnboardingStep step;
  final List<double> weights;
  final Animatable<Color?>? silk;
  final OnboardingArt art, previous;
  final Animation<double> entrance, response, travel;
  final Color dark, base;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scene = _Studio(
      canvas,
      dark,
      base,
      entrance.value,
      step == OnboardingStep.mushaf ? 1 : response.value,
      travel.value,
      art,
      previous,
      rtl,
      phase: ambient?.value,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    // The outer roses extend beyond the normal 390-unit drawing.
    final designWidth = step == OnboardingStep.welcome ? 432 : 390;
    final scale = math.min(size.width / designWidth, size.height / 228);
    canvas.scale(scale);
    final width = size.width / scale;
    if (detail) {
      scene.details(step, ribbonColor: silk?.evaluate(response));
    } else {
      _paintScene(scene, width);
    }
    canvas.restore();
  }

  void _paintScene(_Studio scene, double width) {
    switch (step) {
      case OnboardingStep.welcome:
        scene.frontispiece();
      case OnboardingStep.appearance:
        scene.courtyard(width);
      case OnboardingStep.focus:
        scene.model(weights);
      case OnboardingStep.permissions:
        scene.keys();
      case OnboardingStep.location:
        scene.neighbourhood();
      case OnboardingStep.asr:
        scene.sundial();
      case OnboardingStep.alerts:
        scene.lanterns();
      case OnboardingStep.prayerPanel:
        scene.panel();
      case OnboardingStep.reliability:
        scene.clock();
      case OnboardingStep.mushaf:
        scene.manuscript();
      case OnboardingStep.reminders:
        scene.garden();
      case OnboardingStep.privacy:
        scene.letter();
      case OnboardingStep.summary:
        scene.model(weights, review: true);
    }
  }

  @override
  bool shouldRepaint(_IllustrationPainter old) =>
      step != old.step ||
      ambient != old.ambient ||
      detail != old.detail ||
      art != old.art ||
      dark != old.dark ||
      base != old.base ||
      rtl != old.rtl ||
      entrance != old.entrance;
}
