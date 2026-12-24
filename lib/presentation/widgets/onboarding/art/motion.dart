part of 'illustration.dart';

/// The foreground shares the artwork's coordinate system and entrance.
extension _Motion on _Studio {
  void details(OnboardingStep step, {Color? ribbonColor}) {
    switch (step) {
      case OnboardingStep.welcome:
        welcomeRoses();
        if (phase != null) {
          final a = cycle(3);
          final pos = _archMetric
              .getTangentForOffset(_archMetric.length * a)!
              .position;
          for (final sign in [-1.0, 1.0]) {
            glint(
              sign * pos.dx,
              sign * pos.dy,
              .82 * rise * math.sin(math.pi * a),
            );
          }
        }
      case OnboardingStep.appearance:
        at(-195, -114, () {
          _flock(travel);
          reflections();
        });
      case OnboardingStep.focus:
      case OnboardingStep.summary:
        if (phase != null) _inlayLight(step == OnboardingStep.summary);
      case OnboardingStep.permissions:
        if (phase != null) {
          for (final side in [-1.0, 1.0]) {
            final pass = cycle(3, side * .25);
            at(
              0,
              8,
              () {
                glint(
                  -3,
                  66 - 108 * pass,
                  .65 * rise * math.sin(math.pi * pass),
                );
              },
              angle: -side * (39 + 6 * (1 - rise)),
              sx: -side,
            );
          }
        }
      case OnboardingStep.location:
        windowLights();
      case OnboardingStep.asr:
        dialLight();
      case OnboardingStep.alerts:
        swingingLamps();
      case OnboardingStep.prayerPanel:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(-114, -63, 48, 48));
        at(0, -13, () {
          at(-195, -114, () {
            _flock(0);
            reflections();
          });
        }, scale: .6);
        canvas.restore();
      case OnboardingStep.reliability:
        escapement();
      case OnboardingStep.mushaf:
        at(0, 62, () {
          turningLeaf();
          ribbon(ribbonColor);
        }, scale: 1.18);
      case OnboardingStep.reminders:
        reminderFlowers();
      case OnboardingStep.privacy:
        if (phase != null) {
          final a = cycle(2) * _tau;
          final t = .5 + .5 * math.sin(a);
          glint(21 * math.cos(a), 5 + 21 * math.sin(a), .7 * t * rise);
          glow(0, 5, 41, 36, _gold, .12 * t);
        }
    }
  }

  // The birds coast between wing beats. Staggering each bird slightly
  // keeps the flock together without a synchronized flap.
  void _flock(double night) {
    const flock = [
      (50.0, 42.0, .45),
      (78.0, 29.0, .57),
      (93.0, 44.0, .34),
      (106.0, 37.0, .45),
      (148.0, 54.0, .38),
      (166.0, 42.0, .29),
    ];
    for (var i = 0; i < flock.length; i++) {
      final (x, y, size) = flock[i];
      final drift = 13 * sway(2, i * .034);
      final glide = 3.8 * sway(3, i * .069);
      final wing = 4.6 + 5.4 * sway(17 + i, i * .23);
      at(
        x + drift + 22 * (1 - rise),
        y + glide + i * (1 - rise),
        () {
          draw(
            _start(-10, -wing)
              ..quadraticBezierTo(-4, -wing + .4, 0, 0)
              ..quadraticBezierTo(4, -wing - .5, 10, -wing + 1)
              ..quadraticBezierTo(4, 1 - .55 * wing, 0, 3)
              ..quadraticBezierTo(-4, 1 - .55 * wing, -10, -wing),
            _mix(ink, _cream, night * .7),
          );
        },
        scale: size,
        angle: (i.isEven ? 9 : -11) + 7 * sway(4, i * .19),
      );
    }
  }

  void _inlayLight(bool review) {
    final strength = rise * _open(_phase(answer, .45, 1));
    at(0, 27, () {
      final t = cycle(4);
      final x = 139 * (2 * t - 1);
      final y = 81 - x.abs() * .43;
      final shimmer = math.sin(math.pi * t) * strength;
      glow(x, y, 31, 11, _gold, .63 * shimmer);
      glint(x, y, .96 * shimmer);
      switch (art.home) {
        case HomeThemeId.prayerToday:
          glow(22 * sway(3), -79, 22, 37, _paper, .42 * strength);
          glint(0, -137, (.4 + .32 * sway(5)) * strength);
        case HomeThemeId.quranJourney:
          glow(39 * sway(3), -74, 34, 40, _gold, .29 * strength);
          glint(73, -126, (.43 + .32 * sway(4)) * strength);
        case HomeThemeId.classic:
          const corners = [
            Offset(0, -118),
            Offset(72, -70),
            Offset(0, -22),
            Offset(-72, -70),
          ];
          for (var i = 0; i < 4; i++) {
            final center = corners[i];
            final power = .5 + .5 * sway(4, -i / 4);
            glow(center.dx, center.dy, 55, 26, _gold, .5 * power * strength);
            glint(center.dx, center.dy, power * strength * .86);
          }
      }
    }, scale: _modelScale(review));
  }
}
