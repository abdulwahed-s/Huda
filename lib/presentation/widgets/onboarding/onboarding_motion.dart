import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// Follow a changing target without a bounce. A second tap inherits the
/// speed of the first, including when the user is going back.
void settleOnboardingValue(AnimationController controller, double target) {
  controller.animateWith(
    SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 196, damping: 28),
      controller.value,
      target,
      controller.velocity,
      snapToEnd: true,
      tolerance: const Tolerance(distance: .001, velocity: .02),
    ),
  );
}
